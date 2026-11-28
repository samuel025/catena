# Catena

[![tests](https://github.com/samuel025/catena/actions/workflows/test.yml/badge.svg)](https://github.com/samuel025/catena/actions/workflows/test.yml)

### Your repayment record, on every chain. Scored by AI on-chain, enforced across chains in about two seconds, in any lending pool that plugs in.

**[Live demo](https://catena-reactive.vercel.app/)** · Built for the Reactive Omni Buildathon, **Reactive Meets AI** track ·
running on Reactive Lasna, Base Sepolia and Unichain Sepolia testnets

![The Catena dashboard](docs/img/dashboard-hero.png)

## The problem
DeFi lending has no memory. To borrow 100 you lock up 150, whether you have repaid a hundred loans or none, because a lender
cannot see who pays back. And the little history that exists is trapped on one chain: repay every loan on Base and a lender
on Unichain still treats you as a stranger. As liquidity spreads across more chains, every borrower starts from zero on each.

## What Catena does
Catena is a **cross-chain credit layer** that lending pools plug into, even after launch:
- **Any lending pool can join a running network** by inheriting one contract. Each gets a fixed share of every wallet's
  limit from a reserve, so total credit stays within the wallet's limit as pools join.
- **One passport per wallet**, built from loan events in every connected pool.
- **An AI model scores it inside a Reactive contract.** No oracle, no off-chain server, no model you have to trust blindly.
- **The result becomes a borrowing limit in every pool.** Repay on Base and the new limit reaches Unichain about two seconds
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
    PB["CatenaPool · 40%"]
    PL["CreditLinePool · 20%<br/>joined later"]
  end
  subgraph lasna["Reactive Lasna"]
    R["CatenaReactive<br/>pool registry · passport · MLP · hard rules"]
  end
  subgraph uni["Unichain Sepolia"]
    PU["CatenaPool · 40%"]
  end
  PB -- "loan events" --> R
  PU -- "loan events" --> R
  PL -. "loan events · sync request" .-> R
  R -- "setQuota callback" --> PB
  R -- "setQuota callback" --> PU
  R -. "setQuota callback" .-> PL
```

## What makes it different
- **AI you can audit.** A neural network runs inside the reactive transaction in integer math (about 37k gas). It is
  bit-exact against its Python spec, monotone by construction (an on-time repayment can never lower a score), and every tier
  change records which inputs helped and hurt.
- **AI that cannot break the safety rules.** The model only proposes. Hard rules decide: a default forces zero on every
  chain, cuts apply at once, raises climb one tier per period.
- **Credit as a dial, not a switch.** Borrow limit = unsecured quota from history + half of the posted collateral. Good
  history means less collateral, not all-or-nothing.
- **Plug in a pool at any time.** A lending pool inherits one contract (`CatenaCredit`), reports three kinds of loan event
  and reads one limit; its own lending rules stay its own. Pools join a running deployment, each with a fixed share of
  every wallet's limit taken from a reserve, so **total credit never exceeds the wallet's limit as the network grows**. A
  late joiner catches up on existing wallets with one sync. Live: an independently written pool joined after deployment
  and received an existing wallet's limit 1 second after asking ([integration guide](docs/INTEGRATION.md)).
- **Tested like an adversary would.** Stateful invariant tests throw random borrows, repayments, defaults, pools joining
  and leaving, and callbacks that arrive late, out of order, twice or never. A mutation check breaks twenty-four safety rules;
  the tests catch all twenty-four, on every push.

## Proof, not promises
| | Measured on testnet |
|---|---|
| Repayment on Base to new limit on Unichain | **about 2 s** (1 to 3 s over 4 rounds, block timestamps) |
| One AI inference inside the reactive transaction | **about 37k gas** |
| A repayment that changes the tier, with callbacks to two pools | **406k gas** (cap 900k; about 28k more per extra pool, so admission is capped at 12 pools) |
| A pool admitted after deployment receives an existing wallet's limit | **1 s** after the wallet asks |
| Tests | **55**, including stateful invariants, **24 of 24** mutations caught, CI on every push |

Every transaction of both sequences is listed in `docs/SUBMISSION.md`, and the dashboard replays them from the chains.

## Try it
On the [live dashboard](https://catena-reactive.vercel.app/):
- **Look up any wallet**: its tier, the limit on each chain, the six inputs the model saw, and every scoring on Lasna, read
  live from the chains.
- **Live proof**: one recorded loop replayed from on-chain block timestamps, with a stopwatch, and the live pool registry
  with the late-joining pool's sync.
- **Use your own wallet** (Base Sepolia gas only): borrow 1, repay within 40 s, and watch the new limit land on both chains.
  Or leave the loan unpaid and default on it to see the cut. The page never holds a key.

A 2:14 demo video, assembled from a real run, is built with the scripts in `video/`. It was recorded on the previous
deployment, before pools could join later; the flow it shows is unchanged.

## How it works
1. Registered pools emit `Borrowed`, `Repaid(late?)` and `Defaulted` (and `SyncRequested` when a borrower asks for their
   current quota).
2. `CatenaReactive` on Lasna keeps one passport per wallet, builds six inputs and runs the MLP (6 → 8 → 1, integer math,
   about 37k gas).
3. The score proposes a tier. **Hard rules outside the model** decide what applies: a default forces zero, cuts apply at
   once, raises climb one tier per period, new wallets get a small starter quota.
4. The tier's total limit (4 / 20 / 50 / 100 units) is split by each pool's fixed share and pushed to every pool by
   callback. Pools ignore stale or replayed updates.
5. A pool's borrow limit is **unsecured quota from history + half of the posted collateral**, so good history means less
   collateral. When a tier changes, the contract records which inputs helped and hurt most.

![After a default: unsecured credit removed on both chains](docs/img/dashboard-default.png)

## Plug in a lending pool
A pool keeps its own lending rules (collateral, terms, interest). To use Catena it inherits one contract, reports three
kinds of loan event and reads one limit. It can join a network that is already running.

**1. Inherit the kit.** There is nothing to configure: Catena sends the pool its settings when it is admitted.
```solidity
contract MyPool is CatenaCredit {
    constructor(IPayable proxy, address catena) CatenaCredit(proxy, catena) {}
    // your own lending rules
}
```
**2. Report loan events and read the limit.**
```solidity
_reportBorrowed(borrower, amount, dueAt);
_reportRepaid(borrower, amount, late);
_reportDefault(borrower);                 // also blocks unsecured credit here at once
uint256 limit = unsecuredLimit(borrower); // what this pool may lend without collateral
```
**3. Get admitted.** The operator calls `addPool(chainId, pool, shareBps, trusted)` on Lasna (`script/add_pool.sh`); the
share comes out of the unallocated reserve, existing pools are untouched, and Catena configures the new pool by callback
within seconds (its starter limit is its share of the tier-0 limit). Borrowers the new pool has not seen call
`requestSync()` to receive their current limit.

**Live example.** `CreditLinePool` (`src/examples/`), written independently of `CatenaPool` (no collateral, one draw repaid
in full, lender-only defaults), joined the running deployment with 20% of the limit. A wallet it had never seen asked for a
sync and received its share (4) one second later. Every transaction is in `docs/SUBMISSION.md`.

**Why it stays safe as pools join**
| Rule | Why |
|---|---|
| Admission is curated | Pool events are trusted input: a pool reporting false repayments could raise credit everywhere |
| Credit source or consumer only | A new integration can lend against Catena limits without being able to change anyone's record |
| Shares come only from the reserve, and are never reissued | Installed limits never have to shrink when a pool joins, so total credit stays within the wallet's limit at every moment |
| Catena sets each pool's starter limit (share × tier-0 limit) | No pool can add a full starter limit for wallets with no history, and no operator can misconfigure it |
| Removal pauses the pool | A removed pool stops all unsecured lending at once, whatever quotas it was sent; an older configuration can never un-pause it |
| At most 12 pools | Every scoring calls back every pool; the cap keeps that inside the reactive gas limit with margin |
| Syncs rate-limited in the pool and on Lasna | Every event costs the reactive contract gas |
| A sync never changes a record | It only resends the current limit, so it repairs a missed callback but never rolls anything back |

Full guide and roadmap (coordinated rebalancing of shares, cheaper fan-out, graded trust): [docs/INTEGRATION.md](docs/INTEGRATION.md).

## Safety
| Guarantee | Holds? |
|---|---|
| Concurrent draws on several chains stay within the installed quotas (`script/security_test.sh`) | Yes |
| An older callback cannot overwrite a newer score | Yes, version check in the pool |
| A default blocks borrowing at once on the pool that sees it | Yes, no callback needed |
| Credit installed across all pools stays within the wallet's tier limit, including while pools join | Yes (shares only from the reserve; starter quota set by Catena from the share) |
| A removed pool stops lending unsecured at once | Yes, Catena pauses it by callback |
| A pool that is not a trusted credit source cannot change anyone's record | Yes (consumer-only pools) |
| A pool that missed a callback can catch up | Yes, `requestSync`, rate-limited on the pool and on Lasna |
| A default blocks the *other* chains at once | **No.** It follows in about 1 to 3 s, bounded by the old quota |
| A pool that cannot pay for callbacks still receives a cut | **No.** It keeps the old limit until funded, then a sync repairs it |

Tests: `test/` (unit, registry, Python-vs-Solidity parity over 842-event histories, monotonicity fuzz, funding, stateful
invariants in `Invariant.t.sol`); mutation check: `script/mutation_check.sh`. Admission is curated and shares are fixed
once given; the reasons and the roadmap are in [docs/INTEGRATION.md](docs/INTEGRATION.md).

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
forge test                        # 55 tests
script/mutation_check.sh          # the tests must catch each of twenty-four broken safety rules
python3 -m venv .venv && .venv/bin/pip install numpy
.venv/bin/python model/train.py && .venv/bin/python model/replay.py   # regenerate model + test vectors
cp .env.example .env              # throwaway testnet key, RPCs
script/deploy.sh && script/check_funds.sh
script/demo.sh && script/security_test.sh && script/trace_loop.sh
script/add_pool.sh                # admit another pool (CreditLinePool) from the reserve
```
Each reactive transaction costs about 0.03 lREACT and every pool event triggers one; a contract in debt silently stops
receiving events, so run `script/check_funds.sh` first. Dashboard locally: `cd web && python3 -m http.server`.

## Deployed (testnets; raise period 15 s, loan 40 s, grace 15 s)
| Contract | Chain | Address |
|---|---|---|
| CatenaReactive (registry, passport, MLP) | Reactive Lasna (5318007) | `0x65328e63489EDF4172489e64D602640B9ECdF8EE` |
| CatenaPool, 40% | Base Sepolia (84532) | `0x562A4d5D592F036A0B987c918fAD3Dcc83dA1225` |
| CatenaPool, 40% | Unichain Sepolia (1301) | `0x387ac471f24b94910b64F21F5bB248ACA8174c14` |
| CreditLinePool, 20%, joined after deployment | Base Sepolia | `0x32c6bdf196CA4c3FAa944b26dD7ffA26aD9F5462` |
| CatenaPool, collateral-only ("before" case, not registered) | Unichain Sepolia | `0xB7D8F263e2976B0B8e3d557d9067883E6fDad2A1` |

Measured: from the event on Base, the quota update lands on Base in 0 to 2 s (mean 1.0 s) and on Unichain in 1 to 3 s
(mean 2.0 s), by block timestamps (`script/latency.sh`; the recorded loop on this deployment: +1 s and +2 s). The previous
deployments are archived in `deployments.v*.env`.

## Repository
| Path | What |
|---|---|
| `src/` | `CatenaReactive.sol` (pool registry, passport, rules, callbacks), `CatenaCredit.sol` (the integration kit), `CatenaPool.sol` (demo pool on the kit), `examples/CreditLinePool.sol` (a second, independent pool), `Mlp.sol` (generated) |
| `model/` | training, quantization, Python spec of the contract, model card and evaluations |
| `test/` | unit, parity, fuzz, funding and invariant tests |
| `script/` | deploy, add a pool, demos, security test, latency, full-loop trace, funds check, mutation check |
| `web/` | the static dashboard (`vercel.json` serves it) |
| `docs/` | submission notes, integration guide, demo script, reproducing the deployments (code hashes, constructor arguments) |
| `video/` | builds the demo video from a real run |

## Limits
Synthetic training data. Identity is per address, so a defaulter can open a new wallet (which starts at the starter
quota). Collateral is accounting only. Source verification on Lasna is not done: Sourcify's compiler worker fails for
solc 0.8.29 and 0.8.30, which the Omni library requires (`docs/REPRODUCING_DEPLOYMENTS.md`).

Developed with AI assistance (Claude Code). MIT licensed.
