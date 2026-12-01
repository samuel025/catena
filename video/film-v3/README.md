# Demo film v3 (2:52): v2 plus a live dashboard demo

Same engine as `../film/`. The new scene (`S6D`) plays a **real recording** of the live dashboard: a fresh wallet borrows 1 and
repays on time on Base Sepolia twice, tier 0 to 1 to 2, limit 1.6 to 8 to 20, then the page scrolls through the model inputs,
the reason and the scorings. The recording is re-timed to the narration by anchoring spoken words to capture moments
(`ANCH` in `scenes.js`).

1. `capture_demo.mjs <dir>` (env `ACTOR_KEY`, `ADDR`, `POOL_BASE`, `BASE_SEPOLIA_RPC`; fund the wallet with `script/new_actor.sh`)
   screencasts the live site while `cast` sends the transactions. Costs a few lREACT cents. Copy the frames to `demo/f000000.jpg`
   and list their times in `demo_frames.js` (`window.DEMO = [seconds, ...]`). The frames are not committed (about 200 MB).
2. `voice.py narration.txt audio en-US-AvaMultilingualNeural +8%`, then regenerate `data.js` as in `../film/README.md`.
3. `node render.mjs full out.mp4 30`.
