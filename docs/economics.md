# Limit sizing: is the unsecured limit smaller than what it costs to earn?

This answers the bust-out question: *what stops a borrower from climbing the tiers, drawing the unsecured limit and defaulting?*
Short answer: **in the current build, only small stakes and the pool's own caps. The deployed tier limits (4 / 20 / 50 / 100) are
testnet demo values and do not satisfy the rule below. A real pilot must size limits so they do.** This note shows the rule, the numbers
that come from the shipped model, and the levers that need no contract change.

Everything derived here is produced by `model/economics.py` (run `.venv/bin/python model/economics.py`), which drives the same state
machine the contract uses (`model/replay.py`) with the shipped weights. No fee, gas or interest figure is assumed.

## The rule

A wallet that climbs to tier *t* and then defaults keeps the unsecured limit *L_t* it drew. The climb deters that only if it costs the
borrower at least *L_t*:

```
L_t  <=  (repayments needed to reach t)  x  (cost of one on-time cycle)  +  (value of the future credit lost by defaulting)
```

Equivalently, a bust-out at tier *t* breaks even when each on-time cycle costs `L_t / repayments` units (taking the future value as
zero, the conservative case). The cost of a cycle is what the borrower pays to borrow and repay on time: interest or fees plus gas.

## What the model needs to reach each tier (derived)

A clean wallet that borrows 1 unit and repays it on time each cycle:

| Tier | Unsecured limit (all pools) | On-time repayments needed | Break-even cost per cycle |
|---|---|---|---|
| 1 | 20 | 1 | 20.00 units |
| 2 | 50 | 2 | 25.00 units |
| 3 | 100 | 5 | 20.00 units |

Tier 3 figures assume a one-day raise period and one cycle a day, so it takes 96 hours (4 days) from the first event. The history input
only reaches full weight after a day, and raises climb one tier per raise period. On the testnet deployment (raise period 15 s, one
cycle every 40 s) tiers 1 and 2 are reached after 1 s and 41 s, and tier 3 is **not** reached in 60 cycles, because history needs
account age. Full output: `model/economics.py`.

## Reading it honestly

- Each cycle borrows 1 unit, so a cycle costs the borrower interest on 1 unit plus gas. The deployed pools charge **no interest or fee**, so a
  cycle costs only gas, far below the 20 to 25 units that would make a bust-out unprofitable. **With the deployed limits and free
  cycles, a one-wallet bust-out is profitable at tiers 1 to 3.** The loss to a pool is bounded by that wallet's limit, but it is real.
- One wallet is not the bound. Addresses are the identity today, so an attacker can run many wallets in parallel and multiply the loss.
  The planned fix is Sybil resistance (README roadmap); until then the starter quota (tier 0, 4 in total across pools) is the
  per-wallet cost of a fresh start.
- The one-tier-per-period ramp slows a climb but does not change the arithmetic: tier 1 is reached on the first on-time repayment.
- The synthetic data and the model do not enter this rule. It depends only on how fast the state machine lets a wallet climb.

## What a pilot can do without changing a contract

1. **Cap unsecured draws in the pool.** The integration kit leaves lending terms to each pool: the pool reads `unsecuredLimit(borrower)`
   and may lend less. A pilot pool can lend `min(unsecuredLimit, its own cap)` per wallet, sized so `cap <= repayments x cycle cost`.
2. **Charge for the cycle.** Interest or a fee per borrow-and-repay puts a floor under the cost of climbing. This is pool logic.
3. **Use collateral reduction, not unsecured loans.** A borrower who posts collateral loses it on default, so the unsecured part is only a
   discount on collateral (see "Realistic first deployment" in the README). The unsecured quota then adds exposure only up to the pool's cap.
4. **Curate admission.** Pools are admitted by the owner, so the set of lenders exposed to a bust-out is known.

## What would need a contract change (not in scope for this submission)

- Smaller or re-ranked tier limits (the `tierLimit` array is fixed at deployment).
- More repayments or more history before tier 1, which means new model thresholds or weights.
- A raise period measured in days instead of seconds (`raisePeriod` is a constructor parameter).
- Sybil resistance and rehabilitation (README roadmap).

## Status

This is a limit-sizing argument and a derivation, not a measurement of attacker behaviour. No attack was run against the deployment.
