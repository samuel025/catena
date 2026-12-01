// Renders film.html frame by frame (deterministic seek(t)) and pipes JPEG frames into ffmpeg, then muxes the voice.
// Preview:  node render.mjs preview out_dir t1 t2 ...      Full: node render.mjs full out.mp4 [fps]
import puppeteer from 'puppeteer-core';
import { spawn } from 'child_process';
import path from 'path';
import { fileURLToPath } from 'url';
const dir = path.dirname(fileURLToPath(import.meta.url));
const [mode, out, ...rest] = process.argv.slice(2);
const b = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', headless: 'new', args: ['--no-sandbox', '--hide-scrollbars', '--allow-file-access-from-files', '--font-render-hinting=none'] });
const p = await b.newPage();
p.on('console', m => { if (m.type() === 'warning' || m.type() === 'error') console.log('page:', m.text()); });
p.on('pageerror', e => console.log('pageerror:', e.message));
await p.setViewport({ width: 1920, height: 1080, deviceScaleFactor: 1 });
await p.goto('file://' + dir + '/film.html', { waitUntil: 'networkidle0', timeout: 90000 });
const info = await p.evaluate(() => window.READY);
console.log('end', info.end.toFixed(2), 'missing cues:', JSON.stringify(info.missing));
if (mode === 'preview') {
  for (const t of rest) { await p.evaluate(async t => { seek(t); await window.PENDING; }, +t); await p.screenshot({ path: `${out}/t${(+t).toFixed(1).padStart(6, '0')}.png` }); }
} else {
  const fps = +(rest[0] || 30), n = Math.ceil((info.end + 0.4) * fps);
  const ff = spawn('nice', ['-n', '10', 'ffmpeg', '-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', String(fps), '-c:v', 'mjpeg', '-i', '-',
    '-i', dir + '/audio/narration.mp3', '-af', 'adelay=400|400,loudnorm=I=-16:TP=-1.5:LRA=11,apad', '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-tune', 'animation',
    '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '192k', '-t', (n / fps).toFixed(2), '-movflags', '+faststart', out], { stdio: ['pipe', 'inherit', 'inherit'] });
  const t0 = Date.now();
  for (let i = 0; i < n; i++) {
    await p.evaluate(async t => { seek(t); await window.PENDING; }, i / fps - 0.4 < 0 ? 0 : i / fps - 0.4);
    const buf = await p.screenshot({ type: 'jpeg', quality: 94, optimizeForSpeed: true });
    if (!ff.stdin.write(buf)) await new Promise(r => ff.stdin.once('drain', r));
    if (i % 300 === 0) console.log(`frame ${i}/${n}  ${((Date.now() - t0) / 1000).toFixed(0)}s`);
  }
  ff.stdin.end(); await new Promise(r => ff.on('close', r));
  console.log('wrote', out);
}
await b.close();
