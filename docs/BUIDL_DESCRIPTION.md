# Paste into the DoraHacks BUIDL description

Everything below is generated from `docs/SUBMISSION.md`; every address and hash is copied from it. Tags to add on the BUIDL page:
**AI, Crypto-AI, DeFi, Reactive Network, Cross-Chain**.

---

## Catena: credit that follows a wallet across chains

An AI model inside a Reactive contract scores each wallet's loan history across chains and sets its borrow limit in every connected
lending pool about two seconds later. Good borrowers need less collateral, a default cuts unsecured credit everywhere, and any lending
pool can plug into a running network.

**Live dashboard:** https://catena-reactive.vercel.app/ · **Code (MIT):** https://github.com/samuel025/catena · **Demo video (2:52):** https://www.youtube.com/watch?v=w2GAdhFsLKw

All contracts are on testnets: **Reactive Lasna** (not Reactive mainnet), Base Sepolia and Unichain Sepolia.

### Deployed contracts

| Contract | Chain | Address | Registry share |
|---|---|---|---|
| CatenaReactive (pool registry, scores borrowers, runs the MLP) | Lasna | `0x65328e63489EDF4172489e64D602640B9ECdF8EE` | |
| CatenaPool | Base Sepolia | `0x562A4d5D592F036A0B987c918fAD3Dcc83dA1225` | 40%, credit source |
| CatenaPool | Unichain Sepolia | `0x387ac471f24b94910b64F21F5bB248ACA8174c14` | 40%, credit source |
| CreditLinePool (independent pool on the integration kit, admitted after deployment) | Base Sepolia | `0x32c6bdf196CA4c3FAa944b26dD7ffA26aD9F5462` | 20%, credit source |
| CatenaPool, collateral-only ("before" case, not registered) | Unichain Sepolia | `0xB7D8F263e2976B0B8e3d557d9067883E6fDad2A1` | |

### One full loop, origin event to callbacks

Wallet `0x8D3538E6eEc726391808BdADD03fb6a26730787E` borrowed 1 unit on Base Sepolia, then repaid it on time. It reached tier 1
(total limit 20), and each pool received its 40% share: 8. Repayment on Base to new limit on Unichain: median 2 s (block timestamps, see the 30-round measurement below).

