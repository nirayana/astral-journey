/**
 * Birth Time view: a scrubber across the minutes around the recorded birth time.
 * Each time-sensitive factor is a lane of segments (from /api/sensitivity); a gold
 * handle can be dragged or stepped with the keyboard. Crossing a boundary snaps
 * and ticks, a diff lists what changed, and releasing previews the D1 and D9
 * charts for that moment, which can be saved as the new birth time.
 */

const BT_WINDOWS = [15, 30, 60, 120];
const BT_SNAP_SECONDS = 12;
const BT_KEY_FACTORS = ["lagna", "d9", "moon_pada", "dasha"];

let btState = { data: null, offset: 0, window: 60, previewId: 0, profileId: null, payload: null };

function defaultBirthWindow(profile) {
  const acc = profile && profile.timeAccuracy;
  return acc === "unknown" ? 120 : acc === "approx" ? 60 : 30;  // exact and rectified: ±30
}

async function renderBirthTimeView(data, force) {
  const el = document.getElementById("container-birthtime");
  if (!el || !data) return;
  const profile = currentProfileId ? Store.getProfile(currentProfileId) : null;
  const payload = profile ? profileToPayload(profile) : Object.assign({}, data.birth_input, { name: data.name });

  if (force || btState.profileId !== (profile ? profile.id : "sample") || !btState.data) {
    btState = { data: null, offset: 0, window: defaultBirthWindow(profile), previewId: 0,
                profileId: profile ? profile.id : "sample", payload };
  }
  const state = btState;
  el.innerHTML = `<div class="loading-line">Testing every minute around your birth…</div>`;
  try {
    const res = await fetch("/api/sensitivity", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify(Object.assign({}, payload, { window_minutes: btState.window }))
    });
    if (!res.ok) throw new Error(res.status);
    const result = await res.json();
    if (state !== btState || data !== currentKundli) return;
    btState.data = result;
  } catch (e) {
    if (state !== btState || data !== currentKundli) return;
    el.innerHTML = `<div class="card"><div class="view-notice">Birth-time analysis is currently unavailable. Please try again.</div></div>`;
    return;
  }
  drawBirthTime(profile);
}

function btPct(offsetMin) {
  const w = btState.data.window_minutes;
  return ((offsetMin + w) / (2 * w)) * 100;
}

function btValueAt(factor, offsetMin) {
  const segs = factor.segments;
  for (const s of segs) if (offsetMin >= s.from && offsetMin < s.to) return s.value;
  return segs[segs.length - 1].value;
}

function btClock(offsetMin, withSeconds) {
  const [h, m] = btState.data.recorded_time.split(":").map(Number);
  let total = Math.round((h * 60 + m) * 60 + offsetMin * 60);
  total = ((total % 86400) + 86400) % 86400;
  const hh = Math.floor(total / 3600), mm = Math.floor((total % 3600) / 60), ss = total % 60;
  return `${String(hh).padStart(2, "0")}:${String(mm).padStart(2, "0")}${withSeconds ? ":" + String(ss).padStart(2, "0") : ""}`;
}

