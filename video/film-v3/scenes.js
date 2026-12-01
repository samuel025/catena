// Nine scenes. Every animation is cued on the exact word the narrator says (cue(scene, word)).

const svgNS = (w, h, inner, style = "") => `<svg class="a" style="left:0;top:0;${style}" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${inner}</svg>`;
const CHECK = (c = "#fff") => `<svg width="22" height="22" viewBox="0 0 22 22"><path d="M5 11.5l4 4 8-9" fill="none" stroke="${c}" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
const LOGO = s => `<svg width="${s}" height="${s}" viewBox="0 0 32 32"><rect width="32" height="32" rx="9" fill="#000"/><path d="M12 12.5a4.5 4.5 0 0 1 4.5-4.5H18v3h-1.5a1.5 1.5 0 0 0 0 3h3a1.5 1.5 0 0 1 0 3H18v3h1.5a4.5 4.5 0 0 0 0-9" fill="none" stroke="#ff5900" stroke-width="2.4" stroke-linecap="round"/></svg>`;
const pop = (sel, at, opt = {}) => T(sel, at, opt.dur || .6, { o: [0, 1], y: [opt.dy ?? 26, 0], ...(opt.s ? { s: [opt.s, 1] } : {}) }, { ease: opt.ease || "out", st: opt.st || 0 });
const hide = (sel, at, dur = .45) => T(sel, at, dur, { o: [1, 0], y: [0, -24] }, { ease: "in" });

// =============================================================== S1 · the problem
{
  const C = (w, ...a) => cue("S1", w, ...a), t0 = SC.S1[0];
  scene("S1", "#ffffff", `
  <div class="a h1" id="s1h1" style="left:150px;top:150px">${words("DeFi lending has no memory.")}</div>
  <div class="a h1" id="s1h2" style="left:150px;top:150px">${words("Your history is stuck on one chain.")}</div>
  <div class="a" id="s1beat1" style="left:150px;top:340px;width:1620px">
    <div class="a s1row" style="top:30px;left:0">
      <div class="h3 muted" style="width:300px;position:absolute;top:22px">You borrow</div>
      <div style="position:absolute;left:300px;top:14px;width:1050px;height:64px;border-radius:16px;background:var(--fog)"><div class="s1bar" style="height:100%;border-radius:16px;background:var(--ink);width:66.6%"></div></div>
      <div class="h2" style="position:absolute;left:1390px;top:6px"><span id="s1n1">$0</span></div>
    </div>
    <div class="a s1row" style="top:150px;left:0">
      <div class="h3 muted" style="width:300px;position:absolute;top:22px">You lock up</div>
      <div style="position:absolute;left:300px;top:14px;width:1050px;height:64px;border-radius:16px;background:var(--fog)"><div class="s1bar" style="height:100%;border-radius:16px;background:var(--ember);width:100%"></div></div>
      <div class="h2 ember" style="position:absolute;left:1390px;top:6px"><span id="s1n2">$0</span></div>
    </div>
    <div class="a" id="s1same" style="top:320px;left:300px;display:flex;gap:22px;align-items:center;font-size:30px;font-weight:500">
      <span class="chip" style="font-size:28px">${CHECK("#0a0b0d")} 100 loans repaid</span><span class="muted">or</span>
      <span class="chip" style="font-size:28px">0 loans repaid</span><span class="muted" style="margin-left:8px">→ the same terms.</span>
    </div>
  </div>
  <div class="a" id="s1beat2" style="left:150px;top:340px;width:1620px;height:470px">
    <div class="a card s1c" style="left:0;top:0;width:700px;height:440px;padding:44px">
      <div class="eyebrow">Base Sepolia</div>
      <div class="h2" style="margin:14px 0 28px">Repays every loan</div>
      ${["Loan 1 · repaid on time", "Loan 2 · repaid on time", "Loan 3 · repaid on time"].map(x => `<div class="s1ok" style="display:flex;align-items:center;gap:16px;font-size:28px;margin:14px 0"><span style="width:38px;height:38px;border-radius:50%;background:var(--ink);display:grid;place-items:center">${CHECK()}</span>${x}</div>`).join("")}
    </div>
    <div class="a" id="s1gap" style="left:735px;top:190px;width:150px;height:60px">
      <svg width="150" height="60"><line x1="0" y1="30" x2="150" y2="30" stroke="#b9bbc6" stroke-width="3" stroke-dasharray="6 9"/><circle cx="75" cy="30" r="26" fill="#ff5900"/><path d="M66 21l18 18M84 21l-18 18" stroke="#fff" stroke-width="4" stroke-linecap="round"/></svg>
    </div>
    <div class="a card s1c" style="left:920px;top:0;width:700px;height:440px;padding:44px">
      <div class="eyebrow">Unichain Sepolia</div>
      <div class="h2" style="margin:14px 0 28px">Has never heard of you</div>
      <div style="font-size:28px;color:var(--steel);margin:14px 0">No history. No trust.</div>
      <div class="a" id="s1str" style="left:44px;bottom:44px;background:var(--ember);color:#fff;font-size:34px;font-weight:600;padding:14px 26px;border-radius:14px">Stranger again</div>
    </div>
  </div>`);
  T("#s1h1 .word", t0 + .15, .7, { o: [0, 1], y: [40, 0] }, { st: .07 });
  pop("#s1beat1 .s1row", C("borrow") - .2, { st: .25 });
  document.querySelectorAll(".s1bar").forEach(b => b.style.transformOrigin = "left");
  T(document.querySelectorAll(".s1bar")[0], C("borrow"), 1.2, { sx: [0, 1] }, { ease: "io" });
  T(document.querySelectorAll(".s1bar")[1], C("lock"), 1.4, { sx: [0, 1] }, { ease: "io" });
  numEl("#s1n1", 0, "$"); numEl("#s1n2", 0, "$");
  T("#s1n1", C("hundred"), 1, { num: [0, 100] }); T("#s1n2", C("fifty", 1, -.5), 1.2, { num: [0, 150] });
  pop("#s1same", C("whether"));
  const b2 = C("trapped") - .4;
  T("#s1h1 .word", b2 - .2, .4, { o: [1, 0], y: [0, -30] }, { ease: "in", st: .03 });
  hide("#s1beat1", b2 - .2);
  T("#s1h2 .word", b2 + .25, .7, { o: [0, 1], y: [40, 0] }, { st: .06 });
  pop("#s1beat2 .s1c", b2 + .5, { st: .35, dy: 40 });
  T(".s1ok", b2 + .9, .5, { o: [0, 1], x: [-20, 0] }, { st: .2 });
  T("#s1gap", C("move") - .2, .6, { o: [0, 1], s: [.6, 1] }, { ease: "back" });
  T("#s1str", C("stranger"), .6, { o: [0, 1], s: [.7, 1] }, { ease: "back" });
}

// =============================================================== S2 · Catena
{
  const C = (w, ...a) => cue("S2", w, ...a), t0 = SC.S2[0];
  scene("S2", "#ffffff", `
  <div class="a" id="s2a" style="left:0;top:0;width:1920px;height:1080px">
    <div class="a" id="s2logo" style="left:0;width:1920px;top:210px;display:flex;justify-content:center;align-items:center;gap:30px">${LOGO(120)}<span style="font-size:110px;font-weight:600;letter-spacing:-.04em">Catena</span></div>
    <div class="a h1" id="s2head" style="left:0;width:1920px;top:420px;text-align:center;font-size:92px">One repayment record.<br>Credit on <span class="u">every chain.<i id="s2u"></i></span></div>
    <div class="a" id="s2chips" style="left:0;width:1920px;top:700px;display:flex;justify-content:center;gap:18px">
      <span class="chip"><span class="dot"></span>A cross-chain credit layer</span><span class="chip"><span class="dot" style="background:var(--ink)"></span>Built on Reactive Network</span>
    </div>
  </div>
  <div class="a" id="s2b" style="left:0;top:0;width:1920px;height:1080px">
    ${svgNS(1920, 1080, `
      ${[400, 545, 690].map((y, i) => `<path id="s2in${i}" d="M560 ${y} C 660 ${y}, 660 545, 770 545" fill="none" stroke="#b9bbc6" stroke-width="2.5"/>`).join("")}
      ${[400, 545, 690].map((y, i) => `<path id="s2out${i}" d="M1150 545 C 1260 545, 1260 ${y}, 1360 ${y}" fill="none" stroke="#ff5900" stroke-width="2.5"/>`).join("")}
      ${[0, 1, 2].map(i => `<circle id="s2d${i}" r="9" fill="#ff5900"/><circle id="s2e${i}" r="9" fill="#ff5900"/>`).join("")}
    `)}
    <div class="a eyebrow" id="s2lbl1" style="left:140px;top:290px">Loan events · every chain</div>
    <div class="a eyebrow" id="s2lbl2" style="left:1360px;top:290px">Borrowing limit · every pool</div>
    ${[["Borrowed", "Base Sepolia · CatenaPool"], ["Repaid on time", "Base Sepolia · CatenaPool"], ["Repaid on time", "Unichain Sepolia · CatenaPool"]].map(([a, b], i) =>
      `<div class="a card s2ev" style="left:140px;top:${345 + i * 145}px;width:420px;height:110px;padding:22px 28px"><div style="font-size:28px;font-weight:600">${a}</div><div style="font-size:20px;color:var(--pewter);margin-top:4px">${b}</div></div>`).join("")}
    <div class="a" id="s2pass" style="left:770px;top:300px;width:380px;height:490px;background:#0a0b0d;border-radius:28px;padding:38px;color:#fff;box-shadow:0 40px 80px -30px rgba(0,0,0,.45)">
      <div class="eyebrow" style="color:var(--ember)">Credit passport</div>
      <div class="mono" style="font-size:20px;color:#8b8d98;margin-top:10px">0x8D35…787E</div>
      <div style="display:flex;align-items:flex-end;gap:16px;margin-top:34px"><span style="font-size:120px;font-weight:600;line-height:.8;letter-spacing:-.05em">1</span><span style="font-size:28px;font-weight:600">Building<br><span style="font-size:20px;color:#8b8d98;font-weight:500">tier 1 of 3</span></span></div>
      <div style="display:flex;gap:10px;margin-top:36px;font-size:18px;color:#b9bbc6">${["1 on time", "0 late", "1 streak"].map(x => `<span style="background:#1c222c;padding:8px 12px;border-radius:10px">${x}</span>`).join("")}</div>
      <div id="s2ai" style="margin-top:34px;padding:14px 16px;border-radius:14px;border:1.5px solid #2a313d;font-size:19px;font-weight:600;display:flex;align-items:center;gap:10px"><span class="dot"></span>AI model inside a Reactive contract</div>
    </div>
    ${[["Base · CatenaPool", "8"], ["Unichain · CatenaPool", "8"], ["Base · CreditLinePool", "4"]].map(([a, b], i) =>
      `<div class="a card s2lim" style="left:1360px;top:${345 + i * 145}px;width:420px;height:110px;padding:22px 28px;display:flex;justify-content:space-between;align-items:center"><div><div style="font-size:20px;color:var(--pewter)">${a}</div><div style="font-size:28px;font-weight:600;margin-top:4px">Borrow limit</div></div><div style="font-size:64px;font-weight:600;letter-spacing:-.04em">${b}</div></div>`).join("")}
  </div>`);
  pop("#s2logo", t0 + .1, { s: .85, ease: "back", dur: .8 });
  pop("#s2head", t0 + .55, { dur: .8 });
  T("#s2u", t0 + 1.2, 1, { sx: [0, 1] }, { ease: "io" });
  pop("#s2chips .chip", C("cross") - .2, { st: .9 });
  const b = C("every wallet") - .35;
  hide("#s2a", b - .1);
  pop("#s2pass", b + .2, { s: .92, dur: .8 });
  pop("#s2lbl1", C("loan events") - .3); pop(".s2ev", C("loan events") - .2, { st: .18 });
  [0, 1, 2].forEach(i => { T(`#s2in${i}`, C("loan events") + .2 + i * .18, .8, { draw: [0, 1] }, { ease: "io" }); along(`#s2in${i}`, `#s2d${i}`, C("every connected") + i * .35, 1.1); });
  T("#s2ai", C("ai model") - .1, .5, { s: [1, 1.05] }, { ease: "back" });
  LOOPS.push(t => { const a = C("ai model") - .1, el = document.getElementById("s2ai"); el.style.borderColor = t > a ? "#ff5900" : "#2a313d"; el.style.background = t > a ? "rgba(255,89,0,.12)" : "transparent"; });
  pop("#s2lbl2", C("borrowing limit") - .3);
  [0, 1, 2].forEach(i => { T(`#s2out${i}`, C("borrowing limit") - .2 + i * .15, .8, { draw: [0, 1] }, { ease: "io" }); along(`#s2out${i}`, `#s2e${i}`, C("borrowing limit") + i * .2, 1.0); });
  pop(".s2lim", C("borrowing limit") + .5, { st: .2 });
}

