/**
 * Cosmic Dance view.
 * 1. The Dance: two planets on their orbits, starting from their true heliocentric
 *    positions at birth; a line joins them every few days. Venus & Earth draw the
 *    five-petal rose over 8 years (13 Venus orbits ≈ 8 Earth orbits).
 * 2. Sky Chord: a sweep travels the natal wheel from the Ascendant and each planet
 *    sounds its Cousto "cosmic octave" tone as it is crossed.
 */

const ORBITS = {
  Mercury: { period: 87.9691, radius: 0.387 },
  Venus: { period: 224.701, radius: 0.723 },
  Earth: { period: 365.25636, radius: 1.0 },
  Mars: { period: 686.98, radius: 1.524 },
  Jupiter: { period: 4332.589, radius: 5.203 },
  Saturn: { period: 10759.22, radius: 9.537 }
};

const DANCE_PAIRS = [
  { a: "Venus", b: "Earth", years: 8, step: 3, sub: "8 years · the rose of Venus",
    caption: "Thirteen Venus years almost exactly equal eight Earth years, so the lines close into a five-petalled rose. It is the same 8-year cycle Maya astronomers tracked in the Dresden Codex." },
  { a: "Mercury", b: "Earth", years: 7, step: 2, sub: "7 years · a crown of 22 points",
    caption: "Mercury overtakes Earth every 116 days. Each lap leaves a cusp, so seven years weave a crown of about 22 points around a lace-work centre." },
  { a: "Mars", b: "Earth", years: 15, step: 5, sub: "15 years · the Mars rosette",
    caption: "Earth overtakes Mars every 26 months. After roughly 15 years the close approaches line up again, and the lines trace a seven-lobed rosette." },
  { a: "Mercury", b: "Venus", years: 6, step: 2, sub: "6 years · a 15-petal mandala",
    caption: "Mercury overtakes Venus every 145 days, and each overtaking adds a petal. Six years hold fifteen of them." },
  { a: "Jupiter", b: "Saturn", years: 60, step: 25, sub: "60 years · the great trigon",
    caption: "Jupiter and Saturn meet every 19.86 years, each meeting about 120° on from the last. Three meetings make a triangle, and the lines between them bloom into a trefoil. Kepler drew these great conjunctions as a slowly turning triangle." }
];

let danceState = { pair: 0, raf: null, chordRaf: null };

// Mean heliocentric longitude at J2000 and daily motion (degrees), used only when
// the server did not send true positions.
const MEAN_ELEMENTS = {
  Mercury: [252.25084, 4.09233445], Venus: [181.97973, 1.60213034], Earth: [100.46435, 0.98560910],
  Mars: [355.45332, 0.52403840], Jupiter: [34.40438, 0.08308676], Saturn: [49.94432, 0.03346063]
};

function heliocentricAtBirth(data) {
  if (data.heliocentric) return data.heliocentric;
  const days = (birthDateOf(data).getTime() - Date.UTC(2000, 0, 1, 12)) / DAY_MS;
  const out = {};
  Object.entries(MEAN_ELEMENTS).forEach(([name, [l0, rate]]) => { out[name] = ((l0 + rate * days) % 360 + 360) % 360; });
  return out;
}

