# Catena

[![tests](https://github.com/samuel025/catena/actions/workflows/test.yml/badge.svg)](https://github.com/samuel025/catena/actions/workflows/test.yml)

**[Live demo](https://catena-reactive.vercel.app/)** · **[Demo video (2:52)](https://www.youtube.com/watch?v=w2GAdhFsLKw)** · [Judge sheet](docs/JUDGE_SHEET.md) · [Limits](#limits) · Reactive Omni Buildathon, **Reactive Meets AI** track · live on
Reactive Lasna, Base Sepolia and Unichain Sepolia testnets

### Credit that follows a wallet across chains. Scored by an AI model inside a Reactive contract, enforced in every connected lending pool about two seconds later.

- **What it is for:** credit for borrowers across lending pools, so a repayment record earns less collateral everywhere. It is not a risk guard that freezes a vault.
- **Why a network inside `react()`:** no signer, no server, no off-chain scorer to trust. The inference is replayable and monotone, and every tier change records why.
- **How it differs from "small network pauses a vault" entries:** stateful per-wallet history across chains and many pools, an open plug-in kit for lending pools, and explainable tier changes.

![The Catena dashboard](docs/img/dashboard-hero.png)

> **Judge it in 2 minutes** on the [live dashboard](https://catena-reactive.vercel.app/) (or watch the [2:52 demo video](https://www.youtube.com/watch?v=w2GAdhFsLKw), recorded on this deployment):
> 1. **Live proof:** a real repayment on Base, scored on Lasna, new limit on Unichain **2 s** later, replayed from the chains.
> 2. **Connect a wallet** (Base Sepolia gas only): borrow 1, repay within 40 s, and watch your limit change on both chains.
> 3. **Pools in the network:** a lending pool that joined *after* launch received an existing wallet's limit **1 s** after asking.

## The problem
DeFi lending has no memory. To borrow 100 you typically lock up about 150, whether you have repaid a hundred loans or none, because a lender
cannot see who pays back. And the little history that exists is trapped on one chain: repay every loan on Base and a lender
on Unichain still treats you as a stranger. As liquidity spreads across more chains, every borrower starts from zero on each.

## What Catena does
Catena is a **cross-chain credit layer** that lending pools plug into, even after launch:
- **One passport per wallet**, built from loan events in every connected pool, on every connected chain.
- **An AI model scores it inside a Reactive contract.** No oracle, no off-chain server, no model you have to trust blindly.
- **The score becomes a borrowing limit in every pool.** Repay on Base and the new limit reaches Unichain about two seconds
  later. Default anywhere and unsecured credit is cut everywhere within seconds.
- **Any lending pool can join a running network** by inheriting one contract, without ever letting total credit exceed the
  wallet's limit.

**Who it's for.** *Lending protocols* on more than one chain, which can lend with less collateral to borrowers with a proven
record and cut off a defaulter everywhere within seconds. *Borrowers*, whose good history stops being trapped on one chain. *New
pools*, which start with the network's whole repayment history from day one instead of an empty book.

## Realistic first deployment
Who would use this first? A **pilot with 2 to 3 curated lending pools**, **capped unsecured limits**, and **collateral reduction rather than
unsecured loans**: borrowers still post real collateral, and a good cross-chain record lowers how much. The lender's worst case on a default is
the capped unsecured part; collateral covers the rest. Each pool chooses its own cap because the kit leaves lending terms to the pool. The
deployed tier limits (4 / 20 / 50 / 100) are demo values, and the demo pool records collateral without custody (see [Limits](#limits));
[docs/economics.md](docs/economics.md) gives the sizing rule a pilot would use, and the levers that need no contract change. The one-page
plan, metrics and what must happen before real funds (audit, real-data model, real collateral custody, redeploy with pilot parameters) is in
[docs/pilot.md](docs/pilot.md).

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
- **Plug in a pool at any time, safely.** One contract to inherit, three events to report, one limit to read. Each pool
  gets a fixed share of every wallet's limit from a reserve, Catena configures it by callback, and removing it pauses it,
  so **total credit never exceeds the wallet's limit as the network grows** ([how](#plug-in-a-lending-pool)).
- **Tested like an adversary would.** Stateful invariant tests throw random borrows, repayments, defaults, pools joining
  and leaving, and callbacks that arrive late, out of order, twice or never. A mutation check breaks twenty-four safety rules;
  the tests catch all twenty-four, on every push.

## Proof, not promises
| | Measured on testnet |
|---|---|
| Repayment on Base to new limit on Unichain | **median 2 s, worst 3 s over 30 rounds, 30 of 30 arrived on both chains** (to Base: median 1 s, worst 2 s). Block timestamps, 1 s resolution; raw rows in [docs/LATENCY.md](docs/LATENCY.md) |
| One AI inference inside the reactive transaction | **about 37k gas** |
| A repayment that changes the tier, with callbacks to two pools | **406k gas** (cap 900k; about 28k more per extra pool, so admission is capped at 12 pools) |
| A pool admitted after deployment receives an existing wallet's limit | **1 s** after the wallet asks |
| A fresh wallet, two on-time repayments, live | limit **1.6 → 8 → 20** on both chains (tier 0 → 1 → 2), recorded for the demo video |
| Tests | **55**, including stateful invariants, **24 of 24** mutations caught, CI on every push |

The dashboard replays both recorded sequences from the chains (transaction hashes in `web/loop.js`).

**What the tiers buy** (synthetic data, illustrative; method in [docs/MODEL_VALUE.md](docs/MODEL_VALUE.md)): collateral needed to borrow 100 falls from 200 in the demo collateral-only pool to 192 / 160 / 100 / 0 at tiers 0 / 1 / 2 / 3. The demo pool counts collateral at one half (200%), stricter than the roughly 150% typical lenders use, so the baseline is the pool that actually exists, not the 150 above. This assumes the 100 is drawn across all connected pools combined, because the tier limit is split between pools by share (40 / 40 / 20), so no single pool lends the full amount. The network over-lends 14.3% of the time (its predicted tier is above the borrower's true tier in the synthetic data, so the limit would be too high) against 15.5% for a fitted linear formula and 42.5% for a hand-set one.

**Same wallet, with and without Catena** (read from the chains on 2026-12-05; Unichain Sepolia, no collateral posted, so the whole limit is the unsecured part):

| Wallet (same history on both pools) | Borrow limit in the Catena pool | Borrow limit in the collateral-only pool | Collateral needed to borrow the Catena limit in the collateral-only pool |
|---|---|---|---|
| `0x8D35…787E` (tier 1, one on-time repayment) | **8** | 0 | 16 |
| `0xe079…d780` (tier 2, two on-time repayments) | **20** | 0 | 40 |

Collateral-only pool: borrow limit = half of posted collateral, so borrowing 8 needs 16 posted. Catena pool: borrow limit = unsecured quota + half of posted collateral
(`src/CatenaPool.sol`). Both pools are in [Deployed](#deployed-testnets-raise-period-15-s-loan-40-s-grace-15-s).

## Try it
Beyond the 2-minute tour above, the [dashboard](https://catena-reactive.vercel.app/) lets you look up any wallet (its tier,
limit per chain, the six inputs the model saw and every scoring on Lasna), default on your own loan to see the cut on both
chains, and read the integration guide. It never holds a key: every action is signed in your wallet.

**[Demo video (2:52)](https://www.youtube.com/watch?v=w2GAdhFsLKw).** An animated walkthrough narrated end to end, with a real screen recording of this dashboard: a fresh
wallet borrows and repays on time twice on Base Sepolia while its tier, score and limits update on both chains. It is built
from the sources in `video/film-v3/` against the current deployment. (`video/` also holds the earlier cut.)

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
sync and received its share (4) one second later. The dashboard replays the run from the chains.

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
| Credit across all pools stays within the wallet's limit while pools join and leave | Yes, see [Plug in a lending pool](#plug-in-a-lending-pool) |
| A pool that missed a callback can catch up | Yes, `requestSync` |
| A default blocks the *other* chains at once | **No.** It follows in about 1 to 3 s, bounded by the old quota |
| A pool that cannot pay for callbacks still receives a cut | **No.** It keeps the old limit until funded, then a sync repairs it |

Tests: `test/` (unit, registry, Python-vs-Solidity parity over 842-event histories, monotonicity fuzz, funding, stateful
invariants in `Invariant.t.sol`); mutation check: `script/mutation_check.sh`.

## The AI model, honestly
Trained on synthetic data, the network is about as accurate as a fitted linear formula (66.7% against 65.9% tier accuracy),
and we do not claim it is smarter. The point of the network is not accuracy over a linear formula. It is **deterministic,
auditable, monotone inference that runs inside the reactive transaction**, with a recorded reason for every tier change, so no
off-chain scorer has to be trusted. It is reproducible (training and quantization), bit-exact against its Python spec, and
monotone by construction, so an on-time repayment can never lower a score. Harder evaluations (`model/evaluation2.md` to `evaluation7.md`) show where it fails, such as borrowers who are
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

Earlier deployments are archived in `archive/deployments.v*.env`. Latency: `script/latency.sh`, 30 rounds, block timestamps at 1 s
resolution (median 1 s to the same chain, 2 s to the other; [docs/LATENCY.md](docs/LATENCY.md)).

## Repository
| Path | What |
|---|---|
| `src/` | `CatenaReactive.sol` (pool registry, passport, rules, callbacks), `CatenaCredit.sol` (the integration kit), `CatenaPool.sol` (demo pool on the kit), `examples/CreditLinePool.sol` (a second, independent pool), `Mlp.sol` (generated) |
| `model/` | training, quantization, Python spec of the contract, model card and evaluations |
| `test/` | unit, parity, fuzz, funding and invariant tests |
| `script/` | deploy, add a pool, demos, security test, latency, full-loop trace, funds check, mutation check |
| `web/` | the static dashboard (`vercel.json` serves it) |
| `docs/` | integration guide, judge sheet, limit sizing (`economics.md`), pilot proposal (`pilot.md`), latency, model value, demo script, reproducing the deployments |
| `video/` | the demo film: `film-v3/` (current, with a live dashboard recording) and `film/` (earlier cut) |

## Roadmap
Everything here is planned. None of it is implemented in the deployed build, and the contract items need a redeploy.

**Prove the scoring has value**
- **Real loan histories instead of synthetic data**, from a pilot partner's pools first. Public lending data is a poorer fit than it looks: protocols such as
  Aave and Compound record liquidations but have no due dates, so there is no "on-time repayment" to learn from, and the inputs would have to be redefined.
- **Backtest the whole policy**, not just the model: run historical wallets through the tier and limit rules and report default rates and losses per tier,
  because a lender asks for loss rates, not accuracy.
- **Compare against simple baselines on real data** (the synthetic comparison is in the [model card](model/model_card.md)). If a rules-based score matches the
  network, keep the simpler one; auditability is the point.

**Fix the trust and abuse model** (contract work)
- **Sybil resistance with an onchain proof-of-humanity attestation.** The Reactive contract subscribes to attestation
  events (issued or revoked) on the chain that hosts them, and records a `verified` flag in the passport. Only verified
  wallets get the starter quota, so a fresh wallet gets zero unsecured credit instead of a free restart. Keying the passport
  to a unique-human identifier (for example a nullifier) with linked wallets would make a default follow the person across
  wallets. It uses the same event-and-callback pattern as the rest of the system, with no new oracle; detail and trade-offs in
  [docs/INTEGRATION.md](docs/INTEGRATION.md#roadmap). Wallet-age, activity requirements and small stake deposits are alternatives that trade privacy
  against safety differently; the choice should be deliberate.
- **Owner-gated rehabilitation** of a default (for example after N on-time repayments on a clean wallet, on a stricter ramp), so a default is
  permanent only until the owner and the record say otherwise.
- **Graded trust for pools** instead of trusted or not, weighted by track record and stake, with disputes and appeals, so one bad pool cannot
  blacklist wallets freely and admission can open up beyond a curated list.
- **Limits sized by the break-even rule** in [docs/economics.md](docs/economics.md): the unsecured limit below what a borrower loses by defaulting.

**Make it adoptable**
- **Shadow mode:** pools read Catena's suggested limits and log them without enforcing, the safest way to earn trust before a pool lends against them.
- **Lower integration cost:** drop-in modules or adapters for common pool designs and a testing sandbox, on top of the existing
  [`CatenaCredit`](docs/INTEGRATION.md) kit.
- **One real pilot** as described in [docs/pilot.md](docs/pilot.md): 2 to 3 pools, small caps, reduced collateral rather than unsecured loans, results published.
- **Economics settled:** who pays for callbacks, who earns fees (pools, borrowers or a protocol fee), and how an unfunded pool fails safely (today it keeps its
  old limit and `requestSync` repairs it).

**Production readiness**
- **Independent audit, then Reactive mainnet**, with real collateral custody, withdrawal and liquidation replacing the accounting-only demo pool.
- **Scaling beyond 12 pools** with coordinated rebalancing of pool shares and cheaper fan-out (raises sent only to the pools a wallet uses).
- **Privacy and compliance:** wallet-level scoring may attract regulatory attention in some places, so scoring would be opt-in, with explainable score breakdowns
  (the dashboard already shows the reason for each tier change).
- Explorer verification is covered today by `script/verify_build.sh`.

**Features users would notice**
- A borrower view that also says what to do to improve a tier (the passport, tier and reasons are already on the dashboard).
- Portable proofs, so lending front ends and other apps can use a score.
- Alerts when a limit changes.

## Limits
Known gaps, and what keeps each one bounded today. "Bounded" is not "solved": the third column says what is still open.

| Limit | What bounds it today | Still open |
|---|---|---|
| A default is permanent (`defaulted` is never cleared) | It errs toward less credit, never more; collateral is untouched | Owner-gated rehabilitation (roadmap) |
| A trusted pool can flag any wallet | Admission is owner-curated; a pool can be demoted or removed (removal pauses it); a flag removes only the unsecured part | Graded pool trust (roadmap) |
| Identity is per address, so a defaulter can start a new wallet | A fresh wallet gets only the small starter quota (tier 0, shared across pools by Catena so no pool adds a full starter limit); raises climb one tier per raise period | Parallel wallets are not stopped; Sybil resistance (roadmap) |
| Unsecured limits (20 / 50 / 100) are demo values sized for a testnet, not for lending real funds | A wallet's exposure is capped by its limit; a pilot pool can cap draws itself and charge per borrow-and-repay cycle | Pilot-sized limits need a redeploy; the sizing rule is in [economics.md](docs/economics.md) |
| The model is no more accurate than a fitted linear formula, on synthetic data | Hard rules sit outside the model: a default is zero, cuts are immediate, raises are rate-limited; inference is monotone | Re-fit on real data before real funds |
| A default reaches the other chains in about 1 to 3 s | The pool that sees it blocks at once; others are bounded by their old quota | No faster path on current infrastructure |
| Every scoring calls back every pool, and a pool can run out of callback funds | At most 12 pools (406k gas for two pools against a 900k cap, about 28k per extra pool); an unfunded pool keeps its old limit and `requestSync` repairs it | Cheaper fan-out (roadmap) |
| Collateral and loans are accounting in the demo pool: deposits are recorded, a borrow moves no funds, and there is no withdrawal or liquidation | Nothing lends real funds here; the pool is a harness for the credit layer, and limits are computed and enforced, not paid out | Real collateral custody, withdrawal and liquidation before any real funds (pilot pools bring their own) |
| No block-explorer source verification | `script/verify_build.sh` rebuilds from source and matches all five deployed contracts byte for byte | Explorer verification if Sourcify gains solc 0.8.30 |

Explorer verification is blocked because Sourcify's compiler worker fails for solc 0.8.29 and 0.8.30, which the Omni library requires;
`script/verify_build.sh` covers it, and the steps are in `docs/REPRODUCING_DEPLOYMENTS.md`.

Developed with AI assistance (Claude Code). MIT licensed.