// =============================================================== S3 · the live loop (dark)
{
  const C = (w, ...a) => cue("S3", w, ...a), t0 = SC.S3[0];
  const dcard = (id, x, chain, pool, note) => `<div class="a dcard" id="${id}" style="left:${x}px;top:360px;width:440px;height:330px;padding:34px;color:#fff">
      <div class="eyebrow" style="color:#8b8d98">${chain}</div><div style="font-size:30px;font-weight:600;margin-top:6px">${pool}</div>
      <div class="s3note" style="font-size:21px;color:#8b8d98;margin-top:12px;height:30px">${note}</div>
      <div style="font-size:20px;color:#8b8d98;margin-top:30px">Borrow limit</div>
      <div style="position:relative;height:96px"><span class="s3old" style="position:absolute;font-size:92px;font-weight:600;letter-spacing:-.04em">1.6</span><span class="s3new" style="position:absolute;font-size:92px;font-weight:600;letter-spacing:-.04em;color:#ff5900">8.0</span></div>
    </div>`;
  scene("S3", "#0a0d12", `
    <div class="a eyebrow" style="left:140px;top:150px;color:#8b8d98">One recorded loop · wallet 0x8D35…787E</div>
    <div class="a h2" id="s3h" style="left:140px;top:192px;color:#fff;font-size:56px">Repay on Base. New limit on Unichain.</div>
    <div class="a" style="right:140px;top:132px;text-align:right;color:#fff"><div style="font-size:120px;font-weight:600;letter-spacing:-.05em;line-height:1;font-variant-numeric:tabular-nums"><span id="s3w">0.0</span><span style="font-size:64px"> s</span></div><div style="font-size:20px;color:#8b8d98">from the repayment, block timestamps</div></div>
    ${svgNS(1920, 1080, `
      <path id="s3p1" d="M580 470 C 700 470, 720 500, 845 515" fill="none" stroke="#2a313d" stroke-width="3" stroke-dasharray="4 8"/>
      <path id="s3p2" d="M845 580 C 720 600, 700 640, 580 640" fill="none" stroke="#2a313d" stroke-width="3" stroke-dasharray="4 8"/>
      <path id="s3p3" d="M1075 545 C 1180 545, 1240 545, 1340 545" fill="none" stroke="#2a313d" stroke-width="3" stroke-dasharray="4 8"/>
      <circle id="s3ring" cx="960" cy="545" r="132" fill="none" stroke="#ff5900" stroke-width="3"/>
      <circle cx="960" cy="545" r="118" fill="#000" stroke="#2a313d" stroke-width="2"/>
      <text x="960" y="530" text-anchor="middle" fill="#fff" font-size="28" font-weight="600">Reactive Lasna</text>
      <text x="960" y="570" text-anchor="middle" fill="#ff5900" font-size="24" font-weight="600">passport · MLP · rules</text>
      <circle id="s3d1" r="11" fill="#ff5900"/><circle id="s3d2" r="11" fill="#ff5900"/><circle id="s3d3" r="11" fill="#ff5900"/>
    `)}
    ${dcard("s3base", 140, "Base Sepolia", "CatenaPool", "")}
    ${dcard("s3uni", 1340, "Unichain Sepolia", "CatenaPool", "Never saw this wallet")}
    <div class="a" id="s3ev" style="left:174px;top:466px;background:#ff5900;color:#fff;font-size:20px;font-weight:600;padding:6px 14px;border-radius:10px">Repaid on time</div>
    ${["Event received", "Passport updated", "Neural net · score 557 → tier 1", "Callbacks → every pool"].map(x => `<div class="a s3step" style="left:660px;width:600px;top:700px;text-align:center;color:#fff;font-size:24px;font-weight:600">${x}</div>`).join("")}
    <div class="a" id="s3rows" style="left:140px;top:790px;width:1640px;display:grid;grid-template-columns:repeat(4,1fr);gap:16px">
      ${[["Repaid", "Base Sepolia", "0x2c3995…8775", "0 s"], ["Scored", "Reactive Lasna", "0x022268…d212", "≈ 0 s"], ["Quota set", "Base Sepolia", "0xc8c95b…0025", "+1 s"], ["Quota set", "Unichain Sepolia", "0xe88bdd…a748", "+2 s"]].map(([a, b, h, s]) =>
        `<div class="s3row" style="background:#141922;border:1px solid #232a36;border-radius:16px;padding:18px 22px;color:#fff"><div style="display:flex;justify-content:space-between;font-size:22px;font-weight:600"><span>${a}</span><span style="color:#ff5900">${s}</span></div><div style="font-size:17px;color:#8b8d98;margin-top:4px">${b} · <span class="mono">${h}</span></div></div>`).join("")}
    </div>
    <div class="a" id="s3no" style="left:0;width:1920px;top:800px;display:flex;justify-content:center;gap:22px">
      ${["oracle", "keeper", "bridge"].map(x => `<div class="s3x" style="position:relative;font-size:36px;font-weight:600;color:#fff;background:#141922;border:1px solid #232a36;padding:18px 34px;border-radius:16px">No ${x}<i style="position:absolute;left:24px;right:24px;top:50%;height:3px;background:#ff5900;transform-origin:left"></i></div>`).join("")}
    </div>`);
  pop("#s3h", t0 + .1);
  pop("#s3base", t0 + .3); pop("#s3uni", t0 + .5);
  numEl("#s3w", 1);
  const rep = C("repayment"), pick = C("picks"), upd = C("updates"), run = C("runs"), fire = C("fires"), one = C("one second"), two = C("two"), no = C("no oracle");
  T("#s3ev", rep - .1, .5, { o: [0, 1], s: [.7, 1] }, { ease: "back" });
  ["#s3p1", "#s3p2", "#s3p3"].forEach(p => { const el = document.querySelector(p); LOOPS.push(t => el.style.strokeDashoffset = -t * 30); });
  along("#s3p1", "#s3d1", pick - .5, .9);
  const steps = [...document.querySelectorAll(".s3step")], at = [pick, upd, run, fire, no - .4];
  steps.forEach((s, i) => { T(s, at[i], .35, { o: [0, 1], y: [14, 0] }); T(s, at[i + 1] - .3, .3, { o: [1, 0], y: [0, -14] }, { ease: "in" }); });
  T("#s3ring", 0, 0, { o: [0, 0] });
  LOOPS.push(t => { const r = document.getElementById("s3ring"); const k = t - run; const p = k > 0 && k < 2.2 ? (k % 1.1) / 1.1 : -1;
    r.setAttribute("r", p < 0 ? 132 : 125 + p * 60); r.style.opacity = p < 0 ? (t > pick - .3 ? .5 : 0) : 1 - p; });
  along("#s3p2", "#s3d2", fire + .1, one - fire - .1);
  along("#s3p3", "#s3d3", fire + .3, two - fire - .3);
  const flip = (card, at) => { T(`${card} .s3old`, at, .35, { o: [1, 0], y: [0, -30] }, { ease: "in" }); T(`${card} .s3new`, at + .15, .5, { o: [0, 1], y: [30, 0] }, { ease: "back" });
    T(card, at, .6, { s: [1.04, 1] }); LOOPS.push(t => document.querySelector(card).style.borderColor = t > at && t < at + 1.6 ? "#ff5900" : "#232a36"); };
  flip("#s3base", one); flip("#s3uni", two);
  T("#s3w", one, .5, { num: [0, 1] }, { ease: "lin" }); T("#s3w", two, .5, { num: [1, 2] }, { ease: "lin" });
  const rows = document.querySelectorAll(".s3row"), ra = [rep + .2, run, one, two];
  rows.forEach((r, i) => T(r, ra[i], .5, { o: [0, 1], y: [20, 0] }));
  hide("#s3rows", no - .45, .35);
  const xs = document.querySelectorAll("#s3no i"); [C("oracle"), C("keeper"), C("bridge")].forEach((a, i) => T(xs[i], a + .25, .35, { sx: [0, 1] }, { ease: "io" }));
  [C("oracle"), C("keeper"), C("bridge")].forEach((a, i) => T(document.querySelectorAll("#s3no .s3x")[i], a - .25, .45, { o: [0, 1], y: [24, 0] }));
}

