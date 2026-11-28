// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { IPayable } from "@reactive/src/interfaces/IPayable.sol";
import { CatenaCredit } from "../CatenaCredit.sol";

/// @title CreditLinePool
/// @notice A second, independently written integration of the CatenaCredit kit, deliberately unlike CatenaPool: no
///         collateral at all, one open draw per borrower that must be repaid in full, a fixed term per draw, and only the
///         lender can declare a default. It shows that a pool keeps its own lending rules and only has to report three
///         kinds of event and read `unsecuredLimit`. Accounting only, no funds move.
contract CreditLinePool is CatenaCredit {
    error NotLender();
    error DrawOpen();
    error NoDraw();
    error OverLimit(uint256 limit);
    error MustRepayInFull(uint256 owed);
    error NotOverdue();

    address public immutable lender;
    uint256 public immutable TERM;

    struct Draw { uint128 amount; uint64 due; }
    mapping(address => Draw) public draws;

    constructor(IPayable callbackProxy_, address reactive_, uint256 term_, uint256 starterQuota_)
        CatenaCredit(callbackProxy_, reactive_, starterQuota_)
    {
        lender = msg.sender;
        TERM = term_;
    }

    function draw(uint128 amount) external {
        if (draws[msg.sender].amount != 0) revert DrawOpen();
        uint256 limit = unsecuredLimit(msg.sender);
        if (amount == 0 || amount > limit) revert OverLimit(limit);
        uint64 due = uint64(block.timestamp + TERM);
        draws[msg.sender] = Draw(amount, due);
        _reportBorrowed(msg.sender, amount, due);
    }

    function repayInFull(uint256 amount) external {
        Draw memory d = draws[msg.sender];
        if (d.amount == 0) revert NoDraw();
        if (amount != d.amount) revert MustRepayInFull(d.amount);
        delete draws[msg.sender];
        _reportRepaid(msg.sender, amount, block.timestamp > d.due);
    }

    function declareDefault(address borrower) external {
        if (msg.sender != lender) revert NotLender();
        Draw memory d = draws[borrower];
        if (d.amount == 0) revert NoDraw();
        if (block.timestamp <= d.due) revert NotOverdue();
        _reportDefault(borrower);
    }
}