function renderDanceView(data) {
  const el = document.getElementById("container-dance");
  if (!el || !data) return;
  el.innerHTML = `
    <div class="night dance-card">
      <div class="dance-stage"><canvas id="dance-canvas" aria-label="Orbital dance drawing"></canvas></div>
      <div class="dance-panel">
        <div>
          <div class="eyebrow">The dance · from your birthday</div>
          <h3 id="dance-title"></h3>
        </div>
        <div class="dance-pairs" id="dance-pairs">
          ${DANCE_PAIRS.map((p, i) => `<button class="dance-pair ${i === danceState.pair ? "on" : ""}" data-i="${i}"><span>${p.a} &amp; ${p.b}</span><small>${p.sub.split(" · ")[0]}</small></button>`).join("")}
        </div>
        <div>
          <div class="dance-progress"><div id="dance-bar"></div></div>
          <div class="dance-years" id="dance-years" style="margin-top:6px;"></div>
        </div>
        <p class="dance-caption" id="dance-caption"></p>
        <div class="dance-actions">
          <button class="btn btn-night" id="dance-replay">↻ Replay</button>
          <button class="btn btn-night" id="dance-save">Save image</button>
        </div>
      </div>
    </div>

    <div class="night chord-card">
      <div id="sky-wheel-wrap">${renderSkyWheel(data)}</div>
      <div>
        <div class="eyebrow">Sky chord · the music of your birth sky</div>
        <h3 style="font-size:1.7rem; margin:0.3rem 0 0.6rem;">Hear your chart</h3>
        <p class="dance-caption">A sweep sets out from your Ascendant and travels the zodiac. As it crosses each planet you hear that planet's tone, from Hans Cousto's cosmic octave: its orbital period doubled until it becomes audible. The spacing of the notes is the spacing of your planets.</p>
        <div class="chord-notes" id="chord-notes">
          ${chordOrder(data).map(p => `<div class="chord-note" data-p="${p.name}"><b>${PLANET_GLYPHS[p.name]} ${p.name}</b><span>${freqLabel(p.name)}</span></div>`).join("")}
        </div>
        <div class="dance-actions">
          <button class="btn btn-night primary" id="chord-play">▶ Play the sweep</button>
          <button class="btn btn-night" id="chord-strum">Strum the chord</button>
        </div>
        <p class="muted" id="chord-hint" style="font-size:0.78rem; margin-top:0.8rem;"></p>
      </div>
    </div>`;

  document.getElementById("dance-pairs").onclick = e => {
    const b = e.target.closest(".dance-pair");
    if (!b) return;
    danceState.pair = +b.getAttribute("data-i");
    document.querySelectorAll(".dance-pair").forEach(x => x.classList.toggle("on", x === b));
    startDance(data);
  };
  document.getElementById("dance-replay").onclick = () => startDance(data);
  document.getElementById("dance-save").onclick = saveDanceImage;
  document.getElementById("chord-play").onclick = () => playSweep(data);
  document.getElementById("chord-strum").onclick = () => strumChord(data);
  bindTooltips(document.getElementById("sky-wheel-wrap"));
}

/* ---------- The Dance ---------- */

