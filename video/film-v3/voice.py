"""One-request narration with a Microsoft neural voice (edge-tts). Writes narration.mp3 and timings.json with every
word's time and its scene, so the film can cue animations on exact words.
Usage: voice.py narration.txt out_dir [voice] [rate]"""
import asyncio, json, re, sys, pathlib
import edge_tts

src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
voice = sys.argv[3] if len(sys.argv) > 3 else "en-US-AvaMultilingualNeural"
rate = sys.argv[4] if len(sys.argv) > 4 else "+0%"
scenes, cur = {}, None
for line in src.read_text().splitlines():
    m = re.match(r"\[\[(S\w+)\]\]", line.strip())
    if m: cur = m.group(1); scenes[cur] = []
    elif line.strip() and cur: scenes[cur].append(line.strip())
text = " ".join(" ".join(v) for v in scenes.values())
norm = lambda s: re.sub(r"[^a-z0-9]", "", s.lower())

async def main():
    comm = edge_tts.Communicate(text, voice, rate=rate, boundary="WordBoundary")
    audio, words = bytearray(), []
    async for ch in comm.stream():
        if ch["type"] == "audio": audio += ch["data"]
        elif ch["type"] == "WordBoundary": words.append({"w": norm(ch["text"]), "t": round(ch["offset"] / 1e7, 3), "d": round(ch["duration"] / 1e7, 3)})
    (out / "narration.mp3").write_bytes(bytes(audio))
    toks = [w["w"] for w in words]; pos = 0; starts = {}; order = list(scenes)
    for name in order:
        first = [norm(x) for x in " ".join(scenes[name]).split()][:3]
        for i in range(pos, len(toks) - 2):
            if toks[i:i + 3] == first: starts[name] = (words[i]["t"], i); pos = i + 1; break
        else: raise SystemExit(f"could not locate {name}: {first}")
    for k, name in enumerate(order):
        a = starts[name][1]; b = starts[order[k + 1]][1] if k + 1 < len(order) else len(words)
        for w in words[a:b]: w["s"] = name
    end = words[-1]["t"] + words[-1]["d"]
    json.dump({"starts": {k: v[0] for k, v in starts.items()}, "end": end, "words": words}, open(out / "timings.json", "w"))
    print(json.dumps({k: v[0] for k, v in starts.items()}), "end", round(end, 1))
asyncio.run(main())
