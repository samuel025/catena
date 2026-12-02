# Latency: repayment on Base to a new limit on both chains

Measured with `script/latency.sh 30`: each round, one wallet borrows 1 and repays 1 on the Base Sepolia pool, and the script reads
block timestamps of the repay (Base), the callback request (Lasna), and the `QuotaSet` events it causes on Base and on Unichain
Sepolia. Test wallet: `0x7F98cAF42DE0bF6928C1AEb58809B7480a0950F9`. Raw per-round data: [`latency_rounds.csv`](latency_rounds.csv).

**Results: 30 of 30 rounds completed, 0 failed. In 30 of 30 the new quota arrived on both chains.**
A failed round would be listed as FAILED and counted here, never dropped; there were none.

| Interval | Median (s) | Mean (s) | p90 (s) | Min (s) | Max (s) |
|---|---|---|---|---|---|
| Base repay to quota set on **Base** (same chain) | 1 | 1.20 | 2 | 0 | 2 |
| Base repay to quota set on **Unichain** (cross-chain) | 2 | 2.40 | 3 | 2 | 3 |
| Base repay to reactive transaction on Lasna | -1 | -0.63 | 0 | -1 | 0 |
| Lasna callback request to Base callback | 2 | 1.83 | 2 | 1 | 2 |
| Lasna callback request to Unichain callback | 3 | 3.03 | 3 | 3 | 4 |

## Read this before quoting the numbers
- **Timestamps have 1 second resolution**, and the three chains' clocks are not synchronised, so any single interval can read about
  1 s off. A value of -1 for "Base repay to Lasna" means the reactive transaction was in a block stamped up to 1 s *before* the
  repay's block, which only happens when the real gap is under a second. Totals are the most trustworthy columns because they use one
  origin timestamp and one destination timestamp.
- Totals are the headline: **median 1 s to Base and 2 s to Unichain**, worst case 2 s and 3 s.
- One wallet, one network state, public RPCs, test networks, on one day. Other conditions can be slower. No claim is made beyond this run.
- Each round also sleeps 6 s between the borrow and the repay so the two reactive events cannot be confused; that wait is not
  included in any interval.
- Reproduce: `script/latency.sh 30 out.csv` (an estimate of about 0.06 lREACT per round, not a measured cost, because the borrow and the repay each trigger one reactive
  transaction).

## Raw rows (seconds)

