# Catena

[![tests](https://github.com/samuel025/catena/actions/workflows/test.yml/badge.svg)](https://github.com/samuel025/catena/actions/workflows/test.yml)

**A credit history that follows you across blockchains.** Built for the Reactive Omni Buildathon (Reactive Meets AI track).
Test networks and test units only, not production credit scoring.

**Live dashboard: [catena-reactive.vercel.app](https://catena-reactive.vercel.app/)**

![The Catena dashboard](docs/img/dashboard-hero.png)

## The idea
**Problem.** Crypto lending asks you to lock up more than you borrow, and a lender on one chain knows nothing about the loans
you repaid on another.

**Catena** keeps one repayment record per wallet across chains, scores it with a small neural network that runs **inside a
Reactive contract**, and sets how much the wallet may borrow on *each* chain. Repay on time on Base and the updated limit
lands on Base and Unichain about 1 and 2 seconds later. Default and it drops to zero on both. No off-chain server decides anything.

**Why speed matters.** The risk a shared credit record must stop is a race: default on one chain, borrow on another before it
hears. On Reactive that window is about 2 seconds (measured below), and anything borrowed inside it is capped by the limit
the other chain already had.

## Try it
On the [live dashboard](https://catena-reactive.vercel.app/):
- **Look up any wallet**: its tier, the limit on each chain, the six inputs the model saw, and every scoring on Lasna, read
  live from the chains.
- **Live proof**: one recorded loop replayed from on-chain block timestamps (repay on Base, scored on Lasna, new limit on
  Base after 1 s and Unichain after 2 s).
- **Use your own wallet** (Base Sepolia gas only): borrow 1, repay within 40 s, and watch the new limit land on both chains.
  Or leave the loan unpaid and default on it to see the cut. The page never holds a key.

A 2:14 demo video, assembled from a real run, is built with the scripts in `video/`.

## How it works
1. Pools on each chain emit `Borrowed`, `Repaid(late?)` and `Defaulted`.
2. `CatenaReactive` on Lasna keeps one passport per wallet, builds six inputs and runs the MLP (6 → 8 → 1, integer math,
   about 37k gas).
3. The score proposes a tier. **Hard rules outside the model** decide what applies: a default forces zero, cuts apply at
   once, raises climb one tier per period, new wallets get a small starter quota.
4. The tier's total limit (4 / 20 / 50 / 100 units) is split into per-chain quotas and pushed to each pool by callback.
   Pools ignore stale or replayed updates.
5. A pool's borrow limit is **unsecured quota from history + half of the posted collateral**, so good history means less
   collateral. When a tier changes, the contract records which inputs helped and hurt most.

![After a default: unsecured credit removed on both chains](docs/img/dashboard-default.png)

## Safety
| Guarantee | Holds? |
|---|---|
| Concurrent draws on several chains stay within the installed quotas (`script/security_test.sh`) | Yes |
| An older callback cannot overwrite a newer score | Yes, version check in the pool |
| A default blocks borrowing at once on the pool that sees it | Yes, no callback needed |
| A default blocks the *other* chain at once | **No.** It follows in about 1 to 3 s, bounded by the old quota |
| A pool that cannot pay for callbacks still receives a cut | **No.** It keeps the old limit until funded (future work: halt unsecured lending while in callback debt) |

**33 Foundry tests**, including Python-vs-Solidity parity over 842-event histories, a monotonicity fuzz, and **stateful
invariants** (`test/Invariant.t.sol`) that drive three wallets through random borrows, repayments, defaults and callbacks
delivered late, out of order, twice or never. `script/mutation_check.sh` breaks nine safety rules one at a time; the
invariant suite alone catches all nine.

## The AI model, honestly
Trained on synthetic data, the network is about as accurate as a fitted linear formula (66.7% against 65.9% tier accuracy).
We do not claim it is smarter. The point is **deterministic, auditable inference inside a reactive contract**: reproducible
training and quantization, bit-exact against its Python spec, and monotone by construction, so an on-time repayment can never
lower a score. Harder evaluations (`model/evaluation2.md` to `evaluation7.md`) show where it fails, such as borrowers who are
about to deteriorate, which is why the hard rules sit outside the model. An eight-input candidate does better in simulation
but is not deployed. Details in `model/model_card.md`.

## Run
```
git submodule update --init && forge install foundry-rs/forge-std
forge test                        # 33 tests
script/mutation_check.sh          # the tests must catch each of nine broken safety rules
python3 -m venv .venv && .venv/bin/pip install numpy
.venv/bin/python model/train.py && .venv/bin/python model/replay.py   # regenerate model + test vectors
cp .env.example .env              # throwaway testnet key, RPCs
script/deploy.sh && script/check_funds.sh
script/demo.sh && script/security_test.sh && script/trace_loop.sh
```
Each reactive transaction costs about 0.03 lREACT and every pool event triggers one; a contract in debt silently stops
receiving events, so run `script/check_funds.sh` first. Dashboard locally: `cd web && python3 -m http.server`.

## Deployed (testnets; raise period 15 s, loan 40 s, grace 15 s)
| Contract | Chain | Address |
|---|---|---|
| CatenaReactive | Reactive Lasna (5318007) | `0xc79198B4DBaB0d3C1D0454B737719b85cbC12475` |
| CatenaPool | Base Sepolia (84532) | `0x565d1B97E21d6D80bC5D4Eefe292EC199c0Ca469` |
| CatenaPool | Unichain Sepolia (1301) | `0xf715898abABFc48fD4D359cf68F5EBe56AC10D9D` |
| CatenaPool, collateral-only ("before" case) | Unichain Sepolia | `0x088F83Fd4Bc089Cb7D7845c1b32611aeB97eFd25` |

Measured: a repay with two callbacks costs 185k to 202k gas. From the event on Base, the quota update lands on Base in 0 to 2 s
(mean 1.0 s) and on Unichain in 1 to 3 s (mean 2.0 s), by block timestamps (`script/latency.sh`). Every transaction of one
full loop is listed in `docs/SUBMISSION.md`.

## Repository
| Path | What |
|---|---|
| `src/` | `CatenaReactive.sol` (passport, rules, callbacks), `CatenaPool.sol` (pool, same code on every chain), `Mlp.sol` (generated) |
| `model/` | training, quantization, Python spec of the contract, model card and evaluations |
| `test/` | unit, parity, fuzz, funding and invariant tests |
| `script/` | deploy, demos, security test, latency, full-loop trace, funds check, mutation check |
| `web/` | the static dashboard (`vercel.json` serves it) |
| `docs/` | submission notes, demo script, reproducing the deployments (code hashes, constructor arguments) |
| `video/` | builds the demo video from a real run |

## Limits
Synthetic training data. Identity is per address, so a defaulter can open a new wallet (which starts at the starter
quota). Collateral is accounting only. Source verification on Lasna is not done: Sourcify's compiler worker fails for
solc 0.8.29 and 0.8.30, which the Omni library requires (`docs/REPRODUCING_DEPLOYMENTS.md`).

Developed with AI assistance (Claude Code). MIT licensed.
