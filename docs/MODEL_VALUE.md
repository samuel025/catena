# What the tiers buy (synthetic data, illustrative)

**Every figure here is from a formula in the code or a held-out evaluation on synthetic data. Nothing is measured on real
borrowers, and nothing here claims real-world default reduction.**

## Collateral needed to borrow 100 units, by tier

Rule in the deployed pools: borrow limit = unsecured quota from history + half of the posted collateral (`src/CatenaPool.sol`,
`secured = collateral / 2`). Total unsecured limit per tier: 4 / 20 / 50 / 100 (`tierLimit` in `src/CatenaReactive.sol`),
split across pools by share. To borrow 100, the collateral needed is `2 x (100 - tier limit)`, never below 0.

**Assumption: the 100 is drawn across all connected pools combined.** The tier limit is split between pools by share (40 / 40 / 20 on the
current deployment), so one pool alone lends only its share (for example 40 of a tier 3 limit of 100). "0 collateral at tier 3" therefore
means no collateral is needed to draw the full 100 spread over every pool, not from any single pool.

| Tier | Unsecured limit (all pools combined) | Collateral needed for 100 (drawn across all pools) | Versus the collateral-only pool (200) |
|---|---|---|---|
| 0 Starter | 4 | 192 | 4% less |
| 1 Building | 20 | 160 | 20% less |
| 2 Established | 50 | 100 | 50% less |
| 3 Trusted | 100 | 0 | 100% less |
| *Collateral-only pool (the deployed "before" case)* | 0 | 200 | |

Note on the README's "lock up 150 to borrow 100": that is the common DeFi norm used to motivate the problem. The demo pools
count collateral at one half (200% collateralization), so the table compares against the pool that actually exists. Against a
flat 150% rule (illustrative, not deployed) tiers 2 and 3 need 33% and 100% less, and tiers 0 and 1 still need more.

## How often the scorers over-lend (synthetic held-out set, 6,000 borrowers)

Over-lending = predicted tier above the true tier. Severe = two or more tiers above. From `model/model_card.md` and
`model/evaluation.md`.

| Scorer | Over-lending | Severe over-lending |
|---|---|---|
| MLP (integer, on-chain) | 14.3% | 0.4% |
| Fitted linear formula | 15.5% | 0.2% |
| Transparent scorecard | 19.2% | 1.1% |
| Hand-set formula | 42.5% | 5.1% |

The network does not beat a fitted linear formula by much; its value is deterministic, auditable, monotone inference inside the
reactive transaction with a recorded reason for every tier change (see the README section "The AI model, honestly").
