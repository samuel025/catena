import puppeteer from 'puppeteer-core';
const out = process.argv[2];
const b = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', headless: 'new', args: ['--no-sandbox', '--hide-scrollbars'] });
const p = await b.newPage();
await p.setViewport({ width: 1440, height: 900, deviceScaleFactor: 2 });
await p.goto('https://catena-reactive.vercel.app/', { waitUntil: 'networkidle2', timeout: 90000 });
await new Promise(r => setTimeout(r, 25000));
await p.evaluate(() => document.querySelectorAll('.reveal,.enter .card').forEach(e => { e.style.animation = 'none'; e.style.opacity = 1; e.style.transform = 'none'; }));
await p.screenshot({ path: out + '/full.png', fullPage: true });
const sel = { hero: 'header.hero', passport: '#passport', proof: '#proof', pools: '#pools', how: '#how', integrate: '#integrate' };
for (const [k, s] of Object.entries(sel)) { const e = await p.$(s); if (e) await e.screenshot({ path: out + '/' + k + '.png' }); }
const cards = await p.$$('#out .card');
for (let i = 0; i < cards.length; i++) await cards[i].screenshot({ path: out + '/card' + i + '.png' });
console.log('cards', cards.length);
await b.close();
