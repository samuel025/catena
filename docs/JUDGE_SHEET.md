# Judge sheet (Reactive Meets AI)

One page: the four criteria, and where the evidence for each lives. Everything is on testnets (Reactive Lasna, Base Sepolia,
Unichain Sepolia). Live dashboard: https://catena-reactive.vercel.app/ · Demo video (2:52): https://www.youtube.com/watch?v=w2GAdhFsLKw

| Criterion | What to look at | Evidence |
|---|---|---|
| **Execution** | A real repayment on Base reaches a new limit on Unichain about 2 s later (median of 30 rounds, `docs/LATENCY.md`), through a reactive transaction on Lasna and two callbacks. | Five transaction hashes with explorer links in [SUBMISSION.md](SUBMISSION.md#one-full-loop-origin-event-to-callbacks); the dashboard "Live proof" replays them from the chains; a fresh wallet run (tier 0 to 1 to 2) is in the demo video and in SUBMISSION.md. |
| **Integration** | The AI model runs *inside* `react()`: a 6-8-1 integer network, about 37k gas, on every repayment, default and sync. Subscriptions, callbacks and a pool registry are all on Lasna. | `CatenaReactive.sol` (`react()`, `_rescore`, `_pushQuotas`), `Mlp.sol` (generated, bit-exact with `model/`), gas figures in SUBMISSION.md. |
| **Usefulness** | Credit for borrowers across lending pools: a good record means less collateral on every chain, and any lending pool can plug in after launch. | [INTEGRATION.md](INTEGRATION.md) (inherit one contract, report three events, read one limit); the live run where an independently written pool joined later and caught up in 1 s; [MODEL_VALUE.md](MODEL_VALUE.md) (synthetic). |
| **Craft** | Tests, mutation check, CI, honest limits. | 55 tests including stateful invariants (`test/Invariant.t.sol`); `script/mutation_check.sh` breaks 24 safety rules and the tests catch all 24; CI badge on the README; limits stated in the README and SUBMISSION.md. |
