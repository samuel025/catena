# Pilot proposal: a first deployment beyond the hackathon

One page. Catena today is a working testnet system (Reactive Lasna, Base Sepolia, Unichain Sepolia). This describes the smallest
real deployment that would be responsible to try, and what must happen first. It is a proposal, not a commitment, and every figure
marked "to measure" is unknown today.

## Shape of the pilot

- **2 to 3 lending pools, curated.** Admission is owner-gated by design (`addPool`), because pool events are trusted input. Start with pools
  whose operators we know. The deployment already runs two `CatenaPool`s and one independently written `CreditLinePool`, which is the
  size of pilot proposed here.
- **Capped limits.** Each pilot pool caps unsecured draws per wallet below the quota Catena pushes, sized by the rule in
  [economics.md](economics.md) (`cap <= repayments needed x cost of one on-time cycle`). The deployed tier limits (4 / 20 / 50 / 100) are
  testnet values and are not used as-is.
- **Collateral reduction, not unsecured loans.** Borrowers still post collateral. A good record lowers how much is required
  (`borrow limit = unsecured part + half of the collateral`), so the worst case on a default is bounded by collateral plus a small
  capped unsecured part.
- **Interest or a fee per cycle** in each pool, so climbing the tiers has a cost.

## Who and what they integrate

- **Pools:** two or three existing or new lending pools on chains Reactive supports.
- **Integration:** inherit `CatenaCredit` (`src/CatenaCredit.sol`), report three events (borrowed, repaid, defaulted), and read
  `unsecuredLimit(borrower)`. [INTEGRATION.md](INTEGRATION.md) lists the safety rules and a worked example (`CreditLinePool`, written
  independently of the first pools).
- **Operator of Catena:** the owner admits pools, can demote a pool's trust, and can remove a pool (which also pauses it).

## What each side pays

- **Reactive transactions:** every pool event triggers one reactive transaction. On the testnet this is about 0.03 lREACT at 100 gwei (rule of
  thumb in `script/check_funds.sh`). A repayment that changes the tier and calls back two pools used 406k gas against a 900k cap, and each extra
  pool adds about 28k gas. **Mainnet price: to measure.**
- **Callbacks:** paid from each pool's own balance at the callback proxy. A pool that runs dry keeps its old limit until funded, then a
  `requestSync` repairs it. **Mainnet cost per callback: to measure.**
- **Who funds what in a pilot:** to agree with the pools. The proposal is that each pool funds its own callbacks and the operator funds the reactive contract.

## What success looks like

Measured on the pilot, not asserted. Targets are for the pilot partners to set; the metrics are:

1. **Latency:** repayment on one chain to new limit on another. Testnet baseline: median 2 s, worst 3 s over 30 rounds ([LATENCY.md](LATENCY.md)).
2. **Reliability:** share of tier changes that reached every pool, and number of `requestSync` repairs needed.
3. **Credit quality:** default rate of borrowers by tier against a collateral-only baseline in the same pools. The hackathon model is
   trained on synthetic data and makes no claim about real default risk; this is the first real test of it.
4. **Collateral saved:** average collateral per unit borrowed, with and without a record.
5. **Losses:** unsecured loss on defaults, against the pool caps.
6. **Gas headroom:** reactive gas per event against the cap, as pools are added.

## What must happen before real funds

- **Independent audit** of `CatenaReactive`, `CatenaCredit`, `CatenaPool` and the pool kit. The project has 55 tests and a 24-mutant
  check, which are not an audit.
- **Re-fit the model on real, consented loan data** from the pilot pools, with the same monotone constraints, and re-run the held-out
  evaluation. Until then the model is a demonstration of deterministic on-chain inference.
- **Resolve the known gaps** listed in the README: permanent defaults (add rehabilitation), identity per address (add the Sybil-resistance
  attestation), graded pool trust, coordinated share rebalancing.
- **Redeploy with pilot parameters:** tier limits, raise period in days, loan and grace periods suited to real loans. These are constructor
  and storage values in the current contracts, so this is a redeploy.
- **Mainnet move:** Reactive Mainnet and the chosen pool chains, with the callback costs measured first.
- **Legal and compliance review** of the lending product is the pool operators' responsibility and outside this repository.
