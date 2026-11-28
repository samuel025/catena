// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { Vm } from "forge-std/Vm.sol";
import { IPayable } from "@reactive/src/interfaces/IPayable.sol";
import { IReactive } from "@reactive/src/interfaces/IReactive.sol";
import { CatenaPool } from "../src/CatenaPool.sol";
import { CatenaReactive } from "../src/CatenaReactive.sol";
import { MockSystem } from "./Catena.t.sol";

/// Drives the whole system the way the network would, but in an adversarial order. Three wallets borrow, repay, post
/// collateral, get flagged for default and request syncs. Two trusted pools start at 35% each; mid-run a third trusted
/// pool (20%) and an untrusted consumer-only pool (10%) may join, and the untrusted one may be removed. Pool events reach
/// the reactive contract one at a time; callbacks are delivered in any order, late, more than once, or never. Every
/// property is checked as it happens and counted in `violations`, so a broken rule fails the run even though handler calls
/// themselves never revert the test.
contract CatenaHandler is Test {
    address constant SYS = 0x8888888888888888888888888888888888888888;
    uint256 constant RAISE_PERIOD = 60;
    bytes32 constant BORROWED = keccak256("Borrowed(address,uint256,uint256)");
    bytes32 constant REPAID = keccak256("Repaid(address,uint256,bool)");
    bytes32 constant DEFAULTED = keccak256("Defaulted(address)");
    bytes32 constant SYNC = keccak256("SyncRequested(address)");

    CatenaReactive public r;
    CatenaPool[] public pools;          // index = registry id
    uint256[] public chainOf;
    address payable public proxy = payable(address(0xB0B));
    address[3] public actors = [address(0xA11CE), address(0xB0B0), address(0xCA401)];
    bool public thirdAdded; bool public rogueAdded; bool public rogueRemoved;
    uint256 public rogueId = type(uint256).max;

    IReactive.LogRecord[] internal queue; // pool events not yet seen by the reactive contract
    uint256 internal next;                // next queue index to relay (events reach Lasna in order)
    uint256 internal txn;

    // ---- ghost state ----
    uint256 public violations;
    string public lastViolation;
    mapping(address => bool) public everDefaulted;
    mapping(address => uint8) public maxTierEver;
    mapping(address => bool) internal borrowedSinceRescore;
    mapping(address => bool) internal lastRescoreCut; // the last rescore lowered the tier (shrinks the debt-ratio scale)
    mapping(uint256 => mapping(address => uint64)) public maxDelivered;   // pool id => actor => version
    mapping(uint256 => mapping(address => uint256)) public quotaAtMax;    // quota carried by that version
    mapping(address => mapping(uint256 => uint256)) internal lastSyncCallback; // borrower => pool id => time

    constructor() {
        r = new CatenaReactive(RAISE_PERIOD); // this handler is the owner
        _admit(84532, 3500, true);
        _admit(1301, 3500, true);
    }

    function _admit(uint256 chainId, uint16 share, bool trusted) internal returns (uint256 id) {
        // No starter quota until Catena's admission configuration is delivered (by `deliver`, in any order).
        CatenaPool p = new CatenaPool(IPayable(proxy), address(r), false, 1 hours, 10 minutes);
        id = r.addPool(chainId, address(p), share, trusted);
        pools.push(p);
        chainOf.push(chainId);
        // In practice the admission configuration lands seconds after addPool, before anyone uses the pool. It stays in
        // the queue too, so `deliver` can replay it late (it must then be ignored as stale).
        _deliverConfig(MockSystem(SYS).n() - 1);
        if (p.starterQuota() != r.starterFor(share)) _fail("admission did not set the share's starter quota");
    }

    function poolCount() external view returns (uint256) { return pools.length; }

    function _fail(string memory why) internal { violations++; lastViolation = why; }

    function _actor(uint256 s) internal view returns (address) { return actors[s % 3]; }

    /// The limit the pool must enforce, written out independently of CatenaPool.borrowLimit.
    function _expectedLimit(CatenaPool p, address a) internal view returns (uint256) {
        bool flagged = p.defaultFlagged(a);
        if (flagged && p.owed(a) > 0) return 0;
        uint256 unsecured = (flagged || p.paused()) ? 0 : (p.scoreVersion(a) == 0 ? p.starterQuota() : p.quota(a));
        return unsecured + p.collateral(a) / 2;
    }

    function _capture(uint256 pi) internal {
        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 i; i < logs.length; ++i) {
            if (logs[i].emitter != address(pools[pi])) continue;
            bytes32 t0 = logs[i].topics[0];
            if (t0 != BORROWED && t0 != REPAID && t0 != DEFAULTED && t0 != SYNC) continue;
            IReactive.LogRecord memory l;
            l.chainId = chainOf[pi];
            l.contractAddress = address(pools[pi]);
            l.topic0 = uint256(t0);
            l.topic1 = uint256(logs[i].topics[1]);
            l.data = logs[i].data;
            l.txHash = ++txn;
            l.opCode = 2;
            queue.push(l);
        }
    }

    // ---- registry actions ----

    function admitThirdPool() external {
        if (thirdAdded) return;
        thirdAdded = true;
        _admit(84532, 2000, true); // a second pool on Base, taken from the reserve
    }

    function admitRoguePool() external {
        if (rogueAdded) return;
        rogueAdded = true;
        rogueId = _admit(1301, 1000, false); // consumer-only: may lend against quotas, must not change records
    }

    /// Try to admit a pool with more than the unallocated reserve: it must be refused.
    function overAllocate(uint256 extra) external {
        uint16 reserve = r.reserveBps();
        uint16 ask = uint16(bound(extra, uint256(reserve) + 1, uint256(reserve) + 5000));
        try r.addPool(10, address(uint160(0xD00D + extra % 1000)), ask, true) {
            _fail("a pool was admitted with more than the reserve");
        } catch { }
    }

    function removeRoguePool() external {
        if (!rogueAdded || rogueRemoved) return;
        rogueRemoved = true;
        r.removePool(rogueId);
        _deliverConfig(MockSystem(SYS).n() - 1);
        if (!pools[rogueId].paused()) _fail("a removed pool was not paused");
    }

    // ---- user actions ----

    function borrow(uint256 actorSeed, uint256 poolSeed, uint256 amount) external {
        address a = _actor(actorSeed);
        uint256 pi = poolSeed % pools.length;
        CatenaPool p = pools[pi];
        amount = bound(amount, 1, 60 ether);
        uint256 limit = _expectedLimit(p, a);
        bool shouldPass = p.owed(a) + amount <= limit;
        vm.recordLogs();
        vm.prank(a);
        try p.borrow(amount) {
            if (!shouldPass) _fail("borrow above the limit succeeded");
            if (p.owed(a) > limit) _fail("owed exceeds the limit after a borrow");
        } catch {
            if (shouldPass) _fail("borrow within the limit reverted");
        }
        _capture(pi);
    }

    function repay(uint256 actorSeed, uint256 poolSeed, uint256 amount) external {
        address a = _actor(actorSeed);
        uint256 pi = poolSeed % pools.length;
        CatenaPool p = pools[pi];
        if (p.owed(a) == 0) return;
        amount = amount % 2 == 0 ? p.owed(a) : bound(amount, 1, p.owed(a)); // half the time, repay in full
        vm.recordLogs();
        vm.prank(a);
        p.repay(amount);
        _capture(pi);
    }

    function depositCollateral(uint256 actorSeed, uint256 poolSeed, uint256 amount) external {
        address a = _actor(actorSeed);
        amount = bound(amount, 1, 20 ether);
        vm.deal(a, amount);
        vm.prank(a);
        pools[poolSeed % pools.length].depositCollateral{ value: amount }();
    }

    function markDefault(uint256 actorSeed, uint256 poolSeed) external {
        address a = _actor(actorSeed);
        uint256 pi = poolSeed % pools.length;
        CatenaPool p = pools[pi];
        if (p.owed(a) == 0) return;
        if (block.timestamp <= p.dueAt(a) + p.GRACE()) vm.warp(p.dueAt(a) + p.GRACE() + 1);
        vm.recordLogs();
        p.markDefault(a);
        if (p.borrowLimit(a) != 0) _fail("flagged borrower who still owes has a nonzero limit");
        _capture(pi);
    }

    function requestSync(uint256 actorSeed, uint256 poolSeed) external {
        address a = _actor(actorSeed);
        uint256 pi = poolSeed % pools.length;
        vm.recordLogs();
        vm.prank(a);
        try pools[pi].requestSync() { } catch { }
        _capture(pi);
    }

    /// A buggy or malicious integration that emits SyncRequested without the kit's rate limits: Lasna's own cooldown
    /// must still hold.
    function rawSync(uint256 actorSeed, uint256 poolSeed) external {
        uint256 pi = poolSeed % pools.length;
        IReactive.LogRecord memory l;
        l.chainId = chainOf[pi];
        l.contractAddress = address(pools[pi]);
        l.topic0 = uint256(SYNC);
        l.topic1 = uint256(uint160(_actor(actorSeed)));
        l.txHash = ++txn;
        l.opCode = 2;
        queue.push(l);
    }

    function warp(uint256 secs) external {
        vm.warp(block.timestamp + bound(secs, 1, 2 hours));
    }

    // ---- network actions ----

    /// Deliver the next pool event to the reactive contract and check the scoring rules on the result.
    function relay() external {
        if (next >= queue.length) return;
        IReactive.LogRecord memory l = queue[next++];
        address a = address(uint160(l.topic1));
        (, , , , , bool def0, uint8 tier0, uint16 score0, , , uint64 raise0, ) = r.passports(a);
        bytes32 before = _passportHash(a);
        uint256 reqs0 = MockSystem(SYS).n();
        bool fromUntrusted = rogueAdded && l.contractAddress == address(pools[rogueId]);

        vm.prank(SYS);
        r.react(l);

        (, , , , , bool def1, uint8 tier1, uint16 score1, uint64 ver1, , , ) = r.passports(a);
        if (tier1 > maxTierEver[a]) maxTierEver[a] = tier1;
        if ((fromUntrusted || bytes32(l.topic0) == SYNC) && _passportHash(a) != before) {
            _fail("an untrusted pool or a sync request changed a record");
        }
        if (everDefaulted[a] && !def1) _fail("a default was forgotten");
        if (def1) everDefaulted[a] = true;
        if (def1 && tier1 != 0) _fail("defaulted borrower has a nonzero tier");
        if (tier1 > tier0) {
            if (tier1 != tier0 + 1) _fail("tier rose by more than one step");
            if (raise0 != 0 && block.timestamp < uint256(raise0) + RAISE_PERIOD) _fail("tier rose inside the raise period");
        }
        if (!fromUntrusted && bytes32(l.topic0) == REPAID) {
            (, bool late) = abi.decode(l.data, (uint256, bool));
            if (!late && !def0 && !borrowedSinceRescore[a]) {
                if (tier1 < tier0) _fail("an on-time repayment with no new borrowing lowered the tier");
                if (ver1 > 1 && !lastRescoreCut[a] && score1 < score0) _fail("an on-time repayment lowered the score");
            }
        }
        if (!fromUntrusted && bytes32(l.topic0) != SYNC) {
            if (bytes32(l.topic0) == BORROWED) {
                borrowedSinceRescore[a] = true;
            } else {
                borrowedSinceRescore[a] = false;
                lastRescoreCut[a] = tier1 < tier0;
            }
        }
        _checkNewCallbacks(reqs0, a, def1, tier1);
        if (bytes32(l.topic0) == SYNC) _checkSync(l, a, reqs0);
    }

    /// Lasna answers at most one sync per borrower per pool per cooldown.
    function _checkSync(IReactive.LogRecord memory l, address a, uint256 reqs0) internal {
        if (MockSystem(SYS).n() == reqs0) return;
        uint256 pi = r.poolIndex(keccak256(abi.encode(l.chainId, l.contractAddress))) - 1;
        uint256 last = lastSyncCallback[a][pi];
        if (last != 0 && block.timestamp < last + r.SYNC_COOLDOWN()) _fail("a sync was answered inside the cooldown");
        lastSyncCallback[a][pi] = block.timestamp;
    }

    /// Every callback requested goes to an active pool, carries that pool's share of the tier limit, and zero for a
    /// defaulted borrower.
    function _checkNewCallbacks(uint256 reqs0, address a, bool def1, uint8 tier1) internal {
        uint256 reqs1 = MockSystem(SYS).n();
        for (uint256 i = reqs0; i < reqs1; ++i) {
            if (_isConfig(i)) { _fail("react() sent a configuration callback"); continue; }
            (uint256 pi, address who, uint256 q, ) = _decode(i);
            (, , uint16 share, , bool active) = r.pools(pi);
            if (!active) _fail("callback requested for a removed pool");
            if (who == a && def1 && q != 0) _fail("callback for a defaulted borrower carries a nonzero quota");
            if (who == a && !def1 && q != r.tierLimit(tier1) * share / 10_000) _fail("callback quota is not the pool's share");
        }
    }

    /// Send an event the reactive contract has already processed once more: it must change nothing.
    function replay(uint256 seed) external {
        if (next == 0) return;
        IReactive.LogRecord memory l = queue[seed % next];
        address a = address(uint160(l.topic1));
        bytes32 before = _passportHash(a);
        uint256 reqs0 = MockSystem(SYS).n();
        vm.prank(SYS);
        r.react(l);
        if (_passportHash(a) != before) _fail("a duplicate event changed the passport");
        if (MockSystem(SYS).n() != reqs0) _fail("a duplicate event requested callbacks");
    }

    /// Deliver any requested callback, in any order and possibly again: the pool must keep the newest version.
    function deliver(uint256 seed) external {
        uint256 n = MockSystem(SYS).n();
        if (n == 0) return;
        if (_isConfig(seed % n)) { _deliverConfig(seed % n); return; }
        (uint256 pi, address who, uint256 q, uint64 v) = _decode(seed % n);
        vm.prank(proxy);
        pools[pi].setQuota(address(r), who, q, v);
        if (v > maxDelivered[pi][who]) { maxDelivered[pi][who] = v; quotaAtMax[pi][who] = q; }
    }

    function _isConfig(uint256 i) internal view returns (bool) {
        bytes memory p = MockSystem(SYS).get(i).payload;
        return bytes4(p) == bytes4(keccak256("configure(address,uint256,bool,uint64)"));
    }

    function _deliverConfig(uint256 i) internal {
        MockSystem.Req memory req = MockSystem(SYS).get(i);
        bytes memory p = req.payload;
        bytes memory args = new bytes(p.length - 4);
        for (uint256 k; k < args.length; ++k) args[k] = p[k + 4];
        (, uint256 starter, bool paused_, uint64 v) = abi.decode(args, (address, uint256, bool, uint64));
        vm.prank(proxy);
        CatenaPool(payable(req.recipient)).configure(address(r), starter, paused_, v);
    }

    function _passportHash(address a) internal view returns (bytes32) {
        (, bytes memory raw) = address(r).staticcall(abi.encodeCall(r.passports, (a)));
        return keccak256(raw);
    }

    function _decode(uint256 i) internal view returns (uint256 pi, address who, uint256 q, uint64 v) {
        MockSystem.Req memory req = MockSystem(SYS).get(i);
        bytes memory p = req.payload;
        bytes memory args = new bytes(p.length - 4);
        for (uint256 k; k < args.length; ++k) args[k] = p[k + 4];
        (, who, q, v) = abi.decode(args, (address, address, uint256, uint64));
        pi = r.poolIndex(keccak256(abi.encode(req.chainId, req.recipient))) - 1;
    }
}

