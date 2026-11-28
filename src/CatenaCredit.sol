// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { IPayable } from "@reactive/src/interfaces/IPayable.sol";
import { AbstractCallback } from "@reactive/src/base/AbstractCallback.sol";

/// @title CatenaCredit
/// @notice The integration kit. A lending pool inherits this contract to take part in Catena: it reports loan events with
///         the `_report*` helpers, receives per-borrower quotas from the Catena reactive contract, and reads the result
///         with `unsecuredLimit`. Everything about how the pool lends (collateral, interest, terms) stays the pool's own.
///
///         Safety rules the kit enforces for every integration:
///         * Only the Catena reactive contract, through the callback proxy, can set a quota, and an older score version
///           can never overwrite a newer one.
///         * The starter quota (for wallets with no score yet) and a pause flag are set only by Catena, by a configuration
///           callback sent when the pool is admitted or removed. The operator cannot get the starter wrong: it is always
///           the pool's share of the tier-0 limit, so starter exposure across all pools never exceeds tier 0. Until
///           admitted the starter is zero, and a removed pool is paused, so it stops all unsecured lending at once.
///         * A default reported here removes the unsecured limit at once, without waiting for any callback.
///         * `requestSync` lets a borrower ask for their current quota (a pool that joined late, or missed a callback). It is
///           rate-limited per borrower and per pool, because every event costs the reactive contract gas on Lasna.
abstract contract CatenaCredit is AbstractCallback {
    // ---- events the Catena reactive contract subscribes to ----
    event Borrowed(address indexed borrower, uint256 amount, uint256 dueAt);
    event Repaid(address indexed borrower, uint256 amount, bool late);
    event Defaulted(address indexed borrower);
    event SyncRequested(address indexed borrower);

    // ---- callback result ----
    event QuotaSet(address indexed borrower, uint256 quota, uint64 version);
    event Configured(uint256 starterQuota, bool paused, uint64 version);

    error SyncTooSoon(uint256 nextAllowedAt);
    error SyncBudgetSpent(uint256 nextWindowAt);

    /// @notice Limit for a wallet with no score yet: this pool's share of the tier-0 limit, set by Catena on admission.
    uint256 public starterQuota;
    /// @notice Set by Catena when the pool is removed: no unsecured lending at all, whatever quotas were installed.
    bool public paused;
    uint64 public configVersion;
    /// @notice One sync per borrower per cooldown, and at most MAX_SYNCS_PER_WINDOW per pool per window. The pool-wide
    ///         budget bounds what many fresh wallets (a Sybil attack) can make the reactive contract spend.
    uint256 public constant SYNC_COOLDOWN = 10 minutes;
    uint256 public constant SYNC_WINDOW = 1 hours;
    uint256 public constant MAX_SYNCS_PER_WINDOW = 30;

    mapping(address => uint256) public quota;
    mapping(address => uint64) public scoreVersion;
    /// @notice Set the moment a default is reported here. Blocks unsecured credit at once (a default is permanent).
    mapping(address => bool) public defaultFlagged;
    mapping(address => uint256) public lastSyncAt;
    uint256 public syncWindowStart;
    uint256 public syncsInWindow;

    constructor(IPayable callbackProxy_, address reactive_) AbstractCallback(callbackProxy_, reactive_) {}

    // ---- callback (only the proxy, only the Catena reactive contract) ----

    /// @param reactive_ injected by the proxy (first 160 bits of payload); pass address(0) when encoding.
    function setQuota(address reactive_, address borrower, uint256 newQuota, uint64 version)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
    {
        if (version <= scoreVersion[borrower]) return; // stale or replayed update: ignore, do not revert
        scoreVersion[borrower] = version;
        quota[borrower] = newQuota;
        emit QuotaSet(borrower, newQuota, version);
    }

    /// @notice Pool configuration from Catena: the starter quota for this pool's share, and the pause flag. Versioned like
    ///         quotas, so a delayed older configuration can never undo a newer one (for example, un-pause a removed pool).
    function configure(address reactive_, uint256 starterQuota_, bool paused_, uint64 version)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
    {
        if (version <= configVersion) return;
        configVersion = version;
        starterQuota = starterQuota_;
        paused = paused_;
        emit Configured(starterQuota_, paused_, version);
    }

    /// @notice Public debt settlement so anyone can revive a pool stalled in callback debt.
    function coverDebt() external {
        _coverDebt();
    }

    /// @notice Ask Catena to resend the caller's current quota to this pool.
    function requestSync() external {
        uint256 last = lastSyncAt[msg.sender];
        if (last != 0 && block.timestamp < last + SYNC_COOLDOWN) revert SyncTooSoon(last + SYNC_COOLDOWN);
        if (block.timestamp >= syncWindowStart + SYNC_WINDOW) {
            syncWindowStart = block.timestamp;
            syncsInWindow = 0;
        }
        if (syncsInWindow >= MAX_SYNCS_PER_WINDOW) revert SyncBudgetSpent(syncWindowStart + SYNC_WINDOW);
        syncsInWindow += 1;
        lastSyncAt[msg.sender] = block.timestamp;
        emit SyncRequested(msg.sender);
    }

    // ---- views ----

    /// @notice History-based limit before any default: starter until the first score arrives, then the pushed quota.
    function quotaOf(address borrower) public view returns (uint256) {
        return scoreVersion[borrower] == 0 ? starterQuota : quota[borrower];
    }

    /// @notice What the pool may lend this borrower without collateral: zero once a default is reported here, and zero
    ///         for everyone while the pool is paused.
    function unsecuredLimit(address borrower) public view returns (uint256) {
        if (paused || defaultFlagged[borrower]) return 0;
        return quotaOf(borrower);
    }

    // ---- reporting helpers for the inheriting pool ----

    function _reportBorrowed(address borrower, uint256 amount, uint256 dueAt) internal {
        emit Borrowed(borrower, amount, dueAt);
    }

    function _reportRepaid(address borrower, uint256 amount, bool late) internal {
        emit Repaid(borrower, amount, late);
    }

    function _reportDefault(address borrower) internal {
        defaultFlagged[borrower] = true;
        emit Defaulted(borrower);
    }
}