| Round | Repay transaction (Base Sepolia) | Base to Lasna | Lasna to Base cb | Lasna to Unichain cb | Total to Base | Total to Unichain | Status |
|---|---|---|---|---|---|---|---|
| 1 | [`0xcca5de91...`](https://sepolia.basescan.org/tx/0xcca5de914a74b47e97bccaf1fd32ce6a64cef31c500c147943c1af7a22e251f8) | -1 | 2 | 3 | 1 | 2 | ok |
| 2 | [`0x97548db1...`](https://sepolia.basescan.org/tx/0x97548db11fc8c5ef0bbf387caa642d4c050023fa162a0011fb5a52f6bacd58ac) | 0 | 2 | 3 | 2 | 3 | ok |
| 3 | [`0x971c64e7...`](https://sepolia.basescan.org/tx/0x971c64e7d1d5a5333abfc08af7b41e04397c39f5a5bc4e61fd6348958adc4fb2) | -1 | 2 | 3 | 1 | 2 | ok |
| 4 | [`0xef826b32...`](https://sepolia.basescan.org/tx/0xef826b329afffad232616fa2486cfeb81c2f2209e852149554c58a7d2ac2a78d) | 0 | 1 | 3 | 1 | 3 | ok |
| 5 | [`0x6872ace5...`](https://sepolia.basescan.org/tx/0x6872ace5286d73ce705b0397ed6cad575bd91255779f6812ccc99ccb15fcbbdc) | -1 | 2 | 3 | 1 | 2 | ok |
| 6 | [`0xbe3cc6cc...`](https://sepolia.basescan.org/tx/0xbe3cc6ccf71994d373f621b2f871689668ea56f9d30d6ca96497ca981581fdbd) | -1 | 2 | 3 | 1 | 2 | ok |
| 7 | [`0xbbcca906...`](https://sepolia.basescan.org/tx/0xbbcca906f8bd65bdca0badc55fef1b5babafe200b5cd9ceedf03f9ced1e30fce) | -1 | 2 | 3 | 1 | 2 | ok |
| 8 | [`0x5df93a5c...`](https://sepolia.basescan.org/tx/0x5df93a5caa6a4ba9d5e885c78947bdcda98257b998a95f1528901d85ae8b35ed) | 0 | 2 | 3 | 2 | 3 | ok |
| 9 | [`0xf381dc8f...`](https://sepolia.basescan.org/tx/0xf381dc8f2e0e199cd6259ebbfe9968b1bd6dd5fecc5d50baf579b13fa2d8ad42) | -1 | 2 | 4 | 1 | 3 | ok |
| 10 | [`0xfbd29490...`](https://sepolia.basescan.org/tx/0xfbd29490c5b517f7dda9fd5ef1460e853b64a2399bd43f822e6b4509e46ea392) | -1 | 2 | 3 | 1 | 2 | ok |
| 11 | [`0x57446011...`](https://sepolia.basescan.org/tx/0x574460116039027b97275b69d88ed46443fca447466d826be56b3e81fec3c04f) | -1 | 1 | 3 | 0 | 2 | ok |
| 12 | [`0x7b9670f7...`](https://sepolia.basescan.org/tx/0x7b9670f7e7660554f407ae8f1bf98a6dd263d6754072850368f3b267e996eeb1) | 0 | 2 | 3 | 2 | 3 | ok |
| 13 | [`0xd91c687b...`](https://sepolia.basescan.org/tx/0xd91c687b3b06a17d76fbd28d5d67cac1bdde6d515800745583f09fc4ae761d1e) | -1 | 2 | 3 | 1 | 2 | ok |
| 14 | [`0xf5b34ddf...`](https://sepolia.basescan.org/tx/0xf5b34ddf68a08f15c8531e6a333bd6cfd22ca0a6a7475f048d3d0e2df3b04cb7) | 0 | 2 | 3 | 2 | 3 | ok |
| 15 | [`0xbbbfae07...`](https://sepolia.basescan.org/tx/0xbbbfae07abda6e7d19801d529ed116868841576931dbcdadf94f0f143a6301ed) | 0 | 2 | 3 | 2 | 3 | ok |
| 16 | [`0x1bdd2e12...`](https://sepolia.basescan.org/tx/0x1bdd2e128c2cb49336422606128719199e7aff30f48615adfdd1ccb589c29370) | -1 | 2 | 3 | 1 | 2 | ok |
| 17 | [`0xd70b38fa...`](https://sepolia.basescan.org/tx/0xd70b38fa04b57f2eab3df8ff62470e97315133ddceaf2936ae1552e48965cff3) | -1 | 2 | 3 | 1 | 2 | ok |
| 18 | [`0xd4c1ee98...`](https://sepolia.basescan.org/tx/0xd4c1ee986a76d8904e3c3dc85aa2c66fcc12c4286c52d4f0ca9aead94ffcd6e1) | 0 | 1 | 3 | 1 | 3 | ok |
| 19 | [`0x9ef2a264...`](https://sepolia.basescan.org/tx/0x9ef2a2643481538b5cc50def5d8216f249897f97785efecefb28586a10dddc56) | 0 | 1 | 3 | 1 | 3 | ok |
| 20 | [`0x09fd679f...`](https://sepolia.basescan.org/tx/0x09fd679f21e8314071adc7e3dce4cbcff002e4766b49b7274ede064c72997893) | -1 | 2 | 3 | 1 | 2 | ok |
| 21 | [`0x0806bfba...`](https://sepolia.basescan.org/tx/0x0806bfbac565098f1ba2f8a2bb7ed80ee2dbe6cb8f647e4075a437a177bb7d95) | -1 | 2 | 3 | 1 | 2 | ok |
| 22 | [`0xead8962b...`](https://sepolia.basescan.org/tx/0xead8962bde4003a38fff024f6b2b4460d960aa126876823dbd5aeef108702d06) | 0 | 2 | 3 | 2 | 3 | ok |
| 23 | [`0x26de5af6...`](https://sepolia.basescan.org/tx/0x26de5af697123da8b7b227771570c2e71c901977a052bf1208aece6e265da97f) | -1 | 2 | 3 | 1 | 2 | ok |
| 24 | [`0x1875da40...`](https://sepolia.basescan.org/tx/0x1875da40b21a056a7aed85661a856ad6950787f851e00cdfb56b182bf62c5637) | -1 | 2 | 3 | 1 | 2 | ok |
| 25 | [`0x2f5070c8...`](https://sepolia.basescan.org/tx/0x2f5070c8525a76140002432ba7ea7848392eca3638b302bb3a118e35c76697fb) | 0 | 2 | 3 | 2 | 3 | ok |
| 26 | [`0x3b6efea2...`](https://sepolia.basescan.org/tx/0x3b6efea20a3c39c1a5fb144bde3090b8173a3cd1cc3f3482a1882d5c261ed8cd) | -1 | 2 | 3 | 1 | 2 | ok |
| 27 | [`0xc881f619...`](https://sepolia.basescan.org/tx/0xc881f6191ae63f2ca42a036193bc791d297f4780e0a62a2b99101dcde1d131a7) | 0 | 1 | 3 | 1 | 3 | ok |
| 28 | [`0x302e4d10...`](https://sepolia.basescan.org/tx/0x302e4d1081e2acb8fe5ee95b35bd1edfa2def0c9a91fceaa6d247cf96100b25a) | -1 | 2 | 3 | 1 | 2 | ok |
| 29 | [`0x5a0b7cb2...`](https://sepolia.basescan.org/tx/0x5a0b7cb22b2804beb2bc85d4dd8abeeeadb225b3ebadb9cf1c324cc994baee1c) | -1 | 2 | 3 | 1 | 2 | ok |
| 30 | [`0xaf84fc45...`](https://sepolia.basescan.org/tx/0xaf84fc45eadfc7fc6fc10c7a44e5ea5213b5c83ba81a6330ab5ab17a9548f54c) | -1 | 2 | 3 | 1 | 2 | ok |