// =============================================================== S4 · AI you can audit
{
  const C = (w, ...a) => cue("S4", w, ...a), t0 = SC.S4[0];
  const IN = ["On-time repayments", "Late-payment ratio", "Recent consistency", "Debt against limit", "History length", "On-time streak"];
  const ix = 300, hx = 600, ox = 860, iy = i => 330 + i * 104, hy = i => 290 + i * 81, oy = 590;
  let edges = "";
  IN.forEach((_, i) => { for (let j = 0; j < 8; j++) edges += `<line class="s4e1" x1="${ix}" y1="${iy(i)}" x2="${hx}" y2="${hy(j)}" stroke="#b9bbc6" stroke-width="1.6"/>`; });
  for (let j = 0; j < 8; j++) edges += `<line class="s4e2" x1="${hx}" y1="${hy(j)}" x2="${ox}" y2="${oy}" stroke="#b9bbc6" stroke-width="1.8"/>`;
  scene("S4", "#f3f3f7", `
    <div class="a h2" id="s4h" style="left:120px;top:140px">A neural network, inside the contract.</div>
    <div class="a chip" id="s4chip" style="left:120px;top:222px;background:#fff">6 → 8 → 1 · pure integer math</div>
    ${svgNS(1920, 1080, `${edges}
      ${IN.map((n, i) => `<g class="s4in"><circle cx="${ix}" cy="${iy(i)}" r="15" fill="#fff" stroke="#0a0b0d" stroke-width="3"/><text x="${ix - 30}" y="${iy(i) + 7}" text-anchor="end" font-size="21" font-weight="500" fill="#0a0b0d">${n}</text></g>`).join("")}
      ${[...Array(8)].map((_, j) => `<circle class="s4hid" cx="${hx}" cy="${hy(j)}" r="13" fill="#0a0b0d"/>`).join("")}
      <g id="s4out"><circle cx="${ox}" cy="${oy}" r="40" fill="#ff5900"/><text x="${ox}" y="${oy + 9}" text-anchor="middle" font-size="24" font-weight="700" fill="#fff">557</text><text x="${ox}" y="${oy + 78}" text-anchor="middle" font-size="22" font-weight="600" fill="#0a0b0d">score → tier 1</text></g>
    `)}
    <div class="a" id="s4stats" style="left:1080px;top:300px;width:700px">
      ${[["≈ 37k gas", "One inference, inside the reactive transaction"], ["Bit-exact", "Solidity matches its Python spec, event for event"], ["Monotone", "An on-time repayment can never lower a score"]].map(([a, b]) =>
        `<div class="card s4s" style="padding:30px 36px;margin-bottom:22px;display:flex;align-items:center;gap:30px"><div style="font-size:52px;font-weight:600;letter-spacing:-.03em;width:290px;white-space:nowrap">${a}</div><div style="font-size:23px;color:var(--graphite);line-height:1.35">${b}</div></div>`).join("")}
    </div>
    <div class="a card" id="s4why" style="left:1080px;top:300px;width:700px;padding:44px">
      <div class="eyebrow">Why this tier · stored on-chain</div>
      <div style="font-size:20px;font-weight:600;color:var(--pewter);margin-top:36px;text-transform:uppercase;letter-spacing:.06em">Helped most</div>
      <div style="display:flex;justify-content:space-between;align-items:baseline;margin-top:8px"><span style="font-size:36px;font-weight:600">few or no late payments</span><span style="font-size:36px;font-weight:600;color:var(--ember)">+89</span></div>
      <div style="height:12px;background:var(--fog);border-radius:6px;margin-top:14px"><div class="s4bar" style="height:100%;width:89%;background:var(--ember);border-radius:6px"></div></div>
      <div style="font-size:20px;font-weight:600;color:var(--pewter);margin-top:40px;text-transform:uppercase;letter-spacing:.06em">Held back most</div>
      <div style="display:flex;justify-content:space-between;align-items:baseline;margin-top:8px"><span style="font-size:36px;font-weight:600">a short history</span><span style="font-size:36px;font-weight:600;color:var(--graphite)">−65</span></div>
      <div style="height:12px;background:var(--fog);border-radius:6px;margin-top:14px"><div class="s4bar" style="height:100%;width:65%;background:var(--ink);border-radius:6px"></div></div>
      <div id="s4tag" style="margin-top:40px;display:inline-flex;gap:10px;align-items:center;font-size:24px;font-weight:600;background:#0a0b0d;color:#fff;padding:12px 20px;border-radius:12px"><span class="dot"></span>Explained, not just issued</div>
    </div>`);
  document.querySelectorAll(".s4bar").forEach(b => b.style.transformOrigin = "left");
  pop("#s4h", t0 + .05);
  T(".s4in", C("six") - .2, .5, { o: [0, 1], x: [-20, 0] }, { st: .09 });
  T(".s4e1", C("eight") - .3, .7, { o: [0, .55] }, { st: .008 });
  T(".s4hid", C("eight") - .2, .45, { o: [0, 1], s: [.3, 1] }, { st: .05, ease: "back" });
  document.querySelectorAll(".s4hid,#s4out").forEach(c => { c.style.transformBox = "fill-box"; c.style.transformOrigin = "center"; });
  T(".s4e2", C("one score") - .2, .6, { o: [0, .7] }, { st: .03 });
  T("#s4out", C("one score"), .6, { o: [0, 1], s: [.4, 1] }, { ease: "back" });
  pop("#s4chip", C("integer") - .3);
  // signal flowing through the network
  const e1 = [...document.querySelectorAll(".s4e1")], e2 = [...document.querySelectorAll(".s4e2")], live = C("one score") + .6;
  LOOPS.push(t => { if (t < live) return; const ph = (t - live) * .9;
    e1.forEach((e, k) => { const w = Math.max(0, Math.sin((ph - (k % 6) * .07) * Math.PI * 2 + k * .37)); e.style.stroke = w > .82 ? "#ff5900" : "#b9bbc6"; });
    e2.forEach((e, k) => { const w = Math.sin((ph - .3) * Math.PI * 2 + k * .8); e.style.stroke = w > .7 ? "#ff5900" : "#b9bbc6"; }); });
  const ss = document.querySelectorAll(".s4s"); [C("thirty"), C("bit"), C("monotone")].forEach((a, i) => T(ss[i], a - .35, .6, { o: [0, 1], x: [40, 0] }));
  const w = C("every tier") - .3;
  hide("#s4stats", w - .2);
  pop("#s4why", w + .2, { dy: 30 });
  T(".s4bar", w + .7, 1, { sx: [0, 1] }, { ease: "io", st: .5 });
  T("#s4tag", C("explained") - .2, .55, { o: [0, 1], s: [.8, 1] }, { ease: "back" });
}