function startDance(data) {
  const canvas = document.getElementById("dance-canvas");
  if (!canvas) return;
  cancelAnimationFrame(danceState.raf);

  const pair = DANCE_PAIRS[danceState.pair];
  const A = ORBITS[pair.a], B = ORBITS[pair.b];
  const helio = heliocentricAtBirth(data);
  const seedA = helio[pair.a], seedB = helio[pair.b];
  const birth = birthDateOf(data);

  document.getElementById("dance-title").textContent = `${pair.a} & ${pair.b}`;
  document.getElementById("dance-caption").textContent = pair.caption;

  const rect = canvas.getBoundingClientRect();
  const dpr = window.devicePixelRatio || 1;
  canvas.width = Math.round(rect.width * dpr);
  canvas.height = Math.round(rect.height * dpr);
  const ctx = canvas.getContext("2d");
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  const W = rect.width, H = rect.height, cx = W / 2, cy = H / 2;
  const scale = (Math.min(W, H) / 2 - 28) / Math.max(A.radius, B.radius);

  const pos = (orb, seed, t) => {
    const L = (seed + 360 * t / orb.period) * Math.PI / 180;
    return [cx + orb.radius * scale * Math.cos(L), cy - orb.radius * scale * Math.sin(L)];
  };

  const totalDays = pair.years * 365.25;
  const steps = Math.floor(totalDays / pair.step);
  const reduce = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  const duration = reduce ? 0 : 7000;
  const t0 = performance.now();

  const trail = document.createElement("canvas");
  trail.width = canvas.width; trail.height = canvas.height;
  const tctx = trail.getContext("2d");
  tctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  tctx.lineWidth = 0.7;
  tctx.globalCompositeOperation = "lighter";

  const gold = [233, 216, 166], rose = [212, 101, 154];
  let i = 0;

  const frame = now => {
    const progress = duration ? Math.min(1, ((now || performance.now()) - t0) / duration) : 1;
    const end = Math.floor(steps * progress);
    for (; i <= end; i++) {
      const t = i * pair.step;
      const [ax, ay] = pos(A, seedA, t), [bx, by] = pos(B, seedB, t);
      const k = i / steps;
      const c = gold.map((g, j) => Math.round(g + (rose[j] - g) * k));
      tctx.strokeStyle = `rgba(${c[0]},${c[1]},${c[2]},0.32)`;
      tctx.beginPath(); tctx.moveTo(ax, ay); tctx.lineTo(bx, by); tctx.stroke();
    }
    const t = Math.min(i, steps) * pair.step;

    ctx.clearRect(0, 0, W, H);
    ctx.strokeStyle = "rgba(239,235,223,0.10)";
    ctx.lineWidth = 1;
    [A, B].forEach(o => { ctx.beginPath(); ctx.arc(cx, cy, o.radius * scale, 0, Math.PI * 2); ctx.stroke(); });
    ctx.drawImage(trail, 0, 0, W, H);

    const sunGlow = ctx.createRadialGradient(cx, cy, 0, cx, cy, 14);
    sunGlow.addColorStop(0, "rgba(255,226,160,1)");
    sunGlow.addColorStop(1, "rgba(255,226,160,0)");
    ctx.fillStyle = sunGlow; ctx.beginPath(); ctx.arc(cx, cy, 14, 0, Math.PI * 2); ctx.fill();

    [[pair.a, A, seedA], [pair.b, B, seedB]].forEach(([name, o, s]) => {
      const [x, y] = pos(o, s, t);
      ctx.fillStyle = name === "Earth" ? "#8FC3E8" : PLANET_COLORS_NIGHT[name];
      ctx.beginPath(); ctx.arc(x, y, 4.5, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = "rgba(239,235,223,0.8)";
      ctx.font = "11px Inter, sans-serif";
      ctx.fillText(name, x + 8, y - 6);
    });

    const date = new Date(birth.getTime() + t * DAY_MS);
    document.getElementById("dance-bar").style.width = `${(Math.min(i, steps) / steps) * 100}%`;
    document.getElementById("dance-years").textContent =
      `Year ${(t / 365.25).toFixed(1)} of ${pair.years} · ${fmtDate(birth, { month: "short", year: "numeric" })} → ${fmtDate(date, { month: "short", year: "numeric" })}`;

    if (i <= steps) danceState.raf = requestAnimationFrame(frame);
  };
  frame(t0);
}

function saveDanceImage() {
  const canvas = document.getElementById("dance-canvas");
  if (!canvas) return;
  const out = document.createElement("canvas");
  out.width = canvas.width; out.height = canvas.height;
  const o = out.getContext("2d");
  o.fillStyle = "#131B16";
  o.fillRect(0, 0, out.width, out.height);
  o.drawImage(canvas, 0, 0);
  const pair = DANCE_PAIRS[danceState.pair];
  const a = document.createElement("a");
  a.href = out.toDataURL("image/png");
  a.download = `cosmic-dance-${pair.a}-${pair.b}.png`.toLowerCase();
  a.click();
}

/* ---------- Sky Chord ---------- */

function chordOrder(data) {
  const asc = data.ascendant.longitude;
  return PLANET_ORDER.map(name => ({ name, lon: data.planets[name].longitude, rel: (data.planets[name].longitude - asc + 360) % 360 }))
    .sort((a, b) => a.rel - b.rel);
}

function freqLabel(planet) {
  const hz = (typeof PLANETARY_FREQUENCIES !== "undefined" && PLANETARY_FREQUENCIES[planet]) || 136.1;
  const names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"];
  const midi = Math.round(69 + 12 * Math.log2(hz / 440));
  return `${hz.toFixed(1)} Hz · ${names[((midi % 12) + 12) % 12]}`;
}

function renderSkyWheel(data) {
  const S = 360, C = S / 2;
  const asc = data.ascendant.longitude;
  const ang = lon => 180 - (lon - asc);   // Ascendant at the left (east), zodiac counter-clockwise
  let svg = `<svg class="sky-wheel" id="sky-wheel" viewBox="0 0 ${S} ${S}" role="img" aria-label="Natal wheel for the sky chord">`;
  svg += `<circle cx="${C}" cy="${C}" r="170" fill="rgba(239,235,223,0.03)" stroke="rgba(239,235,223,0.14)"/>`;
  for (let i = 0; i < 12; i++) {
    const a0 = ang(i * 30 + 30), a1 = ang(i * 30);
    svg += `<path d="${arcPath(C, C, 144, 170, a0, a1)}" fill="${i % 2 ? "rgba(239,235,223,0.05)" : "rgba(239,235,223,0.02)"}" stroke="rgba(239,235,223,0.12)"/>`;
    const [tx, ty] = polar(C, C, 157, ang(i * 30 + 15));
    svg += `<text x="${tx.toFixed(1)}" y="${ty.toFixed(1)}" text-anchor="middle" dominant-baseline="central" class="glyph" font-size="12" fill="#A3AC9D">${SIGN_GLYPHS[i]}</text>`;
  }
  svg += `<circle cx="${C}" cy="${C}" r="60" fill="none" stroke="rgba(239,235,223,0.08)"/>`;
  const [ax, ay] = polar(C, C, 176, 180);
  svg += `<line x1="${C - 60}" y1="${C}" x2="${ax}" y2="${ay}" stroke="#E9D8A6" stroke-width="1.5"/>`;
  svg += `<text x="${ax + 2}" y="${ay - 8}" fill="#E9D8A6" font-size="10" letter-spacing="1">ASC</text>`;

  // Planets, nudged inward when they crowd each other
  const placed = [];
  chordOrder(data).forEach(p => {
    let r = 122;
    placed.forEach(q => { if (Math.abs(((p.rel - q.rel + 540) % 360) - 180) < 9 && q.r === r) r -= 22; });
    placed.push({ rel: p.rel, r });
    const [x, y] = polar(C, C, r, ang(p.lon));
    const pl = data.planets[p.name];
    const tip = `<strong>${p.name}</strong> in ${pl.sign} ${pl.dms}<br><span class='tt-sub'>${freqLabel(p.name)}</span>`;
    svg += `<g class="pl-node" data-p="${p.name}" data-tip="${escapeHtml(tip)}">
      <circle class="pl-halo" cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="13" fill="${PLANET_COLORS_NIGHT[p.name]}" fill-opacity="0.18"/>
      <circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="10" fill="#131B16" stroke="${PLANET_COLORS_NIGHT[p.name]}" stroke-width="1.5"/>
      <text x="${x.toFixed(1)}" y="${y.toFixed(1)}" text-anchor="middle" dominant-baseline="central" class="glyph pl-glyph" font-size="12" fill="#EFEBDF">${PLANET_GLYPHS[p.name]}</text>
    </g>`;
  });

  svg += `<line id="sky-sweep" x1="${C}" y1="${C}" x2="${C - 172}" y2="${C}" stroke="#E9D8A6" stroke-width="2" stroke-linecap="round" opacity="0"/>`;
  svg += `<circle cx="${C}" cy="${C}" r="4" fill="#E9D8A6"/>`;
  svg += `</svg>`;
  return svg;
}

function lightPlanet(name) {
  const node = document.querySelector(`#sky-wheel .pl-node[data-p="${name}"] .pl-halo`);
  const note = document.querySelector(`.chord-note[data-p="${name}"]`);
  if (node) {
    node.setAttribute("fill-opacity", "0.7");
    node.setAttribute("r", "18");
    setTimeout(() => { node.setAttribute("fill-opacity", "0.18"); node.setAttribute("r", "13"); }, 700);
  }
  if (note) {
    note.classList.add("lit");
    setTimeout(() => note.classList.remove("lit"), 900);
  }
  if (typeof playCelestialTone === "function") playCelestialTone(name);
}

function soundHint() {
  const hint = document.getElementById("chord-hint");
  if (hint) hint.textContent = (typeof soundEnabled !== "undefined" && !soundEnabled)
    ? "Sound is muted. Turn it on with the speaker button at the top right." : "";
}

function playSweep(data) {
  soundHint();
  cancelAnimationFrame(danceState.chordRaf);
  const sweep = document.getElementById("sky-sweep");
  if (!sweep) return;
  const order = chordOrder(data);
  const duration = 9000;
  const t0 = performance.now();
  let fired = 0;
  sweep.setAttribute("opacity", "1");
  const C = 180;

  const step = now => {
    const p = Math.min(1, (now - t0) / duration);
    const deg = p * 360;
    const [x, y] = polar(C, C, 172, 180 - deg);
    sweep.setAttribute("x2", x.toFixed(1));
    sweep.setAttribute("y2", y.toFixed(1));
    while (fired < order.length && order[fired].rel <= deg) lightPlanet(order[fired++].name);
    if (p < 1) danceState.chordRaf = requestAnimationFrame(step);
    else setTimeout(() => sweep.setAttribute("opacity", "0"), 400);
  };
  danceState.chordRaf = requestAnimationFrame(step);
}

function strumChord(data) {
  soundHint();
  chordOrder(data).forEach((p, i) => setTimeout(() => lightPlanet(p.name), i * 110));
}

function stopDance() {
  cancelAnimationFrame(danceState.raf);
  cancelAnimationFrame(danceState.chordRaf);
}
