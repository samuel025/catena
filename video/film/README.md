# Demo film (v2, motion graphics, 2:50)

An animated 1080p film in the dashboard's visual language. Every frame is a pure function of time (`seek(t)` in
`film.html`), and every animation is cued on the exact word the narrator says, using word timings from the voice.

1. `voice.py narration.txt audio [voice] [rate]`: one-request narration with Microsoft's Ava neural voice
   (`en-US-AvaMultilingualNeural`, edge-tts, no API key), so the whole script keeps one natural intonation. Writes
   `audio/narration.mp3` and `audio/timings.json`. Then regenerate `data.js`:
   `python3 -c "import json;t=json.load(open('audio/timings.json'));n=' '.join(l.strip() for l in open('narration.txt') if l.strip() and not l.startswith('[['));open('data.js','w').write('window.TM='+json.dumps(t)+';\nwindow.NARR='+json.dumps(n)+';\n')"`
2. `node shoot.mjs shots`: optional, refreshes the real dashboard cards from the live site.
3. `node render.mjs preview prev 12 40 90` renders stills; `node render.mjs full out.mp4 30` renders the film
   (headless Chrome frames piped into ffmpeg, about 10 minutes).

Needs `pip install edge-tts` and `npm i puppeteer-core` (uses the system Chrome), plus ffmpeg.