// =============================================================== S5 · hard rules
{
  const C = (w, ...a) => cue("S5", w, ...a), t0 = SC.S5[0];
  scene("S5", "#ffffff", `
    <div class="a h1" id="s5a" style="left:140px;top:140px;font-size:76px">The model proposes.</div>
    <div class="a h1 ember" id="s5b" style="left:140px;top:226px;font-size:76px">Hard rules decide.</div>
    ${[["0", "Default anywhere", "Unsecured credit drops to zero on every chain"], ["↓", "Cuts apply immediately", "Bad news never waits for a period to pass"], ["+1", "Raises climb one tier at a time", "Trust is earned period by period"]].map(([g, a, b], i) =>
      `<div class="a card s5r" style="left:${140 + i * 560}px;top:380px;width:520px;height:250px;padding:36px;background:var(--fog);box-shadow:none"><div style="display:flex;align-items:center;gap:20px"><span style="width:70px;height:70px;border-radius:18px;background:${i ? "#0a0b0d" : "#ff5900"};color:#fff;display:grid;place-items:center;font-size:36px;font-weight:700">${g}</span><span style="font-size:30px;font-weight:600;line-height:1.15;width:360px">${a}</span></div><div style="font-size:23px;color:var(--graphite);margin-top:30px;line-height:1.35">${b}</div></div>`).join("")}
    <div class="a" id="s5att" style="left:140px;top:680px;width:1640px;height:240px">
      <div class="eyebrow">The attack a shared credit record must stop</div>
      <div style="position:absolute;top:60px;left:0;font-size:26px;font-weight:600">Base</div>
      <div style="position:absolute;top:150px;left:0;font-size:26px;font-weight:600">Unichain</div>
      <div style="position:absolute;top:76px;left:180px;width:1460px;height:2px;background:#e3e3ea"></div>
      <div style="position:absolute;top:166px;left:180px;width:1460px;height:2px;background:#e3e3ea"></div>
      <div style="position:absolute;top:52px;left:260px;background:#ff5900;color:#fff;font-weight:600;font-size:22px;padding:8px 16px;border-radius:10px">Default here</div>
      <div id="s5win" style="position:absolute;top:110px;left:260px;width:1150px;height:30px;transform-origin:left"><div style="height:100%;border-radius:8px;background:repeating-linear-gradient(45deg,rgba(255,89,0,.22) 0 8px,rgba(255,89,0,.08) 8px 16px);border:2px solid #ff5900"></div></div>
      <div id="s5bor" style="position:absolute;top:142px;left:1410px;background:#0a0b0d;color:#fff;font-weight:600;font-size:22px;padding:8px 16px;border-radius:10px;white-space:nowrap">Borrow there?</div>
      <div id="s5two" style="position:absolute;top:96px;left:380px;font-size:44px;font-weight:600;color:#ff5900">≈ 2 s</div>
    </div>`);
  pop("#s5a", t0 + .05); pop("#s5b", C("hard") - .2);
  const rs = document.querySelectorAll(".s5r"); [C("default"), C("cuts"), C("raises")].forEach((a, i) => pop(rs[i], a - .3, { dy: 30 }));
  const sp = C("speed") - .2, sh = C("shrinks") - .1;
  pop("#s5att", sp);
  T("#s5win", sh, 1.3, { sx: [1, 0.096] }, { ease: "io" });
  T("#s5bor", sh, 1.3, { x: [0, -1040] }, { ease: "io" });
  T("#s5two", C("two seconds") - .2, .6, { o: [0, 1], s: [.6, 1] }, { ease: "back" });
}

// =============================================================== S6 · credit as a dial
{
  const C = (w, ...a) => cue("S6", w, ...a), t0 = SC.S6[0];
  const cx = 960, cy = 905, R = 300, arc = `M ${cx - R} ${cy} A ${R} ${R} 0 0 1 ${cx + R} ${cy}`;
  const tick = (f, l) => { const a = Math.PI * (1 - f), x = cx + Math.cos(a) * (R + 46), y = cy - Math.sin(a) * (R + 46); return `<text x="${x + (f < .1 ? -14 : f > .9 ? 14 : 0)}" y="${y}" text-anchor="${f < .1 ? "end" : f > .9 ? "start" : "middle"}" font-size="20" font-weight="600" fill="#6f737b">${l}</text>`; };
  scene("S6", "#f3f3f7", `
    <div class="a h2" style="left:140px;top:140px">Credit is a dial, not a switch.</div>
    <div class="a" style="left:0;width:1920px;top:265px;display:flex;justify-content:center;align-items:center;gap:26px">
      <div class="card s6t" style="padding:26px 36px;text-align:center"><div style="font-size:20px;color:var(--pewter);font-weight:600">EARNED FROM HISTORY</div><div style="font-size:44px;font-weight:600;margin-top:4px">Unsecured quota</div></div>
      <div class="s6t" style="font-size:60px;font-weight:300">+</div>
      <div class="card s6t" style="padding:26px 36px;text-align:center"><div style="font-size:20px;color:var(--pewter);font-weight:600">YOUR OWN</div><div style="font-size:44px;font-weight:600;margin-top:4px">½ × collateral</div></div>
      <div class="s6t" style="font-size:60px;font-weight:300">=</div>
      <div class="s6t" style="padding:26px 36px;text-align:center;background:#0a0b0d;color:#fff;border-radius:22px"><div style="font-size:20px;color:var(--ember);font-weight:600">ENFORCED BY EVERY POOL</div><div style="font-size:44px;font-weight:600;margin-top:4px">Borrow limit</div></div>
    </div>
    ${svgNS(1920, 1080, `<path d="${arc}" fill="none" stroke="#e1e1e8" stroke-width="34" stroke-linecap="round"/>
      <path id="s6arc" d="${arc}" fill="none" stroke="#ff5900" stroke-width="34" stroke-linecap="round"/>
      ${tick(.04, "Starter · 4")}${tick(.2, "Building · 20")}${tick(.5, "Established · 50")}${tick(.96, "Trusted · 100")}
      <g id="s6needle"><line x1="${cx}" y1="${cy}" x2="${cx - R + 60}" y2="${cy}" stroke="#0a0b0d" stroke-width="8" stroke-linecap="round"/><circle cx="${cx}" cy="${cy}" r="18" fill="#0a0b0d"/></g>
      <text x="${cx}" y="${cy - 80}" text-anchor="middle" font-size="76" font-weight="600" fill="#0a0b0d" id="s6num">4</text>
      <text x="${cx}" y="${cy - 40}" text-anchor="middle" font-size="22" font-weight="500" fill="#6f737b">total unsecured limit</text>`, "")}
    <div class="a" id="s6less" style="left:1370px;top:720px;width:420px"><div style="font-size:30px;font-weight:600">Better record,</div><div style="font-size:30px;font-weight:600;color:var(--ember)">less collateral.</div></div>`);
  pop("#S6 .h2", t0 + .05);
  pop(".s6t", C("quota") - .5, { st: .22 });
  const nd = document.getElementById("s6needle"); nd.style.transformOrigin = `${cx}px ${cy}px`; nd.style.transformBox = "view-box";
  const sw = C("good record") - .6, swd = 1.7;
  T("#s6arc", t0 + .3, .8, { draw: [0, .04] }); T("#s6arc", sw, swd, { draw: [.04, .96] }, { ease: "io" });
  T("#s6needle", t0 + .3, .8, { r: [0, 7] }); T("#s6needle", sw, swd, { r: [7, 173] }, { ease: "io" });
  numEl("#s6num", 0); T("#s6num", sw, swd, { num: [4, 100] }, { ease: "io" });
  pop("#s6less", sw + .5);
}

// =============================================================== S6D · live dashboard demo (real capture)
{
  const C = (w, ...a) => cue("S6D", w, ...a), t0 = SC.S6D[0], t1 = SC.S6D[1];
  const WX = 90, WY = 118, WW = 1330, WH = Math.round(1330 * 810 / 1440), TB = 42, K = 1330 / 1440;
  // narration word -> moment in the real recording (seconds since it started)
  const ANCH = [[t0, 0], [C("brand new"), .3], [C("borrows"), 6.5], [C("repays"), 11.5], [C("lands"), 17.7], [C("both"), 22.0], [C("once more"), 32.0], [C("established"), 38.0], [C("six"), 46.5], [C("reason"), 50.5], [C("linked"), 55.0], [t1 + .3, 58.6]];
  for (let i = 1; i < ANCH.length; i++) if (ANCH[i][0] <= ANCH[i - 1][0] + .05) { ANCH[i][0] = ANCH[i - 1][0] + .05; MISSING.push("S6D anchor order " + i); }
  window.DEMO_SPEEDS = ANCH.slice(1).map((a, i) => ((a[1] - ANCH[i][1]) / (a[0] - ANCH[i][0])).toFixed(2));
  const capAt = t => { if (t <= ANCH[0][0]) return 0; for (let i = 1; i < ANCH.length; i++) if (t <= ANCH[i][0]) { const [ta, ca] = ANCH[i - 1], [tb, cb] = ANCH[i]; return ca + (cb - ca) * (t - ta) / (tb - ta); } return ANCH[ANCH.length - 1][1]; };
  const steps = [
    ["Borrow 1 on Base", "0xab59e9…aec4", C("borrows") - .2],
    ["Repay on time", "0xb31be9…4810", C("repays") - .2],
    ["Score 557 → Tier 1", "scored on Lasna · 0xce2032…a5d155", C("lands") - .3],
    ["Limit 1.6 → 8 on both chains", "Base and Unichain, seconds apart", C("both") - .6],
    ["Once more → Tier 2 · limit 20", "score 600 · 0x78d9db…a272", C("once more") - .2],
  ];
  scene("S6D", "#f3f3f7", `
    <div class="a card" id="s6dwin" style="left:${WX}px;top:${WY}px;width:${WW}px;height:${WH + TB}px;border-radius:18px;overflow:hidden;box-shadow:0 40px 90px -30px rgba(20,25,35,.38)">
      <div style="height:${TB}px;background:#fff;border-bottom:1px solid #ececf1;display:flex;align-items:center;padding:0 18px;gap:9px;position:relative">
        <i style="width:13px;height:13px;border-radius:50%;background:#ff5f57"></i><i style="width:13px;height:13px;border-radius:50%;background:#febc2e"></i><i style="width:13px;height:13px;border-radius:50%;background:#28c840"></i>
        <div class="mono" style="position:absolute;left:50%;transform:translateX(-50%);background:#f3f3f7;border-radius:9px;padding:6px 22px;font-size:15px;color:#6f737b">catena-reactive.vercel.app/?w=0xe079…d780</div>
        <div style="margin-left:auto;display:flex;align-items:center;gap:8px;font-size:14px;font-weight:600;color:#6f737b"><span class="dot"></span>LIVE TESTNETS</div>
      </div>
      <img id="demoimg" style="width:${WW}px;height:${WH}px;display:block;background:#f3f3f7">
    </div>
    ${[["s6r0", 144, 90, 468, 495], ["s6r1", 630, 90, 668, 495]].map(([id, x, y, w, h]) =>
      `<div class="a" id="${id}" style="left:${WX + x * K - 6}px;top:${WY + TB + y * K - 6}px;width:${w * K + 12}px;height:${h * K + 12}px;border:4px solid #ff5900;border-radius:20px"></div>`).join("")}
    <div class="a" id="s6dside" style="left:1452px;top:${WY}px;width:380px">
      <div class="eyebrow" style="margin:6px 0 16px">What the chains just did</div>
      ${steps.map(([a, b], i) => `<div class="s6dstep" style="display:flex;gap:16px;align-items:flex-start;padding:18px 0;border-top:1px solid #dcdce3"><span class="s6dn" style="flex:none;width:40px;height:40px;border-radius:50%;display:grid;place-items:center;font-weight:700;font-size:19px"></span><div><div class="s6dt" style="font-size:25px;font-weight:600;line-height:1.2">${a}</div><div class="mono" style="font-size:14px;color:#8b8d98;margin-top:5px">${b}</div></div></div>`).join("")}
    </div>`);
  pop("#s6dwin", t0 + .1, { s: .96, dy: 30, dur: .8 }); pop("#s6dside", t0 + .5);
  // dashboard frame for this instant (frames are the real recording, re-timed to the words above)
  const im = document.getElementById("demoimg");
  const idxAt = c => { let lo = 0, hi = DEMO.length - 1; while (lo < hi) { const m = (lo + hi + 1) >> 1; if (DEMO[m] <= c) lo = m; else hi = m - 1; } return lo; };
  LOOPS.push(t => { const i = idxAt(capAt(t)), src = `demo/f${String(i).padStart(6, "0")}.jpg`; if (im._s !== src) { im._s = src; im.src = src; window.PENDING = im.decode().catch(() => {}); } });
  // step list: active -> done
  const rows = [...document.querySelectorAll(".s6dstep")], at = steps.map(s => s[2]);
  LOOPS.push(t => rows.forEach((r, i) => {
    const on = t >= at[i], done = i < steps.length - 1 ? t >= at[i + 1] : t >= at[i] + 6, n = r.querySelector(".s6dn");
    r.style.opacity = on ? 1 : .32; n.style.background = done ? "#0a0b0d" : on ? "#ff5900" : "#d5d5dc"; n.style.color = "#fff";
    n.innerHTML = done ? CHECK() : i + 1; r.style.transform = on ? "none" : "translateX(10px)";
  }));
  // rings on the real UI where the change lands
  const ring = (id, a, hold = 2.6) => { T(id, a, .35, { o: [0, 1], s: [1.04, 1] }); T(id, a + hold, .5, { o: [1, 0] }); };
  ring("#s6r0", C("moves") - .1); ring("#s6r1", C("eight") - .15);
  ring("#s6r0", C("established") - .1, 1.5);
}

// =============================================================== S7 · plug in any pool
{
  const C = (w, ...a) => cue("S7", w, ...a), t0 = SC.S7[0];
  const cx = 1400, cy = 520, R = 190, CIRC = 2 * Math.PI * R;
  scene("S7", "#ffffff", `
    <div class="a h2" id="s7h" style="left:140px;top:140px">Any pool can plug in. Even after launch.</div>
    <div class="a" id="s7code" style="left:140px;top:270px;width:860px;background:#0a0d12;border-radius:22px;padding:34px 38px;font-size:23px;line-height:1.75;color:#e6e7ec">
      <div class="mono s7l"><span style="color:#ff8a4c">contract</span> MyPool <span style="color:#ff8a4c">is</span> <b style="color:#fff">CatenaCredit</b> { … }</div>
      <div class="mono s7l" style="color:#5f6672">// report three loan events</div>
      <div class="mono s7l">_reportBorrowed(borrower, amount, dueAt);</div>
      <div class="mono s7l">_reportRepaid(borrower, amount, late);</div>
      <div class="mono s7l">_reportDefault(borrower);</div>
      <div class="mono s7l" style="color:#5f6672">// read one limit</div>
      <div class="mono s7l"><span style="color:#ff8a4c">uint</span> limit = unsecuredLimit(borrower);</div>
    </div>
    <div class="a" id="s7one" style="left:140px;top:700px;width:860px">
      <div style="display:flex;align-items:baseline;gap:22px"><span style="font-size:110px;font-weight:600;letter-spacing:-.05em;line-height:1">1 s</span><span style="font-size:24px;color:var(--graphite);line-height:1.3">for a pool that joined later<br>to receive an existing wallet's limit</span></div>
      <div style="display:flex;gap:12px;margin-top:20px">${["Sync requested", "Answered on Lasna", "Quota 4 set"].map((x, i) => `<span class="chip s7s" style="font-size:21px;${i === 2 ? "background:#ff5900;color:#fff" : ""}">${x}</span>`).join(`<span class="s7s" style="font-size:26px;color:var(--mist);align-self:center">→</span>`)}</div>
    </div>
    ${svgNS(1920, 1080, `
      <circle cx="${cx}" cy="${cy}" r="${R}" fill="none" stroke="#f0f0f4" stroke-width="58"/>
      <circle id="s7g0" cx="${cx}" cy="${cy}" r="${R}" fill="none" stroke="#0a0b0d" stroke-width="58" transform="rotate(-90 ${cx} ${cy})"/>
      <circle id="s7g1" cx="${cx}" cy="${cy}" r="${R}" fill="none" stroke="#4a4f58" stroke-width="58" transform="rotate(-90 ${cx} ${cy})"/>
      <circle id="s7g2" cx="${cx}" cy="${cy}" r="${R}" fill="none" stroke="#ff5900" stroke-width="58" transform="rotate(-90 ${cx} ${cy})"/>
      <text x="${cx}" y="${cy - 6}" text-anchor="middle" font-size="30" font-weight="600" fill="#0a0b0d">Lasna registry</text>
      <text x="${cx}" y="${cy + 30}" text-anchor="middle" font-size="21" fill="#6f737b">share of each wallet's limit</text>`)}
    <div class="a" id="s7leg" style="left:1130px;top:770px;width:560px;font-size:22px">
      ${[["#0a0b0d", "CatenaPool · Base Sepolia", "40%"], ["#4a4f58", "CatenaPool · Unichain Sepolia", "40%"], ["#ff5900", "CreditLinePool · joined later", "20%"]].map(([c, a, b], i) =>
        `<div class="s7li" style="display:flex;justify-content:space-between;padding:6px 0"><span><i style="display:inline-block;width:14px;height:14px;border-radius:4px;background:${c};margin-right:12px;vertical-align:-1px"></i>${a}</span><b>${b}</b></div>`).join("")}
    </div>
    <div class="a" id="s7res" style="left:1555px;top:330px;font-size:20px;font-weight:600;color:var(--steel)">reserve</div>
    <div class="a" id="s7inv" style="left:1100px;top:270px;width:600px;height:0"></div>
    <div class="a" id="s7badge" style="left:1080px;top:905px;display:flex;align-items:center;gap:12px;background:#0a0b0d;color:#fff;font-size:24px;font-weight:600;padding:14px 22px;border-radius:14px"><span class="dot"></span>Total credit ≤ the wallet's limit, always</div>
  `);
  const g = [0, 1, 2].map(i => document.getElementById("s7g" + i));
  const seg = (el, start, len) => { el.setAttribute("stroke-dasharray", `${Math.max(0, len - 3)} ${CIRC}`); el.setAttribute("stroke-dashoffset", -start); };
  const join = C("joined after") - .2;
  LOOPS.push(t => { const p = E.io(clamp((t - t0 - .4) / 1.4)); seg(g[0], 0, CIRC * .4 * p); seg(g[1], CIRC * .4, CIRC * .4 * p);
    const q = E.out(clamp((t - join) / 1)); seg(g[2], CIRC * .8, CIRC * .2 * q);
    document.getElementById("s7res").style.opacity = t > t0 + 1.6 ? 1 - q : 0; });
  pop("#s7h", t0 + .05);
  const L = document.querySelectorAll(".s7l");
  pop("#s7code", C("inherits") - .6);
  T(L[0], C("inherits") - .2, .4, { o: [0, 1], x: [-16, 0] });
  [1, 2, 3, 4].forEach((k, i) => T(L[k], C("reports") - .1 + i * .18, .4, { o: [0, 1], x: [-16, 0] }));
  [5, 6].forEach((k, i) => T(L[k], C("reads") - .1 + i * .18, .4, { o: [0, 1], x: [-16, 0] }));
  const li = document.querySelectorAll(".s7li"); pop(li[0], t0 + .8); pop(li[1], t0 + 1.0); pop(li[2], join + .2);
  pop("#s7one", C("one second") - .5);
  T(".s7s", C("one second") - .1, .4, { o: [0, 1], x: [-14, 0] }, { st: .18 });
  pop("#s7badge", C("shares only") - .1, { s: .9, ease: "back" });
}

// =============================================================== S8 · tested like an attacker (dark)
{
  const C = (w, ...a) => cue("S8", w, ...a), t0 = SC.S8[0];
  const EV = ["borrow", "repay late", "default", "pool joins", "pool leaves", "late callback", "duplicate callback", "out of order", "lost callback", "borrow max", "repay", "sync"];
  scene("S8", "#0a0d12", `
    <div class="a h2" style="left:140px;top:140px;color:#fff">Tested the way an attacker thinks.</div>
    <div class="a" id="s8core" style="left:440px;top:390px;width:360px;height:360px;border-radius:50%;background:#000;border:2px solid #2a313d;display:grid;place-items:center;text-align:center;color:#fff">
      <div><div style="font-size:21px;color:#8b8d98;font-weight:600;letter-spacing:.06em">INVARIANT</div><div style="font-size:34px;font-weight:600;line-height:1.2;margin-top:8px">Total credit<br>≤ wallet's limit</div><div style="margin-top:14px;display:inline-flex;gap:8px;align-items:center;color:#ff5900;font-weight:600;font-size:22px">${CHECK("#ff5900")} holds</div></div>
    </div>
    <div class="a" id="s8ring" style="left:420px;top:370px;width:400px;height:400px;border-radius:50%;border:3px solid #ff5900"></div>
    ${EV.map(e => `<div class="a s8ev" style="left:0;top:0;font-size:20px;font-weight:600;color:#fff;background:#1c222c;border:1px solid #2a313d;padding:8px 14px;border-radius:10px;white-space:nowrap">${e}</div>`).join("")}
    <div class="a" id="s8st" style="left:1130px;top:300px;width:660px;color:#fff">
      <div class="s8b" style="display:flex;align-items:baseline;gap:24px"><span id="s8n1" style="font-size:150px;font-weight:600;letter-spacing:-.05em;line-height:1">0</span><span style="font-size:28px;color:#b9bbc6;line-height:1.3">tests: unit, parity,<br>fuzz, stateful invariants</span></div>
      <div class="s8b" style="display:flex;align-items:baseline;gap:24px;margin-top:30px"><span style="font-size:150px;font-weight:600;letter-spacing:-.05em;line-height:1"><span id="s8n2">0</span><span style="color:#ff5900">/24</span></span><span style="font-size:28px;color:#b9bbc6;line-height:1.3">broken safety rules<br>caught by the tests</span></div>
      <div id="s8grid" style="display:grid;grid-template-columns:repeat(12,40px);gap:10px;margin-top:34px">${[...Array(24)].map(() => `<div class="s8m" style="width:40px;height:40px;border-radius:10px;border:2px solid #2a313d;position:relative"><div class="s8f" style="position:absolute;inset:-2px;border-radius:10px;background:#ff5900;display:grid;place-items:center">${CHECK()}</div></div>`).join("")}</div>
    </div>`);
  pop("#S8 .h2", t0 + .05);
  pop("#s8core", t0 + .3, { s: .85, ease: "back" });
  numEl("#s8n1", 0); numEl("#s8n2", 0);
  pop("#s8st .s8b:nth-child(1)", C("fifty") - .4); T("#s8n1", C("fifty") - .2, 1.2, { num: [0, 55] });
  pop("#s8st .s8b:nth-child(2)", C("mutation") - .3);
  const m0 = C("breaks"), m1 = C("every single") + .3;
  T("#s8n2", m0, m1 - m0, { num: [0, 24] }, { ease: "lin" });
  pop("#s8grid", C("mutation") - .1);
  T(".s8f", m0, .3, { o: [0, 1], s: [.5, 1] }, { st: (m1 - m0) / 24, ease: "back" });
  // chaos: random events thrown at the invariant, bouncing off
  const evs = [...document.querySelectorAll(".s8ev")], start = C("stateful") - .4, ccx = 620, ccy = 570;
  LOOPS.push(t => {
    evs.forEach((e, k) => {
      const per = 2.6, ph = t - start - k * (per / evs.length);
      if (ph < 0) { e.style.opacity = 0; return; }
      const cyc = Math.floor(ph / per), p = (ph % per) / per, a = (k * 137.5 + cyc * 61) * Math.PI / 180;
      const r = p < .55 ? lerp(420, 215, E.in(p / .55)) : lerp(215, 290, E.out((p - .55) / .45));
      e.style.transform = `translate(${ccx + Math.cos(a) * r * 1.05 - e.offsetWidth / 2}px,${ccy + Math.sin(a) * r * .68 - 20}px)`;
      e.style.opacity = p < .12 ? p / .12 : p > .55 ? Math.max(0, 1 - (p - .55) / .3) : 1;
      e.style.borderColor = p > .5 && p < .7 ? "#ff5900" : "#2a313d";
    });
    const ring = document.getElementById("s8ring"), q = ((t - start) % .65) / .65;
    ring.style.opacity = t < start ? 0 : (1 - q) * .8; ring.style.transform = `scale(${0.92 + q * .25})`;
  });
}

// =============================================================== S9 · close
{
  const C = (w, ...a) => cue("S9", w, ...a), t0 = SC.S9[0];
  scene("S9", "#ffffff", `
    <div class="a" id="s9logo" style="left:0;width:1920px;top:190px;display:flex;justify-content:center;align-items:center;gap:28px">${LOGO(104)}<span style="font-size:96px;font-weight:600;letter-spacing:-.04em">Catena</span></div>
    <div class="a h1" id="s9h" style="left:0;width:1920px;top:380px;text-align:center;font-size:96px">One repayment record.<br>Credit on <span class="u">every chain.<i id="s9u"></i></span></div>
    <div class="a" id="s9links" style="left:0;width:1920px;top:690px;display:flex;justify-content:center;gap:20px">
      <span class="s9l" style="background:#ff5900;color:#fff;font-size:30px;font-weight:600;padding:20px 34px;border-radius:16px">catena-reactive.vercel.app</span>
      <span class="s9l" style="background:var(--fog);font-size:30px;font-weight:600;padding:20px 34px;border-radius:16px" class="mono">github.com/samuel025/catena</span>
    </div>
    <div class="a" id="s9foot" style="left:0;width:1920px;top:830px;text-align:center;font-size:22px;color:var(--pewter);font-weight:500">Built on Reactive Network · Reactive Meets AI · Live on Lasna, Base Sepolia and Unichain Sepolia</div>`);
  pop("#s9logo", t0 + .1, { s: .85, ease: "back", dur: .8 });
  pop("#s9h", C("one repayment") - .3, { dur: .8 });
  T("#s9u", C("every chain") - .1, .9, { sx: [0, 1] }, { ease: "io" });
  pop(".s9l", C("dashboard") - .4, { st: .25 });
  pop("#s9foot", C("dashboard") + .4);
}