function drawBirthTime(profile) {
  const el = document.getElementById("container-birthtime");
  const d = btState.data;
  const byKey = Object.fromEntries(d.factors.map(f => [f.key, f]));
  const acc = !profile ? null : profile.timeAccuracy === "rectified" ? { label: "Rectified" }
    : (TIME_ACCURACY.find(a => a.key === (profile.timeAccuracy || "exact")) || TIME_ACCURACY[0]);

  const meters = BT_KEY_FACTORS.map(k => {
    const f = byKey[k];
    const pct = Math.min(100, (f.stable_minutes / d.window_minutes) * 100);
    return `<div class="bt-meter band-${f.band.name.replace(/[^a-z]/g, "")}">
        <div class="bt-meter-top"><span>${escapeHtml(f.label.replace(/ \(.*\)/, ""))}</span><b>${f.stable_minutes >= d.window_minutes ? `±${d.window_minutes}+` : `±${Math.round(f.stable_minutes)}`} min</b></div>
        <div class="bt-meter-bar"><span style="width:${Math.max(3, pct)}%"></span></div>
        <div class="bt-meter-note">${escapeHtml(f.band.name)} · ${escapeHtml(f.value)}</div>
      </div>`;
  }).join("");

  el.innerHTML = `
    <div class="night bt-hero">
      <div>
        <div class="eyebrow">Recorded ${d.recorded_time}${acc ? ` · ${escapeHtml(acc.label.toLowerCase())} time` : ""}</div>
        <h2 class="bt-headline">${escapeHtml(d.headline)}</h2>
        <p class="bt-sub">Every minute earlier or later moves your dasha dates by about <b>${d.dasha_shift_days_per_minute} days</b>.</p>
      </div>
      <div class="bt-meters">${meters}</div>
    </div>

    <div class="card bt-card">
      <div class="bt-toolbar">
        <div class="bt-readout">
          <span class="bt-clock" id="bt-clock">${d.recorded_time}</span>
          <span class="bt-delta" id="bt-delta">your recorded time</span>
        </div>
        <div class="bt-windows" role="group" aria-label="Window">
          ${BT_WINDOWS.map(w => `<button class="seg-btn ${w === d.window_minutes ? "on" : ""}" data-w="${w}">±${w}m</button>`).join("")}
        </div>
      </div>

      <div class="bt-board">
        <div class="bt-labels">
          <div class="bt-ruler-label"></div>
          ${d.factors.map(f => `<div class="bt-label" data-key="${f.key}" title="${escapeHtml(f.meaning)}"><span>${escapeHtml(f.label.replace(/ \(.*\)/, ""))}</span><small id="bt-val-${f.key}">${escapeHtml(f.value)}</small></div>`).join("")}
        </div>
        <div class="bt-area" id="bt-area" tabindex="0" role="slider" aria-label="Birth time" aria-valuemin="${-d.window_minutes}" aria-valuemax="${d.window_minutes}" aria-valuenow="0" aria-valuetext="${d.recorded_time}">
          <div class="bt-ruler">${btRuler(d.window_minutes)}</div>
          ${d.factors.map(f => `<div class="bt-track" data-key="${f.key}">${f.segments.map((s, i) => {
            const left = btPct(s.from), width = btPct(s.to) - btPct(s.from);
            const home = s.from <= 0 && 0 < s.to;
            const sign = SIGN_NAMES.indexOf(s.value);
            const text = width > 9 ? `<span>${escapeHtml(s.value)}</span>`
              : width > 2.2 && sign >= 0 ? `<span class="glyph bt-glyph">${SIGN_GLYPHS[sign]}</span>` : "";
            return `<div class="bt-seg ${i % 2 ? "alt" : ""} ${home ? "home" : ""}" style="left:${left}%;width:${width}%" title="${escapeHtml(s.value)} · ${s.from_label}–${s.to_label}">${text}</div>`;
          }).join("")}</div>`).join("")}
          <div class="bt-recorded" style="left:${btPct(0)}%"><span>recorded</span></div>
          <div class="bt-handle" id="bt-handle" style="left:${btPct(0)}%"><span class="bt-knob"></span></div>
        </div>
      </div>
      <p class="bt-help">Drag the gold line, or focus it and use ← → (one minute) and Shift + ← → (ten seconds). It snaps to the moments where something changes.</p>

      <div class="bt-bottom">
        <div class="bt-diff" id="bt-diff"></div>
        <div class="bt-preview" id="bt-preview">
          <div class="bt-mini"><div class="bt-mini-title">D1 · Rashi</div><div id="bt-mini-d1"></div></div>
          <div class="bt-mini"><div class="bt-mini-title">D9 · Navamsha</div><div id="bt-mini-d9"></div></div>
        </div>
      </div>
    </div>`;

  document.querySelectorAll(".bt-windows [data-w]").forEach(b => b.onclick = () => {
    btState.window = Number(b.dataset.w);
    btState.offset = 0;
    renderBirthTimeView(currentKundli);
  });
  wireBirthScrubber();
  btUpdate(0, false);
  btPreview(0);
}

