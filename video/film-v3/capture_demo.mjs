// Records the REAL dashboard (live site) while a fresh wallet borrows and repays on the live testnets.
// Env: ACTOR_KEY, ADDR, POOL_BASE, BASE_SEPOLIA_RPC. Output: dir/frames/*.jpg and dir/events.json (wall-clock seconds).
import puppeteer from 'puppeteer-core';
import { execFile } from 'child_process';
import fs from 'fs';
const out = process.argv[2]; fs.mkdirSync(out + '/frames', { recursive: true });
const { ACTOR_KEY, ADDR, POOL_BASE, BASE_SEPOLIA_RPC } = process.env;
const now = () => Date.now() / 1000, sleep = ms => new Promise(r => setTimeout(r, ms));
const events = [];
const log = (k, extra = {}) => { events.push({ k, t: now(), ...extra }); console.log(k, extra.tx || ''); };
const cast = (fn) => new Promise((res, rej) => execFile('cast', ['send', POOL_BASE, fn, '1000000000000000000', '--rpc-url', BASE_SEPOLIA_RPC, '--private-key', ACTOR_KEY],
  { timeout: 120000 }, (e, so) => e ? rej(e) : res((so.match(/transactionHash\s+(0x[0-9a-f]{64})/) || [])[1])));

const b = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', headless: 'new', args: ['--no-sandbox', '--hide-scrollbars'] });
const p = await b.newPage();
await p.setViewport({ width: 1440, height: 810, deviceScaleFactor: 1.3 });
await p.goto('https://catena-reactive.vercel.app/?w=' + ADDR, { waitUntil: 'networkidle2', timeout: 90000 });
await sleep(7000);
const scrollTo = y => p.evaluate(y => window.scrollTo(0, y), y);
const outTop = await p.evaluate(() => document.querySelector('#out').getBoundingClientRect().top + window.scrollY - 92);
await scrollTo(outTop); await sleep(600);
const txt = () => p.evaluate(() => document.querySelector('#out')?.innerText || '');

const cdp = await p.createCDPSession(); let n = 0;
cdp.on('Page.screencastFrame', async f => {
  fs.writeFileSync(`${out}/frames/${String(n++).padStart(6, '0')}_${f.metadata.timestamp.toFixed(3)}.jpg`, Buffer.from(f.data, 'base64'));
  cdp.send('Page.screencastFrameAck', { sessionId: f.sessionId }).catch(() => {});
});
await cdp.send('Page.startScreencast', { format: 'jpeg', quality: 82, maxWidth: 1872, maxHeight: 1053, everyNthFrame: 1 });
log('start', { text: (await txt()).slice(0, 200) }); await sleep(4500);

async function round(i, want) {
  log(`borrow${i}_sent`); const tb = await cast('borrow(uint256)'); log(`borrow${i}_done`, { tx: tb });
  await sleep(5500);
  log(`repay${i}_sent`); const tr = await cast('repay(uint256)'); log(`repay${i}_done`, { tx: tr });
  for (let k = 0; k < 60; k++) { if ((await txt()).includes(want)) { log(`tier${i}_seen`); break; } await sleep(500); }
  await sleep(4500);
}
await round(1, 'Building');
await sleep(9000);               // let the raise period (15 s) pass
await round(2, 'Established');
// scroll down to the model inputs, the reason and the scorings
const h = await p.evaluate(() => document.querySelector('#out').scrollHeight);
log('scroll_start');
for (let s = 0; s <= 60; s++) { await scrollTo(outTop + (h - 520) * (s / 60)); await sleep(100); }
log('scroll_end'); await sleep(3500);
await cdp.send('Page.stopScreencast');
fs.writeFileSync(out + '/events.json', JSON.stringify(events, null, 1));
await b.close();
console.log('frames', n);
