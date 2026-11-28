// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { IPayable } from "@reactive/src/interfaces/IPayable.sol";
import { CatenaCredit } from "./CatenaCredit.sol";

/// @title CatenaPool
/// @notice Demo lending pool (fake money, accounting only), built on the CatenaCredit integration kit. Hybrid limit:
///         unsecured quota from the cross-chain repayment record plus half of the posted collateral. In collateralOnly
///         mode the pool ignores quotas, which the demo uses as the "before" case.
contract CatenaPool is CatenaCredit {
    error QuotaExceeded(uint256 requested, uint256 available);
    error NothingOwed();
    error NotYetDefaulted();

    /// @notice Seconds until a loan is due, and extra seconds before anyone may flag a default. Constructor
    ///         parameters so the demo can use seconds and a real deployment could use days.
    uint256 public immutable LOAN_PERIOD;
    uint256 public immutable GRACE;
    bool public immutable collateralOnly;

    mapping(address => uint256) public owed;
    mapping(address => uint256) public dueAt;
    mapping(address => uint256) public collateral;

    constructor(
        IPayable callbackProxy_,
        address reactive_,
        bool collateralOnly_,
        uint256 loanPeriod_,
        uint256 grace_,
        uint256 starterQuota_
    ) payable CatenaCredit(callbackProxy_, reactive_, starterQuota_) {
        collateralOnly = collateralOnly_;
        LOAN_PERIOD = loanPeriod_;
        GRACE = grace_;
    }

    function depositCollateral() external payable {
        collateral[msg.sender] += msg.value;
    }

    /// @notice Hybrid limit. A borrower flagged for default who still owes the defaulted loan cannot borrow at all: their
    ///         collateral is not a licence to draw again while the default is unresolved. After they repay, only the
    ///         secured part comes back. Collateral is accounting only in this demo: no withdrawal, no liquidation.
    function borrowLimit(address borrower) public view returns (uint256) {
        if (defaultFlagged[borrower] && owed[borrower] > 0) return 0;
        uint256 secured = collateral[borrower] / 2;
        if (collateralOnly) return secured;
        return unsecuredLimit(borrower) + secured;
    }

    function borrow(uint256 amount) external {
        uint256 limit = borrowLimit(msg.sender);
        uint256 newOwed = owed[msg.sender] + amount;
        if (newOwed > limit) revert QuotaExceeded(amount, limit > owed[msg.sender] ? limit - owed[msg.sender] : 0);
        owed[msg.sender] = newOwed;
        uint256 due = block.timestamp + LOAN_PERIOD; // timestamps, not blocks (Base Sepolia is 250ms)
        dueAt[msg.sender] = due;
        _reportBorrowed(msg.sender, amount, due);
    }

    function repay(uint256 amount) external {
        uint256 o = owed[msg.sender];
        if (o == 0) revert NothingOwed();
        if (amount > o) amount = o;
        owed[msg.sender] = o - amount;
        _reportRepaid(msg.sender, amount, block.timestamp > dueAt[msg.sender]);
    }

    /// @notice Anyone can flag a borrower who is past due + grace.
    function markDefault(address borrower) external {
        if (owed[borrower] == 0 || block.timestamp <= dueAt[borrower] + GRACE) revert NotYetDefaulted();
        _reportDefault(borrower);
    }
}