function btRuler(w) {
  const step = w <= 15 ? 5 : w <= 30 ? 5 : w <= 60 ? 15 : 30;
  let html = "";
  for (let m = -w; m <= w; m += step) {
    const pct = btPct(m);
    html += `<span class="bt-tick ${m === 0 ? "zero" : ""}" style="left:${pct}%"><em>${m === 0 ? btState.data.recorded_time : (m > 0 ? "+" : "−") + Math.abs(m)}</em></span>`;
  }
  return html;
}

function btBoundaries() {
  const out = [];
  btState.data.factors.forEach(f => f.segments.slice(1).forEach(s => {
    if (f.key !== "d60") out.push({ at: s.from, key: f.key, label: f.label, value: s.value });
  }));
  return out.sort((a, b) => a.at - b.at);
}

function wireBirthScrubber() {
  const area = document.getElementById("bt-area");
  if (!area) return;
  const w = btState.data.window_minutes;
  const bounds = btBoundaries();

  const offsetFromX = clientX => {
    const r = area.getBoundingClientRect();
    const frac = Math.min(1, Math.max(0, (clientX - r.left) / r.width));
    let off = -w + frac * 2 * w;
    const snap = bounds.find(b => Math.abs(b.at - off) * 60 <= BT_SNAP_SECONDS * (w / 30));
    if (snap) off = snap.at + 1 / 120; // half a second past the change, so the new value shows
    return off;
  };

  let dragging = false;
  area.addEventListener("pointerdown", e => {
    dragging = true;
    area.setPointerCapture(e.pointerId);
    area.classList.add("dragging");
    btUpdate(offsetFromX(e.clientX), true);
  });
  area.addEventListener("pointermove", e => { if (dragging) btUpdate(offsetFromX(e.clientX), true); });
  const end = () => {
    if (!dragging) return;
    dragging = false;
    area.classList.remove("dragging");
    btPreview(btState.offset);
  };
  area.addEventListener("pointerup", end);
  area.addEventListener("pointercancel", end);
  area.addEventListener("keydown", e => {
    const step = e.shiftKey ? 1 / 6 : 1;
    let next = null;
    if (e.key === "ArrowRight") next = btState.offset + step;
    else if (e.key === "ArrowLeft") next = btState.offset - step;
    else if (e.key === "Home") next = -w;
    else if (e.key === "End") next = w;
    else if (e.key === "0") next = 0;
    if (next === null) return;
    e.preventDefault();
    btUpdate(Math.min(w, Math.max(-w, next)), true);
    clearTimeout(btState.keyTimer);
    btState.keyTimer = setTimeout(() => btPreview(btState.offset), 350);
  });
}

function btUpdate(offset, interactive) {
  const d = btState.data;
  const prev = btState.offset;
  btState.offset = offset;
  const handle = document.getElementById("bt-handle");
  if (handle) handle.style.left = `${btPct(offset)}%`;

  const clock = document.getElementById("bt-clock");
  const delta = document.getElementById("bt-delta");
  const secs = Math.round(offset * 60);
  if (clock) clock.textContent = btClock(offset, Math.abs(secs % 60) !== 0);
  if (delta) {
    delta.textContent = secs === 0 ? "your recorded time"
      : `${Math.floor(Math.abs(secs) / 60)} min${Math.abs(secs) % 60 ? ` ${Math.abs(secs) % 60} s` : ""} ${secs < 0 ? "earlier" : "later"}`;
  }
  const area = document.getElementById("bt-area");
  if (area) {
    area.setAttribute("aria-valuenow", offset.toFixed(2));
    area.setAttribute("aria-valuetext", btClock(offset, true));
  }

  const changed = [];
  let crossed = false;
  d.factors.forEach(f => {
    const now = btValueAt(f, offset);
    const was = btValueAt(f, prev);
    if (now !== was && f.key !== "d60") crossed = true;
    const small = document.getElementById(`bt-val-${f.key}`);
    if (small) small.textContent = now;
    const label = document.querySelector(`.bt-label[data-key="${f.key}"]`);
    const differs = now !== f.value;
    if (label) label.classList.toggle("changed", differs);
    document.querySelectorAll(`.bt-track[data-key="${f.key}"] .bt-seg`).forEach((seg, i) => {
      const s = f.segments[i];
      seg.classList.toggle("here", offset >= s.from && offset < s.to);
    });
    if (differs) changed.push({ f, now });
  });
  if (interactive && crossed) btTick();

  const diff = document.getElementById("bt-diff");
  if (diff) {
    diff.innerHTML = changed.length
      ? `<div class="bt-diff-title">At ${btClock(offset, true)}, compared with ${d.recorded_time}</div>` +
        changed.map(({ f, now }) => `<div class="bt-diff-row"><span>${escapeHtml(f.label)}</span><b>${escapeHtml(f.value)} → ${escapeHtml(now)}</b></div>`).join("") +
        (btState.payload && currentProfileId ? `<div class="bt-actions"><button class="btn btn-gold btn-sm" onclick="btSaveTime()">Use ${btClock(offset)} as the birth time</button><button class="btn btn-outline btn-sm" onclick="btUpdate(0, true); btPreview(0);">Back to ${d.recorded_time}</button></div>` : "")
      : `<div class="bt-diff-title">Nothing changes at ${btClock(offset, true)}</div><p class="muted" style="font-size:0.86rem;">Every factor here matches your recorded time. Drag towards a boundary to see what flips first.</p>`;
  }
}

