// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { IPayable } from "@reactive/src/interfaces/IPayable.sol";
import { IReactive } from "@reactive/src/interfaces/IReactive.sol";
import { CatenaPool } from "../src/CatenaPool.sol";
import { CatenaCredit } from "../src/CatenaCredit.sol";
import { CatenaReactive } from "../src/CatenaReactive.sol";
import { CreditLinePool } from "../src/examples/CreditLinePool.sol";
import { MockSystem, settle } from "./Catena.t.sol";

/// The extensible registry: pools joining from the reserve, trusted vs consumer-only pools, removal, late joiners
/// syncing, the sync rate limits, and a second, independently written pool (CreditLinePool) built on the kit.
contract RegistryTest is Test {
    address constant SYS = 0x8888888888888888888888888888888888888888;
    address payable proxy = payable(address(0xB0B));
    address ada = address(0xADA);
    uint256 constant BASE = 84532;
    uint256 constant UNI = 1301;
    bytes32 constant REPAID = keccak256("Repaid(address,uint256,bool)");
    bytes32 constant DEFAULTED = keccak256("Defaulted(address)");
    bytes32 constant SYNC = keccak256("SyncRequested(address)");

    CatenaReactive r;
    CatenaPool a; // Base, 40%
    CatenaPool b; // Unichain, 40%
    uint256 txn;

    function setUp() public {
        vm.etch(SYS, address(new MockSystem()).code);
        r = new CatenaReactive(60);
        a = _pool(4000);
        b = _pool(4000);
        r.addPool(BASE, address(a), 4000, true);
        r.addPool(UNI, address(b), 4000, true);
        _settle();
    }

    function _pool(uint16) internal returns (CatenaPool) {
        return new CatenaPool(IPayable(proxy), address(r), false, 1 hours, 10 minutes);
    }

    /// Deliver every pending callback (admission configurations included) and start counting from zero.
    function _settle() internal { settle(SYS, proxy, address(r)); }

    function _event(uint256 chainId, address pool, bytes32 topic0, bool late) internal {
        IReactive.LogRecord memory l;
        l.chainId = chainId; l.contractAddress = pool; l.topic0 = uint256(topic0); l.topic1 = uint256(uint160(ada));
        l.data = topic0 == REPAID ? abi.encode(uint256(1 ether), late) : bytes("");
        l.txHash = ++txn; l.opCode = 2;
        vm.prank(SYS);
        r.react(l);
    }

    function _reqs() internal view returns (uint256) { return MockSystem(SYS).n(); }

    function _req(uint256 i) internal view returns (address recipient, uint256 q, uint64 v) {
        MockSystem.Req memory x = MockSystem(SYS).get(i);
        bytes memory p = x.payload;
        bytes memory args = new bytes(p.length - 4);
        for (uint256 k; k < args.length; ++k) args[k] = p[k + 4];
        (, , q, v) = abi.decode(args, (address, address, uint256, uint64));
        recipient = x.recipient;
    }

    function _deliver(uint256 i) internal {
        (address to, uint256 q, uint64 v) = _req(i);
        vm.prank(proxy);
        CatenaCredit(payable(to)).setQuota(address(r), ada, q, v);
    }

    // ---- registry ----

    function test_reserveAndShares() public {
        assertEq(r.allocatedBps(), 8000);
        assertEq(r.reserveBps(), 2000);
        assertEq(r.starterFor(4000), 1.6 ether); // 40% of the 4-unit tier-0 limit
        vm.expectRevert(abi.encodeWithSelector(CatenaReactive.ShareTooLarge.selector, uint16(2000)));
        r.addPool(BASE, address(0xC0), 2001, true);
        vm.expectRevert(CatenaReactive.PoolExists.selector);
        r.addPool(BASE, address(a), 1000, true);
        vm.prank(address(0xBAD));
        vm.expectRevert(CatenaReactive.NotOwner.selector);
        r.addPool(BASE, address(0xC0), 1000, true);
    }

    function test_quotasAreEachPoolsShare() public {
        _event(BASE, address(a), REPAID, false); // tier 1: total 20
        assertEq(_reqs(), 2);
        (, uint256 q0,) = _req(0);
        (, uint256 q1,) = _req(1);
        assertEq(q0, 8 ether); assertEq(q1, 8 ether); // 40% each; 20% of the limit is unallocated
    }

    function test_removedShareIsNotReissued() public {
        CatenaPool c = _pool(2000);
        uint256 id = r.addPool(BASE, address(c), 2000, true);
        r.removePool(id);
        assertEq(r.reserveBps(), 0); // the removed pool may still hold quotas it was sent
        vm.expectRevert(abi.encodeWithSelector(CatenaReactive.ShareTooLarge.selector, uint16(0)));
        r.addPool(UNI, address(0xC1), 1, true);
    }

    function test_removedPoolIsIgnoredAndGetsNoCallbacks() public {
        CatenaPool c = _pool(2000);
        uint256 id = r.addPool(BASE, address(c), 2000, true);
        r.removePool(id);
        _settle();
        _event(BASE, address(c), REPAID, false);
        assertEq(_reqs(), 0);                      // its events are ignored
        _event(BASE, address(a), REPAID, false);
        assertEq(_reqs(), 2);                      // callbacks only to the two active pools
    }

    function test_untrustedPoolCannotChangeRecordsButReceivesQuotas() public {
        CatenaPool c = _pool(2000);
        r.addPool(UNI, address(c), 2000, false);
        _settle();
        _event(UNI, address(c), REPAID, false);
        _event(UNI, address(c), DEFAULTED, false);
        assertEq(r.tierOf(ada), 0);
        (, , , , , bool defaulted, , , uint64 version, , , ) = r.passports(ada);
        assertFalse(defaulted); assertEq(version, 0);
        _event(BASE, address(a), REPAID, false);   // a trusted pool scores the wallet
        assertEq(_reqs(), 3);                       // and the consumer-only pool gets its 20% too
        (address to, uint256 q,) = _req(2);
        assertEq(to, address(c)); assertEq(q, 4 ether);
    }

    // ---- late joiner and sync ----

    function test_lateJoinerSyncsAnExistingWallet() public {
        _event(BASE, address(a), REPAID, false);    // Ada reaches tier 1 on the original pools
        CatenaPool c = _pool(2000);
        r.addPool(BASE, address(c), 2000, true);
        _settle();                                  // the admission configuration arrives: starter = 20% of tier 0
        assertEq(c.quotaOf(ada), 0.8 ether);        // the new pool does not know her yet: starter only

        vm.prank(ada);
        c.requestSync();
        uint256 before_ = _reqs();
        _event(BASE, address(c), SYNC, false);
        assertEq(_reqs(), before_ + 1);             // one callback, to the new pool only
        _deliver(before_);
        assertEq(c.quotaOf(ada), 4 ether);          // 20% of the tier-1 total of 20
    }

    function test_syncNeverChangesTheRecordAndIsRateLimitedOnLasna() public {
        _event(BASE, address(a), REPAID, false);
        (, , , , , , uint8 tier, uint16 score, uint64 version, , , ) = r.passports(ada);
        uint256 before_ = _reqs();
        _event(BASE, address(a), SYNC, false);
        _event(BASE, address(a), SYNC, false);      // a second request inside the cooldown
        assertEq(_reqs(), before_ + 1);
        (, , , , , , uint8 tier2, uint16 score2, uint64 version2, , , ) = r.passports(ada);
        assertEq(tier2, tier); assertEq(score2, score); assertEq(version2, version);
        vm.warp(block.timestamp + 10 minutes);
        _event(BASE, address(a), SYNC, false);
        assertEq(_reqs(), before_ + 2);
    }

    function test_syncForAnUnscoredWalletSendsNothing() public {
        _event(BASE, address(a), SYNC, false);
        assertEq(_reqs(), 0);
    }

    function test_syncRepairsAMissedCut() public {
        _event(BASE, address(a), REPAID, false);
        _deliver(1);                                // pool b receives the tier-1 quota (8)
        _event(BASE, address(a), DEFAULTED, false); // the zero callback to b (index 3) is lost
        assertEq(b.quotaOf(ada), 8 ether);
        uint256 before_ = _reqs();
        _event(UNI, address(b), SYNC, false);
        _deliver(before_);
        assertEq(b.quotaOf(ada), 0);
    }

    function test_poolSideSyncLimits() public {
        vm.startPrank(ada);
        a.requestSync();
        vm.expectRevert();
        a.requestSync();                            // per-borrower cooldown
        vm.stopPrank();
        for (uint160 i = 1; i < 30; ++i) { vm.prank(address(i + 1000)); a.requestSync(); }
        vm.prank(address(0xF00));
        vm.expectRevert();
        a.requestSync();                            // pool-wide budget: 30 per hour, whatever the number of wallets
        vm.warp(block.timestamp + 1 hours);
        vm.prank(address(0xF00));
        a.requestSync();
    }

    // ---- a second, independently written pool ----

    function test_creditLinePoolIntegratesThroughTheKit() public {
        CreditLinePool line = new CreditLinePool(IPayable(proxy), address(r), 1 hours);
        r.addPool(UNI, address(line), 2000, true);
        _settle();

        vm.startPrank(ada);
        vm.expectRevert();
        line.draw(1 ether);                          // starter is 0.8 here
        line.draw(0.8 ether);
        vm.expectRevert();
        line.repayInFull(0.5 ether);                 // this pool's own rule: repay in full
        line.repayInFull(0.8 ether);
        vm.stopPrank();

        // Its Repaid event scores the wallet like any trusted pool, and every pool gets its share.
        IReactive.LogRecord memory l;
        l.chainId = UNI; l.contractAddress = address(line); l.topic0 = uint256(REPAID); l.topic1 = uint256(uint160(ada));
        l.data = abi.encode(uint256(0.8 ether), false); l.txHash = ++txn; l.opCode = 2;
        vm.prank(SYS);
        r.react(l);
        assertEq(r.tierOf(ada), 1);
        assertEq(_reqs(), 3);
        _deliver(2);
        assertEq(line.unsecuredLimit(ada), 4 ether);

        // Only the lender may declare a default, and only after the term.
        vm.prank(ada);
        line.draw(4 ether);
        vm.expectRevert(CreditLinePool.NotOverdue.selector);
        line.declareDefault(ada);
        vm.warp(block.timestamp + 1 hours + 1);
        vm.prank(address(0xBAD));
        vm.expectRevert(CreditLinePool.NotLender.selector);
        line.declareDefault(ada);
        line.declareDefault(ada);
        assertEq(line.unsecuredLimit(ada), 0);       // blocked locally at once
    }

    // ---- configuration pushed by Catena (admission, removal) and the pool cap ----

    function test_admissionSetsTheStarterQuota() public {
        CatenaPool c = _pool(2000);
        assertEq(c.starterQuota(), 0);              // not admitted: no unsecured credit at all
        r.addPool(BASE, address(c), 2000, true);
        assertEq(_reqs(), 1);                       // one configuration callback, to the new pool only
        _settle();
        assertEq(c.starterQuota(), r.starterFor(2000));
        assertFalse(c.paused());
    }

    function test_removalPausesThePoolWhateverItWasSent() public {
        CatenaPool c = _pool(2000);
        uint256 id = r.addPool(BASE, address(c), 2000, true);
        _event(BASE, address(a), REPAID, false);    // Ada scores; c receives its 20%: 4
        _settle();
        assertEq(c.unsecuredLimit(ada), 4 ether);
        r.removePool(id);
        _settle();
        assertTrue(c.paused());
        assertEq(c.unsecuredLimit(ada), 0);         // the installed quota no longer lends anything
        assertEq(c.borrowLimit(ada), 0);
        vm.prank(ada);
        vm.expectRevert();
        c.borrow(1);
    }

    function test_aStaleConfigurationCannotUnpause() public {
        CatenaPool c = _pool(2000);
        uint256 id = r.addPool(BASE, address(c), 2000, true);   // config v1: active
        r.removePool(id);                                       // config v2: paused
        uint256 n = _reqs();
        vm.startPrank(proxy);
        c.configure(address(r), 0, true, 2);                    // v2 arrives first
        c.configure(address(r), 0.8 ether, false, 1);           // then the delayed v1
        vm.stopPrank();
        assertTrue(c.paused());
        assertEq(c.starterQuota(), 0);
        assertEq(n, 2);
    }

    function test_onlyCatenaCanConfigure() public {
        vm.expectRevert();
        a.configure(address(r), 100 ether, false, 99);          // not the proxy
        vm.prank(proxy);
        vm.expectRevert();
        a.configure(address(0xBAD), 100 ether, false, 99);     // the proxy, but not our reactive contract
    }

    function test_resendConfig() public {
        CatenaPool c = _pool(2000);
        uint256 id = r.addPool(BASE, address(c), 2000, true);
        MockSystem(SYS).clear();                                // the first configuration was lost
        assertEq(c.starterQuota(), 0);
        r.resendConfig(id);
        _settle();
        assertEq(c.starterQuota(), r.starterFor(2000));
        vm.prank(address(0xBAD));
        vm.expectRevert(CatenaReactive.NotOwner.selector);
        r.resendConfig(id);
    }

    function test_poolCountIsCapped() public {
        uint256 max = r.MAX_POOLS();
        for (uint256 i = r.poolCount(); i < max; ++i) r.addPool(BASE + 10 + i, address(uint160(0xF000 + i)), 1, true);
        vm.expectRevert(CatenaReactive.TooManyPools.selector);
        r.addPool(BASE, address(0xFFFF), 1, true);
    }

    /// Lasna silently drops callbacks with a 100k gas limit (observed on testnet), so every callback Catena requests,
    /// quota or configuration, must ask for at least 200k.
    function test_everyCallbackAsksForEnoughGas() public {
        CatenaPool c = _pool(2000);
        uint256 id = r.addPool(BASE, address(c), 2000, true);   // configuration
        _event(BASE, address(a), REPAID, false);                // quotas
        _event(BASE, address(a), SYNC, false);                  // sync
        r.removePool(id);                                       // pause
        r.resendConfig(id);                                     // resend
        uint256 n = _reqs();
        assertGt(n, 5);
        for (uint256 i; i < n; ++i) assertGe(MockSystem(SYS).get(i).gasLimit, 200_000);
    }
}
