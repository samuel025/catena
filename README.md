# Catena

[![tests](https://github.com/samuel025/catena/actions/workflows/test.yml/badge.svg)](https://github.com/samuel025/catena/actions/workflows/test.yml)

### Your repayment record, on every chain. Scored by AI on-chain, enforced across chains in about two seconds.

**[Live demo](https://catena-reactive.vercel.app/)** · Built for the Reactive Omni Buildathon, **Reactive Meets AI** track ·
running on Reactive Lasna, Base Sepolia and Unichain Sepolia testnets

![The Catena dashboard](docs/img/dashboard-hero.png)

## The problem
DeFi lending has no memory. To borrow 100 you lock up 150, whether you have repaid a hundred loans or none, because a lender
cannot see who pays back. And the little history that exists is trapped on one chain: repay every loan on Base and a lender
on Unichain still treats you as a stranger. As liquidity spreads across more chains, every borrower starts from zero on each.

## What Catena does
Catena is a **cross-chain credit layer** that lending pools plug into:
- **One passport per wallet**, built from loan events on every connected chain.
- **An AI model scores it inside a Reactive contract.** No oracle, no off-chain server, no model you have to trust blindly.
- **The result becomes a borrowing limit on every chain.** Repay on Base and the new limit reaches Unichain about two seconds
  later. Default anywhere and unsecured credit is cut everywhere.

## Why it needs Reactive
Without Reactive, cross-chain credit needs a keeper, an oracle or a bridge: someone off-chain to watch one chain and act on
another, with delay and trust attached. A Reactive contract subscribes to events on several chains and answers with
callbacks, so the whole loop runs on-chain. Speed is what turns this from reporting into **enforcement**: the attack a
shared credit record must stop is *default on one chain, borrow on another before it hears*. On Reactive that window is
about 2 seconds, and anything borrowed inside it is capped by the limit the other chain already had.

```mermaid
flowchart LR
  subgraph base["Base Sepolia"]
    PB["CatenaPool"]
  end
  subgraph lasna["Reactive Lasna"]
    R["CatenaReactive<br/>passport · MLP · hard rules"]
  end
  subgraph uni["Unichain Sepolia"]
    PU["CatenaPool"]
  end
  PB -- "Borrowed · Repaid · Defaulted" --> R
  PU -- "Borrowed · Repaid · Defaulted" --> R
  R -- "setQuota callback" --> PB
  R -- "setQuota callback" --> PU
```

## What makes it different
- **AI you can audit.** A neural network runs inside the reactive transaction in integer math (about 37k gas). It is
  bit-exact against its Python spec, monotone by construction (an on-time repayment can never lower a score), and every tier
  change records which inputs helped and hurt.
- **AI that cannot break the safety rules.** The model only proposes. Hard rules decide: a default forces zero on every
  chain, cuts apply at once, raises climb one tier per period.
- **Credit as a dial, not a switch.** Borrow limit = unsecured quota from history + half of the posted collateral. Good
  history means less collateral, not all-or-nothing.
- **A small integration surface.** A pool emits three events and accepts one callback, and the same pool contract runs on
  every chain. (This prototype registers its pools once, at deployment.)
- **Tested like an adversary would.** Stateful invariant tests throw random borrows, repayments, defaults and callbacks
  that arrive late, out of order, twice or never. A mutation check breaks nine safety rules; the tests catch all nine, on
  every push.

## Proof, not promises
| | Measured on testnet |
|---|---|
| Repayment on Base to new limit on Unichain | **about 2 s** (1 to 3 s over 4 rounds, block timestamps) |
| One AI inference inside the reactive transaction | **about 37k gas** |
| A full repayment with callbacks to two chains | **185k to 202k gas** |
| Tests | **33**, including stateful invariants, **9 of 9** mutations caught, CI on every push |

Every transaction of one full loop is listed in `docs/SUBMISSION.md`, and the dashboard replays it from the chains.

## Try it
On the [live dashboard](https://catena-reactive.vercel.app/):
- **Look up any wallet**: its tier, the limit on each chain, the six inputs the model saw, and every scoring on Lasna, read
  live from the chains.
- **Live proof**: one recorded loop replayed from on-chain block timestamps, with a stopwatch.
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

Tests: `test/` (unit, Python-vs-Solidity parity over 842-event histories, monotonicity fuzz, funding, stateful invariants in
`Invariant.t.sol`); mutation check: `script/mutation_check.sh`.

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