| Step | Chain | Transaction |
|---|---|---|
| 1. Borrowed event (origin) | Base Sepolia | [0xd66ddfdbc31a47f2ed32ab361ed1eb3cbab12fbb50835a872c5382931ebd203a](https://sepolia.basescan.org/tx/0xd66ddfdbc31a47f2ed32ab361ed1eb3cbab12fbb50835a872c5382931ebd203a) |
| 2. Repaid event (origin) | Base Sepolia | [0x2c39953d74908fbe958a352de9d5d223adcf195bc7ff4f6ad41ab0e478268775](https://sepolia.basescan.org/tx/0x2c39953d74908fbe958a352de9d5d223adcf195bc7ff4f6ad41ab0e478268775) |
| 3. Reactive transaction: update passport, run MLP, request callbacks | Lasna | [0x022268643eca95dc992d4cd7b7aaab08617a7671d3b803ab765ac0f9ce5cd212](https://lasna.reactscan.net/tx/0x022268643eca95dc992d4cd7b7aaab08617a7671d3b803ab765ac0f9ce5cd212) |
| 4. Callback: quota set (+1 s) | Base Sepolia | [0xc8c95b97edc8612c56a95fd30183b52242752220ee2d83f894f03c09e56a0025](https://sepolia.basescan.org/tx/0xc8c95b97edc8612c56a95fd30183b52242752220ee2d83f894f03c09e56a0025) |
| 5. Callback: quota set (+2 s) | Unichain Sepolia | [0xe88bddf01136faaf92ea1596c0bf24711d5e91098a5e348f2e18e8e5ca72a748](https://sepolia.uniscan.xyz/tx/0xe88bddf01136faaf92ea1596c0bf24711d5e91098a5e348f2e18e8e5ca72a748) |

### A pool that joins later catches up

`CreditLinePool`, written independently on the integration kit, was admitted after deployment with 20% from the reserve. A wallet it
had never seen asked for a sync and received its share of the existing limit (4) one second later.

| Step | Chain | Transaction |
|---|---|---|
| 1. `addPool(84532, CreditLinePool, 2000, true)` | Lasna | [0x712f836f017dd444b620eb5ea5ed391bc2f57e00a796afb02d7a235ef2c4b360](https://lasna.reactscan.net/tx/0x712f836f017dd444b620eb5ea5ed391bc2f57e00a796afb02d7a235ef2c4b360) |
| 1b. Configuration callback: starter quota 0.8 set by Catena | Base Sepolia | [0x664a47f166f37dba9aa3b5b19fee76df4c6feb34e10dfaa6ce3a76dd2cb8e318](https://sepolia.basescan.org/tx/0x664a47f166f37dba9aa3b5b19fee76df4c6feb34e10dfaa6ce3a76dd2cb8e318) |
| 2. `requestSync()` by the wallet (origin) | Base Sepolia | [0x98245c65696093d94405861a2fe152b8229b04f0a70d2d081becb53b77e427f9](https://sepolia.basescan.org/tx/0x98245c65696093d94405861a2fe152b8229b04f0a70d2d081becb53b77e427f9) |
| 3. Reactive transaction: current quota to the new pool only | Lasna | [0x7ffa673b1ab7b466df05c12b59790f78481496a9d085f18b0138758907e498aa](https://lasna.reactscan.net/tx/0x7ffa673b1ab7b466df05c12b59790f78481496a9d085f18b0138758907e498aa) |
| 4. Callback: quota 4 set on CreditLinePool (+1 s) | Base Sepolia | [0x49d1531fb2e4018b3f9f01007ff23d003c2e8a4d7d207139de5ae137a5b63b5b](https://sepolia.basescan.org/tx/0x49d1531fb2e4018b3f9f01007ff23d003c2e8a4d7d207139de5ae137a5b63b5b) |

### A fresh wallet, recorded live for the demo video

Wallet `0xe079ee5B955Ba83D005A503D7c224C8bB0A8d780` (new, no history) borrowed 1 and repaid it on time twice on Base Sepolia. Its
limit on both chains went from the starter 1.6 to 8 (tier 1, score 557) to 20 (tier 2, score 600).

| Step | Chain | Transaction |
|---|---|---|
| Borrow 1 (round 1) | Base Sepolia | [0xab59e9ebff040df25351176f06ab4310912e6ae03f5967c54749d61694afaec4](https://sepolia.basescan.org/tx/0xab59e9ebff040df25351176f06ab4310912e6ae03f5967c54749d61694afaec4) |
| Repay on time (round 1) | Base Sepolia | [0xb31be9fce5d97c27bf55839936e52298e74096b5894e417526647773fb684810](https://sepolia.basescan.org/tx/0xb31be9fce5d97c27bf55839936e52298e74096b5894e417526647773fb684810) |
| Borrow 1 (round 2) | Base Sepolia | [0x0ace56ee456e587c8705d1387f8fac391cc2b0d5bd96f59b91a45a0e388d38bd](https://sepolia.basescan.org/tx/0x0ace56ee456e587c8705d1387f8fac391cc2b0d5bd96f59b91a45a0e388d38bd) |
| Repay on time (round 2) | Base Sepolia | [0x00f9522eeca8a701a3eb2ef6fab4c4fe72d4594bc48a39cceda148e746eabade](https://sepolia.basescan.org/tx/0x00f9522eeca8a701a3eb2ef6fab4c4fe72d4594bc48a39cceda148e746eabade) |

### Measured and verified
- Latency: median 1 s to Base and 2 s to Unichain over 30 rounds, 30 of 30 arrived on both chains (block timestamps, 1 s resolution): https://github.com/samuel025/catena/blob/main/docs/LATENCY.md
- Source check: all five deployed contracts verified byte for byte against source (immutables masked) via `script/verify_build.sh`: https://github.com/samuel025/catena/blob/main/docs/REPRODUCING_DEPLOYMENTS.md

### More
- Full details, honest limits and the integration guide: https://github.com/samuel025/catena/blob/main/docs/SUBMISSION.md
- Tests: 55, including stateful invariants; a mutation check breaks 24 safety rules and the tests catch all 24 (CI on every push).
- Parts of this project were written with an AI coding assistant (Claude Code); the README discloses this.