let btAudio = null;
function btTick() {
  if (typeof soundEnabled !== "undefined" && !soundEnabled) return;
  try {
    const Ctx = window.AudioContext || window.webkitAudioContext;
    btAudio = btAudio || new Ctx();
    const t = btAudio.currentTime;
    const osc = btAudio.createOscillator(), gain = btAudio.createGain();
    osc.type = "triangle";
    osc.frequency.setValueAtTime(1320, t);
    gain.gain.setValueAtTime(0.0001, t);
    gain.gain.exponentialRampToValueAtTime(0.05, t + 0.005);
    gain.gain.exponentialRampToValueAtTime(0.0001, t + 0.06);
    osc.connect(gain).connect(btAudio.destination);
    osc.start(t);
    osc.stop(t + 0.07);
  } catch (e) { /* audio unavailable */ }
}

function btPayloadAt(offset) {
  const b = btState.payload;
  const base = new Date(Date.UTC(b.year, b.month - 1, b.day, b.hour, b.minute, b.second || 0));
  const t = new Date(base.getTime() + Math.round(offset * 60) * 1000);
  return Object.assign({}, b, {
    year: t.getUTCFullYear(), month: t.getUTCMonth() + 1, day: t.getUTCDate(),
    hour: t.getUTCHours(), minute: t.getUTCMinutes(), second: t.getUTCSeconds()
  });
}

async function btPreview(offset) {
  const id = ++btState.previewId;
  const d1 = document.getElementById("bt-mini-d1"), d9 = document.getElementById("bt-mini-d9");
  if (!d1 || !d9) return;
  d1.classList.add("updating"); d9.classList.add("updating");
  try {
    const res = await fetch("/api/birth-chart", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify(btPayloadAt(offset))
    });
    const chart = await res.json();
    if (id !== btState.previewId) return;
    const render = currentChartStyle === "south" ? renderSouthIndianChart : renderNorthIndianChart;
    d1.innerHTML = render(chart.vargas.D1, chart.planets, { size: 230 });
    d9.innerHTML = render(chart.vargas.D9, chart.planets, { size: 230 });
  } catch (e) {
    d1.innerHTML = d9.innerHTML = `<div class="muted" style="padding:1rem;">Preview unavailable</div>`;
  } finally {
    d1.classList.remove("updating"); d9.classList.remove("updating");
  }
}

async function btSaveTime() {
  if (!currentProfileId) return;
  const p = Store.getProfile(currentProfileId);
  const t = btPayloadAt(btState.offset);
  if (!confirm(`Change ${p.name}'s birth time from ${btState.data.recorded_time} to ${btClock(btState.offset, true)}?`)) return;
  Store.saveProfile({
    id: p.id, timeAccuracy: "rectified",
    birth: Object.assign({}, p.birth, { year: t.year, month: t.month, day: t.day, hour: t.hour, minute: t.minute, second: t.second })
  });
  btState.data = null;
  await activateProfile(p.id);
}