/// forge-config: default.invariant.runs = 96
/// forge-config: default.invariant.depth = 150
contract CatenaInvariantTest is Test {
    address constant SYS = 0x8888888888888888888888888888888888888888;
    CatenaHandler h;
    CatenaReactive r;

    function setUp() public {
        vm.etch(SYS, address(new MockSystem()).code);
        h = new CatenaHandler();
        r = h.r();
        bytes4[] memory sel = new bytes4[](14);
        sel[0] = h.borrow.selector; sel[1] = h.repay.selector; sel[2] = h.depositCollateral.selector;
        sel[3] = h.markDefault.selector; sel[4] = h.warp.selector; sel[5] = h.relay.selector; sel[6] = h.deliver.selector;
        sel[7] = h.replay.selector; sel[8] = h.requestSync.selector; sel[9] = h.admitThirdPool.selector;
        sel[10] = h.admitRoguePool.selector; sel[11] = h.removeRoguePool.selector; sel[12] = h.overAllocate.selector; sel[13] = h.rawSync.selector;
        targetSelector(FuzzSelector({ addr: address(h), selectors: sel }));
        targetContract(address(h));
    }

    function _pool(uint256 i) internal view returns (CatenaPool) { return h.pools(i); }

    /// Every rule checked during the run held (borrow limit, default permanence, slow climb, on-time monotonicity,
    /// zero quota for defaulters, shares in callbacks, untrusted pools and syncs never changing a record).
    function invariant_noRuleBroken() public view {
        assertEq(h.violations(), 0, h.lastViolation());
    }

    /// Shares never exceed the whole limit and the reserve is never issued twice.
    function invariant_sharesWithinTheWhole() public view {
        uint256 sum;
        for (uint256 i; i < r.poolCount(); ++i) { (, , uint16 share, , ) = r.pools(i); sum += share; }
        assertEq(sum, r.allocatedBps());
        assertLe(sum, 10_000);
    }

    /// Starter quotas across all pools add up to no more than the tier-0 limit.
    function invariant_starterExposureWithinTierZero() public view {
        uint256 sum;
        for (uint256 i; i < h.poolCount(); ++i) sum += _pool(i).starterQuota();
        assertLe(sum, r.tierLimit(0));
    }

    /// The core safety property as pools join: the unsecured quotas installed across all pools never add up to more than
    /// the highest tier limit the borrower has reached, whatever order callbacks arrive in.
    function invariant_installedExposureWithinTierLimit() public view {
        for (uint256 k; k < 3; ++k) {
            address a = h.actors(k);
            uint256 sum;
            for (uint256 i; i < h.poolCount(); ++i) sum += _pool(i).quotaOf(a);
            assertLe(sum, r.tierLimit(h.maxTierEver(a)), "installed quotas exceed the tier limit");
        }
    }

    /// Each pool holds exactly the quota from the newest callback it received, whatever the delivery order.
    function invariant_poolKeepsNewestVersion() public view {
        for (uint256 pi; pi < h.poolCount(); ++pi) {
            for (uint256 k; k < 3; ++k) {
                address a = h.actors(k);
                assertEq(_pool(pi).scoreVersion(a), h.maxDelivered(pi, a), "pool version is not the newest delivered");
                if (h.maxDelivered(pi, a) > 0) assertEq(_pool(pi).quota(a), h.quotaAtMax(pi, a), "pool quota is not from the newest version");
            }
        }
    }

    /// A borrower flagged for default on a pool gets no unsecured credit there, even after repaying: only collateral counts.
    function invariant_flaggedHasNoUnsecuredCredit() public view {
        for (uint256 pi; pi < h.poolCount(); ++pi) {
            for (uint256 k; k < 3; ++k) {
                address a = h.actors(k);
                CatenaPool p = _pool(pi);
                if (p.defaultFlagged(a)) assertLe(p.borrowLimit(a), p.collateral(a) / 2);
                if (p.defaultFlagged(a) && p.owed(a) > 0) assertEq(p.borrowLimit(a), 0);
            }
        }
    }

    /// A removed pool stays paused, even when its older admission configuration is delivered again later.
    function invariant_removedPoolStaysPaused() public view {
        if (h.rogueRemoved()) assertTrue(_pool(h.rogueId()).paused(), "a removed pool was un-paused");
    }

    /// A paused (removed) pool lends nothing unsecured, whatever quotas it still holds.
    function invariant_pausedPoolLendsNoUnsecuredCredit() public view {
        for (uint256 pi; pi < h.poolCount(); ++pi) {
            CatenaPool p = _pool(pi);
            if (!p.paused()) continue;
            for (uint256 k; k < 3; ++k) {
                address a = h.actors(k);
                assertEq(p.unsecuredLimit(a), 0);
                assertLe(p.borrowLimit(a), p.collateral(a) / 2);
            }
        }
    }

    /// Once a pool has the newest version for a defaulted borrower, its unsecured quota is zero.
    function invariant_defaulterHasZeroQuotaOnceSynced() public view {
        for (uint256 k; k < 3; ++k) {
            address a = h.actors(k);
            (, , , , , bool def, , , uint64 ver, , , ) = r.passports(a);
            if (!def) continue;
            for (uint256 pi; pi < h.poolCount(); ++pi) {
                if (_pool(pi).scoreVersion(a) == ver) assertEq(_pool(pi).quotaOf(a), 0, "synced pool gives a defaulter credit");
            }
        }
    }
}
