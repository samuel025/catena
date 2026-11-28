# Catena: submission details (Reactive Meets AI)

Repository: https://github.com/samuel025/catena (MIT licensed). Live dashboard: https://catena-reactive.vercel.app/.
Everything here is on test networks with test units.

## Deployed contracts

| Contract | Chain | Address | Registry share |
|---|---|---|---|
| CatenaReactive (pool registry, scores borrowers, runs the MLP) | Lasna | `0xd5CbF44a663D8aa2fD787bf9996119E66C2F6114` | |
| CatenaPool | Base Sepolia | `0x97D9fF6fdC9446A4eE582F7bFce45847990ab8D5` | 40%, credit source |
| CatenaPool | Unichain Sepolia | `0x94B90b811A67d8DB931c97581164CDbE9763c707` | 40%, credit source |
| CreditLinePool (independent pool on the integration kit, admitted after deployment) | Base Sepolia | `0x9E17A290bCFbd1Aedd0AfAF096d085745d160E27` | 20%, credit source |
| CatenaPool, collateral-only ("before" case, not registered) | Unichain Sepolia | `0x623646b15a4f5220D50c97B20EAD88e32c43Bb44` | |

The previous deployment (two pools fixed at deployment) is archived in `deployments.v7-before-registry.env`; the demo
video was recorded on it.

## One full loop, origin event to callbacks

Wallet `0xcA3696b220344cFb9c7A46d445349028d22a5E53` borrowed 1 unit on Base Sepolia, then repaid it on time. It reached
tier 1 (total limit 20), and each pool received its 40% share: 8.

| Step | Chain | Transaction |
|---|---|---|
| 1. Borrowed event (origin) | Base Sepolia | [0x2b8673d4877242548576d2fb04107b06d62be7d334d6371b39e3dd4cc288948a](https://sepolia.basescan.org/tx/0x2b8673d4877242548576d2fb04107b06d62be7d334d6371b39e3dd4cc288948a) |
| 2. Repaid event (origin) | Base Sepolia | [0x937bc5f02ec430c7c532dfe9104678f699947ad90fd73e402f3bbc0256fe970a](https://sepolia.basescan.org/tx/0x937bc5f02ec430c7c532dfe9104678f699947ad90fd73e402f3bbc0256fe970a) |
| 3. Reactive transaction: update passport, run MLP, request callbacks | Lasna | [0x7289ac6120751a7cb7c708ba2678e71fbf95865c8432a4e478ab8de3064e5d89](https://lasna.reactscan.net/tx/0x7289ac6120751a7cb7c708ba2678e71fbf95865c8432a4e478ab8de3064e5d89) |
| 4. Callback: quota set (+1 s) | Base Sepolia | [0xf10bf4a0f77a6b54234b73745b92a681d3e8aa2370d2f1db0169c02ffce1c59d](https://sepolia.basescan.org/tx/0xf10bf4a0f77a6b54234b73745b92a681d3e8aa2370d2f1db0169c02ffce1c59d) |
| 5. Callback: quota set (+2 s) | Unichain Sepolia | [0x14969dd1775bd880902d43b746161654a190ced71a2f119cb782f4e5092cc50c](https://sepolia.uniscan.xyz/tx/0x14969dd1775bd880902d43b746161654a190ced71a2f119cb782f4e5092cc50c) |

Regenerate with `script/trace_loop.sh` (about 0.06 lREACT).

## A pool joins later and catches up

`script/add_pool.sh` deployed `CreditLinePool` (written independently on the `CatenaCredit` kit: no collateral, one
draw repaid in full, lender-only defaults) and admitted it with 20% taken from the reserve. It did not know the wallet
above, so it offered only its starter quota (0.8). The wallet asked for a sync, and the pool received its share of the
existing limit (4) one second later. The wallet's record did not change.

| Step | Chain | Transaction |
|---|---|---|
| 1. `addPool(84532, CreditLinePool, 2000, true)` | Lasna | [0xc4c367fd6f6c022a1ed7e445fc79284a2ad09ca63f9be28ae9394a398e44073f](https://lasna.reactscan.net/tx/0xc4c367fd6f6c022a1ed7e445fc79284a2ad09ca63f9be28ae9394a398e44073f) |
| 2. `requestSync()` by the wallet (origin) | Base Sepolia | [0x071a2958d9ff5a1341b5c5a65a116f0f05494ec2c4f8189f7148260f3fa7ab13](https://sepolia.basescan.org/tx/0x071a2958d9ff5a1341b5c5a65a116f0f05494ec2c4f8189f7148260f3fa7ab13) |
| 3. Reactive transaction: current quota to the new pool only | Lasna | [0xa23ff8b50fe9d93849eac9811f69194164326e9aca5484fbcc4dd9509ecd84be](https://lasna.reactscan.net/tx/0xa23ff8b50fe9d93849eac9811f69194164326e9aca5484fbcc4dd9509ecd84be) |
| 4. Callback: quota 4 set on CreditLinePool (+1 s) | Base Sepolia | [0x477a80d5cb0ce8e3b08c4315721ff5fc2c6a3ea34fe7eb6615da54fd03a3d7bb](https://sepolia.basescan.org/tx/0x477a80d5cb0ce8e3b08c4315721ff5fc2c6a3ea34fe7eb6615da54fd03a3d7bb) |

## What to look at
- The model runs inside the reactive transaction: one MLP forward pass is about 37k gas, and the recorded repay with a
  tier change and two callbacks used 406k gas against a 900k cap. Each extra pool adds about 25k.
- Latency from the Base repay to the quota update: same chain 0 to 2 s, Base to Unichain 1 to 3 s (block timestamps,
  1 s resolution).
- `docs/INTEGRATION.md`: how a lending pool joins, and the safety rules the kit and the registry enforce.

## Honest limits
- Training data is synthetic. On it the MLP scores 66.7% tier accuracy against 65.9% for a fitted linear formula; a
  transparent scorecard approves fewer risky borrowers (see `model/evaluation.md`). We claim a working, monotone on-chain
  model, not a large accuracy win.
- A default on one chain reaches the other pools in about 1 to 3 s. The pool that sees it blocks unsecured borrowing at
  once; the others keep their old quota until the callback lands.
- Admission is curated by the owner, because pool events are trusted input. Shares are fixed once given, so rebalancing
  between pools needs a coordinated, versioned update that is future work.
- Contract source verification on Reactscan was attempted and is blocked (Sourcify cannot fetch solc 0.8.30, Reactscan
  has no verification API). `docs/REPRODUCING_DEPLOYMENTS.md` explains how to reproduce the build.
- Addresses are the identity. A defaulter can open a new wallet, which starts with the small starter quota.
- Parts of this project were written with an AI coding assistant; the README discloses this.
