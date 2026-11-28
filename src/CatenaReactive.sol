// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { ISystemContract } from "@reactive/src/interfaces/ISystemContract.sol";
import { IReactive } from "@reactive/src/interfaces/IReactive.sol";
import { AbstractReactive } from "@reactive/src/base/AbstractReactive.sol";
import { Mlp } from "./Mlp.sol";

/// @title CatenaReactive
/// @notice Watches loan events from every registered pool, keeps one passport per borrower, scores it, and sets each
///         pool's quota by callback. The tier comes from the fixed-point MLP in `Mlp.sol`; a default and the slow-climb
///         period are hard rules outside the model.
///
///         Pool registry. Pools join with `addPool` at any time (owner-curated, because pool events are trusted input).
///         Each pool gets a fixed share of a borrower's total limit, and shares can only be taken from the unallocated
///         reserve: an installed quota never has to shrink when a pool joins, so total exposure across pools stays
///         within the tier limit at every moment. Admission sends the pool its configuration (its starter quota, which is
///         its share of tier 0); removal sends a pause, which stops all unsecured lending there at once. A removed pool
///         keeps its share, because it may still hold quotas it was sent. At most MAX_POOLS pools can ever be admitted,
///         which bounds the callback fan-out of one scoring within the reactive gas limit.
///         A pool is either a trusted credit source (its events change scores) or consumer-only (it receives quotas
///         and may request syncs, but cannot change anyone's record).
contract CatenaReactive is AbstractReactive {
    error NotOwner();
    error ZeroShare();
    error ShareTooLarge(uint16 available);
    error PoolExists();
    error NoSuchPool();
    error TooManyPools();

    uint64 internal constant CALLBACK_GAS = 300_000;
    uint256 internal constant HISTORY_WINDOW = 1 days;
    int256 internal constant S = 1024;

    uint256 internal constant BORROWED_TOPIC0 = uint256(keccak256("Borrowed(address,uint256,uint256)"));
    uint256 internal constant REPAID_TOPIC0 = uint256(keccak256("Repaid(address,uint256,bool)"));
    uint256 internal constant DEFAULTED_TOPIC0 = uint256(keccak256("Defaulted(address)"));
    uint256 internal constant SYNC_TOPIC0 = uint256(keccak256("SyncRequested(address)"));
    uint16 public constant MAX_BPS = 10_000;
    /// @notice Pools ever admitted, removed ones included. Worst case measured for a scoring with a tier change: about
    ///         390k gas of contract code plus about 28k per callback on Lasna, so 12 pools come to about 730k, with margin
    ///         under the 900k limit of a reactive transaction (16 would be about 850k).
    uint256 public constant MAX_POOLS = 12;
    /// @dev Same as quota callbacks. Observed on Lasna: a callback requested with a 100k gas limit is silently not
    ///      relayed (no delivery, no failure event), while 200k and 300k are delivered.
    uint64 internal constant CONFIG_GAS = 300_000;
    /// @notice Reactive-side guard: at most one sync callback per borrower per pool per cooldown, whatever the pool sends.
    uint256 public constant SYNC_COOLDOWN = 10 minutes;

    struct Passport {
        uint32 onTime;
        uint32 late;
        uint32 streak;      // on-time repayments since the last late one
        uint8 recentLate;   // bit i = repayment i ago was late (last 5)
        uint8 recentCount;  // repayments seen, capped at 5
        bool defaulted;
        uint8 tier;
        uint16 score;       // last model score, 0..1024
        uint64 version;
        uint64 firstSeen;
        uint64 lastRaiseAt;
        uint256 debt;       // outstanding, from Borrowed and Repaid amounts
    }

    event Scored(address indexed borrower, uint16 score, uint8 tier, uint64 version);
    event PoolAdded(uint256 indexed id, uint256 chainId, address pool, uint16 shareBps, bool trusted);
    event PoolRemoved(uint256 indexed id);
    event TrustChanged(uint256 indexed id, bool trusted);
    event Synced(address indexed borrower, uint256 indexed poolId, uint64 version);
    event ConfigSent(uint256 indexed poolId, uint256 starterQuota, bool paused, uint64 version);

    /// @notice Why the tier changed. Feature ids: 0 on_time, 1 late_ratio, 2 consistency, 3 debt_ratio,
    ///         4 history, 5 recency, NO_REASON none, REASON_DEFAULT the hard default rule.
    ///         Deltas are model sensitivity (score minus score with that input set to a typical borrower), not
    ///         the definitive cause.
    event Reasons(address indexed borrower, uint8 helped, int16 helpedDelta, uint8 hurt, int16 hurtDelta);

    uint8 internal constant NO_REASON = 6;
    uint8 internal constant REASON_DEFAULT = 7;

    struct Reason {
        uint8 helped;
        uint8 hurt;
        int16 helpedDelta;
        int16 hurtDelta;
        bool set; // false until the first tier change
    }
    mapping(address => Reason) public reasons;

    address public immutable owner;
    /// @notice Minimum seconds between tier raises for one borrower (cuts are immediate).
    uint256 public immutable raisePeriod;
    struct Pool {
        uint256 chainId;
        address pool;
        uint16 shareBps;  // fixed at admission
        bool trusted;     // events change scores; otherwise consumer-only
        bool active;      // false after removal: no events, no callbacks
    }
    Pool[] public pools;
    mapping(bytes32 => uint256) public poolIndex; // keccak(chainId, pool) => id + 1
    /// @notice Shares handed out so far, active or removed. Never decreases, so the reserve cannot be issued twice.
    uint16 public allocatedBps;
    mapping(address => mapping(uint256 => uint256)) public lastSyncAt; // borrower => pool id => timestamp
    mapping(uint256 => uint64) public configVersionOf; // pool id => last configuration version sent

    mapping(address => Passport) public passports;
    mapping(bytes32 => bool) public seen; // dedup: chainId, txHash, logIndex

    /// @notice Total credit limit per tier, split evenly into per-chain quotas. Tier 0 matches the pool's starter quota.
    uint256[4] public tierLimit = [uint256(4 ether), 20 ether, 50 ether, 100 ether];

    constructor(uint256 raisePeriod_) payable {
        owner = msg.sender;
        raisePeriod = raisePeriod_;
    }

    function tierOf(address borrower) external view returns (uint8) {
        return passports[borrower].tier;
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    function _key(uint256 chainId, address pool) internal pure returns (bytes32) {
        return keccak256(abi.encode(chainId, pool));
    }

    function poolCount() external view returns (uint256) {
        return pools.length;
    }

    /// @notice Unallocated share of every borrower's limit, available to future pools.
    function reserveBps() external view returns (uint16) {
        return MAX_BPS - allocatedBps;
    }

    /// @notice The STARTER_QUOTA a pool with this share must be deployed with, so that starter exposure across all pools
    ///         stays within the tier-0 limit. The operator checks it before admitting a pool.
    function starterFor(uint16 shareBps) public view returns (uint256) {
        return tierLimit[0] * shareBps / MAX_BPS;
    }

    /// @notice Admit a pool (deployed with this contract as callback sender) and subscribe to its events. The share comes
    ///         out of the unallocated reserve. Wallets the pool has not heard about start at its starter quota there and
    ///         can call the pool's `requestSync` to receive their current quota.
    function addPool(uint256 chainId, address pool, uint16 shareBps, bool trusted) external onlyOwner returns (uint256 id) {
        if (shareBps == 0 || pool == address(0)) revert ZeroShare();
        if (pools.length >= MAX_POOLS) revert TooManyPools();
        if (shareBps > MAX_BPS - allocatedBps) revert ShareTooLarge(MAX_BPS - allocatedBps);
        bytes32 k = _key(chainId, pool);
        if (poolIndex[k] != 0) revert PoolExists();
        allocatedBps += shareBps;
        pools.push(Pool(chainId, pool, shareBps, trusted, true));
        id = pools.length - 1;
        poolIndex[k] = id + 1;
        _subscription(chainId, pool, true);
        _sendConfig(id, starterFor(shareBps), false);
        emit PoolAdded(id, chainId, pool, shareBps, trusted);
    }

    /// @notice Stop listening to a pool and stop sending it callbacks (a misbehaving or spamming integration). Its share is
    ///         not returned to the reserve, because the pool may still hold quotas it was sent.
    function removePool(uint256 id) external onlyOwner {
        if (id >= pools.length || !pools[id].active) revert NoSuchPool();
        Pool storage pl = pools[id];
        pl.active = false;
        _subscription(pl.chainId, pl.pool, false);
        _sendConfig(id, 0, true); // pause: no unsecured lending there, whatever quotas it was sent before
        emit PoolRemoved(id);
    }

    /// @notice Resend a pool's configuration (for example if the pool could not pay for the first one). Same values,
    ///         newer version.
    function resendConfig(uint256 id) external onlyOwner {
        if (id >= pools.length) revert NoSuchPool();
        Pool storage pl = pools[id];
        if (pl.active) _sendConfig(id, starterFor(pl.shareBps), false);
        else _sendConfig(id, 0, true);
    }

    function _sendConfig(uint256 id, uint256 starter, bool paused_) internal {
        uint64 v = ++configVersionOf[id];
        Pool storage pl = pools[id];
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: pl.chainId,
                recipient: pl.pool,
                gasLimit: CONFIG_GAS,
                payload: abi.encodeWithSignature(
                    "configure(address,uint256,bool,uint64)", address(0), starter, paused_, v
                )
            })
        );
        emit ConfigSent(id, starter, paused_, v);
    }

    /// @notice Promote a consumer-only pool to a trusted credit source, or demote one whose reporting is in doubt.
    function setTrusted(uint256 id, bool trusted) external onlyOwner {
        if (id >= pools.length || !pools[id].active) revert NoSuchPool();
        pools[id].trusted = trusted;
        emit TrustChanged(id, trusted);
    }

    function _subscription(uint256 chainId, address pool, bool on) internal {
        uint256[4] memory topics = [BORROWED_TOPIC0, REPAID_TOPIC0, DEFAULTED_TOPIC0, SYNC_TOPIC0];
        for (uint256 i; i < 4; ++i) {
            if (on) SYSTEM.subscribe(chainId, pool, topics[i], REACTIVE_IGNORE, REACTIVE_IGNORE, REACTIVE_IGNORE);
            else SYSTEM.unsubscribe(chainId, pool, topics[i], REACTIVE_IGNORE, REACTIVE_IGNORE, REACTIVE_IGNORE);
        }
    }

    /// @notice Anyone can settle debt so a stalled contract can be revived.
    function coverDebt() external {
        _coverDebt();
    }

    /// @inheritdoc IReactive
    function react(LogRecord memory log_) external onlySystem {
        // Only act on events from an active registered pool. Never revert as a filter.
        uint256 idx = poolIndex[_key(log_.chainId, log_.contractAddress)];
        if (idx == 0 || !pools[idx - 1].active) return;
        bytes32 key = keccak256(abi.encode(log_.chainId, log_.txHash, log_.logIndex));
        if (seen[key]) return;
        seen[key] = true;

        address borrower = address(uint160(log_.topic1));
        if (log_.topic0 == SYNC_TOPIC0) {
            _sync(borrower, idx - 1);
            return;
        }
        if (!pools[idx - 1].trusted) return; // consumer-only pools cannot change anyone's record

        Passport storage p = passports[borrower];
        if (p.firstSeen == 0) p.firstSeen = uint64(block.timestamp);

        if (log_.topic0 == BORROWED_TOPIC0) {
            (uint256 amount,) = abi.decode(log_.data, (uint256, uint256));
            p.debt += amount;
            return; // debt is tracked; scoring happens on repay or default
        } else if (log_.topic0 == REPAID_TOPIC0) {
            (uint256 amount, bool late) = abi.decode(log_.data, (uint256, bool));
            p.debt = amount >= p.debt ? 0 : p.debt - amount;
            _recordRepayment(p, late);
        } else if (log_.topic0 == DEFAULTED_TOPIC0) {
            p.defaulted = true;
        } else {
            return;
        }

        _rescore(borrower, p);
    }

    /// @dev Score, apply the hard rules, explain only if the tier moved, then push quotas to every pool.
    function _rescore(address borrower, Passport storage p) internal {
        int256[6] memory x = _features(p);
        uint256 s = Mlp.score(x);
        uint8 newTier = _applyRules(p, Mlp.tier(s));
        bool tierChanged = newTier != p.tier;
        p.score = uint16(s);
        p.tier = newTier;
        p.version += 1;
        emit Scored(borrower, uint16(s), newTier, p.version);
        if (tierChanged) _explain(borrower, p, x, s); // six extra passes, only when the tier moves
        _pushQuotas(borrower, p);
    }

    function _recordRepayment(Passport storage p, bool late) internal {
        p.recentLate = uint8(((uint256(p.recentLate) << 1) | (late ? 1 : 0)) & 0x1F);
        if (p.recentCount < 5) p.recentCount += 1;
        if (late) {
            p.late += 1;
            p.streak = 0;
        } else {
            p.onTime += 1;
            p.streak += 1;
        }
    }

    /// @dev Hard rules around the model: a default is zero, cuts are immediate, raises climb one tier per period.
    function _applyRules(Passport storage p, uint8 modelTier) internal returns (uint8) {
        if (p.defaulted) return 0;
        if (modelTier <= p.tier) return modelTier;
        if (p.lastRaiseAt == 0 || block.timestamp >= uint256(p.lastRaiseAt) + raisePeriod) {
            p.lastRaiseAt = uint64(block.timestamp);
            return p.tier + 1;
        }
        return p.tier;
    }

    /// @dev Builds the six model inputs (all in [0, 1024]) exactly as model/train.py defines them.
    function _features(Passport storage p) internal view returns (int256[6] memory x) {
        uint256 on = p.onTime;
        uint256 tot = on + p.late;
        uint256 limit = tierLimit[p.tier];
        uint256 onTimeRecent = p.recentCount - _popcount(p.recentLate);
        uint256 age = block.timestamp - p.firstSeen;
        uint256 streak = p.streak;
        x[0] = int256((on > 10 ? 10 : on) * 1024 / 10);
        x[1] = tot == 0 ? int256(0) : int256(uint256(p.late) * 1024 / tot);
        x[2] = int256(onTimeRecent * 1024 / 5);
        x[3] = int256((p.debt > limit ? limit : p.debt) * 1024 / limit);
        x[4] = int256((age > HISTORY_WINDOW ? HISTORY_WINDOW : age) * 1024 / HISTORY_WINDOW);
        x[5] = int256((streak > 10 ? 10 : streak) * 1024 / 10);
    }

    function _explain(address borrower, Passport storage p, int256[6] memory x, uint256 s) internal {
        Reason memory r = Reason(NO_REASON, NO_REASON, 0, 0, true);
        if (p.defaulted) r.hurt = REASON_DEFAULT; // a hard rule, not a model sensitivity
        else _sensitivities(r, x, s);
        Reason storage rs = reasons[borrower];
        rs.helped = r.helped; rs.hurt = r.hurt; rs.helpedDelta = r.helpedDelta; rs.hurtDelta = r.hurtDelta; rs.set = true;
        emit Reasons(borrower, r.helped, r.helpedDelta, r.hurt, r.hurtDelta);
    }

    /// @dev Swap each input for its typical-borrower value and keep the largest rise and largest drop.
    function _sensitivities(Reason memory r, int256[6] memory x, uint256 s) internal pure {
        int256[6] memory b = Mlp.baseline();
        for (uint8 i; i < 6; ++i) {
            int256 d = int256(s) - int256(_scoreSwapped(x, i, b[i]));
            if (d > r.helpedDelta) { r.helpedDelta = int16(d); r.helped = i; }
            if (d < r.hurtDelta) { r.hurtDelta = int16(d); r.hurt = i; }
        }
    }

    function _scoreSwapped(int256[6] memory x, uint8 i, int256 v) internal pure returns (uint256 sc) {
        int256 old = x[i];
        x[i] = v;
        sc = Mlp.score(x);
        x[i] = old;
    }

    function _popcount(uint8 v) internal pure returns (uint256 c) {
        while (v != 0) { c += v & 1; v >>= 1; }
    }

    /// @notice The quota a pool should hold for a borrower now: its share of the tier limit, zero after a default.
    function quotaFor(address borrower, uint256 poolId) public view returns (uint256) {
        Passport storage p = passports[borrower];
        return p.defaulted ? 0 : tierLimit[p.tier] * pools[poolId].shareBps / MAX_BPS;
    }

    function _pushQuotas(address borrower, Passport storage p) internal {
        uint256 n = pools.length;
        for (uint256 i; i < n; ++i) {
            if (pools[i].active) _callback(borrower, i, p.version);
        }
    }

    /// @dev Resend the current quota to one pool. Nothing to send before the first score (the pool uses its starter quota).
    ///      The pool ignores it if it already has this version, so a sync can repair a missed callback but never roll back.
    function _sync(address borrower, uint256 poolId) internal {
        Passport storage p = passports[borrower];
        // Returning before the cooldown is deliberate: for an unscored wallet nothing is sent, and the cost of the event
        // itself is already paid when it arrives, so recording a cooldown here would only add a storage write.
        if (p.version == 0) return;
        uint256 last = lastSyncAt[borrower][poolId];
        if (last != 0 && block.timestamp < last + SYNC_COOLDOWN) return;
        lastSyncAt[borrower][poolId] = block.timestamp;
        _callback(borrower, poolId, p.version);
        emit Synced(borrower, poolId, p.version);
    }

    function _callback(address borrower, uint256 poolId, uint64 version) internal {
        Pool storage pl = pools[poolId];
        bytes memory payload = abi.encodeWithSignature(
            "setQuota(address,address,uint256,uint64)",
            address(0), // replaced by the proxy with this contract's address
            borrower,
            quotaFor(borrower, poolId),
            version
        );
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: pl.chainId,
                recipient: pl.pool,
                gasLimit: CALLBACK_GAS,
                payload: payload
            })
        );
    }
}
