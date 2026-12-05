# Judge sheet (Reactive Meets AI)

One page: the four criteria, and where the evidence for each lives. Everything is on testnets (Reactive Lasna, Base Sepolia,
Unichain Sepolia). Live dashboard: https://catena-reactive.vercel.app/ · Demo video (2:52): https://www.youtube.com/watch?v=w2GAdhFsLKw

| Criterion | What to look at | Evidence |
|---|---|---|
| **Execution** | A real repayment on Base reaches a new limit on Unichain about 2 s later (median of 30 rounds, `docs/LATENCY.md`), through a reactive transaction on Lasna and two callbacks. | Five transaction hashes in `web/loop.js`; the dashboard "Live proof" replays them from the chains; a fresh wallet run (tier 0 to 1 to 2) is in the demo video. |
| **Integration** | The AI model runs *inside* `react()`: a 6-8-1 integer network, about 37k gas, on every repayment, default and sync. Subscriptions, callbacks and a pool registry are all on Lasna. | `CatenaReactive.sol` (`react()`, `_rescore`, `_pushQuotas`), `Mlp.sol` (generated, bit-exact with `model/`), gas figures in the README. |
| **Usefulness** | Credit for borrowers across lending pools: a good record means less collateral on every chain, and any lending pool can plug in after launch. | [INTEGRATION.md](INTEGRATION.md) (inherit one contract, report three events, read one limit); the live run where an independently written pool joined later and caught up in 1 s; [MODEL_VALUE.md](MODEL_VALUE.md) (synthetic). |
| **Craft** | Tests, mutation check, CI, honest limits. | 55 tests including stateful invariants (`test/Invariant.t.sol`); `script/mutation_check.sh` breaks 24 safety rules and the tests catch all 24; CI badge on the README; limits stated in the README. |

Also: limit sizing and the bust-out question in [economics.md](economics.md); who would use it first in [pilot.md](pilot.md); the Limits table in the README.

## Likely questions

**Why Reactive?** The score has to follow a wallet across chains with no keeper, signer or server to trust. A reactive contract subscribes to the pools'
events on every chain, updates one passport, and calls back every pool in the same transaction. Without it, an off-chain relayer would own the score.

**Why an on-chain model, and is it accurate?** So no off-chain scorer has to be trusted: the inference is deterministic, monotone (an on-time repayment can
never lower a score), bit-exact against its Python spec, and every tier change records a reason. It is *not* more accurate than a fitted linear formula
(66.7% against 65.9% tier accuracy on synthetic data), and we say so ([model card](../model/model_card.md)).

**What is the default window?** Each pool sets a loan period and a grace period (40 s and 15 s on the testnet deployment). After due time plus grace, anyone
can call `markDefault` while debt is owed. The pool that sees the default blocks unsecured borrowing at once; the other pools follow in about 1 to 3 s and are
bounded by the quota they already held. A default is permanent in this build, and rehabilitation is on the roadmap.

**What if a trusted pool lies or is hacked?** Pool events are trusted input, which is why admission is owner-curated. A pool can be demoted or removed
(removal pauses it). A false default flag removes only the unsecured part of a wallet's credit, never collateral. Graded trust is on the roadmap.

**Why synthetic data?** There is no real, consented loan data for this project, and inventing real-looking results would be worse. Every figure is labelled
synthetic, the hard rules sit outside the model, and the model must be re-fitted on real data before real funds ([pilot.md](pilot.md)).

**Can someone climb the tiers and then default (bust-out)?** At the demo limits, in principle yes: they are sized for a testnet and the demo pools charge nothing per
cycle. A pilot would size limits by the rule in [economics.md](economics.md), which also gives the numbers derived from the shipped model and the levers that need no contract change.
Identity is per address today, so parallel wallets are a known gap (Sybil resistance is on the roadmap).
