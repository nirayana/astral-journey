/**
 * Today view: personal daily pulse.
 * - Tara Bala / Chandra Bala verdict for the Moon at sunrise
 * - Hora sky-dial: daylight horas across the top half, night horas below,
 *   Rahu Kaal / Yamaganda / Gulika / Abhijit on the inner ring, a live "now" needle
 * - Day windows timeline, next-7-days strip, and a live cosmic odometer
 */

const WINDOW_META = {
  abhijit: { name: "Abhijit Muhurta", color: "#D9B45A", good: true, note: "The victorious midday window. Good for starting anything." },
  rahu_kaal: { name: "Rahu Kaal", color: "#C9776A", good: false, note: "Avoid launches, signatures and setting out on journeys." },
  yamaganda: { name: "Yamaganda", color: "#D9ABA0", good: false, note: "Unfavourable for new ventures." },
  gulika: { name: "Gulika Kaal", color: "#B9AFA4", good: false, note: "What begins now tends to repeat: fine for habits, avoid endings." }
};

let todayTimer = null;
let odometerTimer = null;

function renderTodayView(daily, kundli) {
  const container = document.getElementById("container-today");
  if (!container || !daily || !daily.today) return;
  container.innerHTML = `
    <div class="night today-hero" id="today-hero"></div>
    <div class="card windows-card"><div class="card-body" id="today-windows"></div></div>
    <div class="gap-top">
      <div class="card">
        <div class="card-header"><h3>Coming up</h3><a class="card-kicker" href="#alerts">Sky Alerts</a></div>
        <div class="card-body upcoming-list" id="today-upcoming"><div class="loading-line" style="padding:1rem;">Scanning ahead…</div></div>
      </div>
    </div>
    <div class="card gap-top">
      <div class="card-header"><h3>This week</h3><a class="card-kicker" href="#gooddays">Calendar ›</a></div>
      <div class="card-body" id="today-week"></div>
    </div>
    <p class="muted" style="font-size:0.8rem; margin-top:12px;">◷ Times for ${escapeHtml(((kundli && kundli.birth_input && kundli.birth_input.place) || "your birthplace").split(",")[0])} · Days run from sunrise to sunrise.</p>`;

  refreshTodayLive(daily, kundli);
  renderWeekStrip(daily);
  clearInterval(odometerTimer);
  renderUpcomingCard();

  clearInterval(todayTimer);
  todayTimer = setInterval(() => {
    if (!dailyIsCurrent(daily)) {
      fetchDaily();
      return;
    }
    refreshTodayLive(daily, kundli);
  }, 30000);

  return full => {
    if (daily.today.date !== full.today.date) renderWeekStrip(full);
    else renderNextGoldenDay(full);
    if (!dailyIsCurrent(daily)) refreshTodayLive(full, kundli);
    daily = full;
  };
}

/** The day runs to the next sunrise, and its reading changes when the Moon changes nakshatra. */
function dailyIsCurrent(daily, now = Date.now()) {
  const { now: made, next_sunrise, nakshatra_change: change } = daily.today;
  return now < next_sunrise.start && !(change && made < change.at && now >= change.at);
}

function refreshTodayLive(daily, kundli) {
  const hero = document.getElementById("today-hero");
  const win = document.getElementById("today-windows");
  if (hero) hero.innerHTML = renderTodayHero(daily, kundli);
  if (win) win.innerHTML = renderDayWindows(daily.today, kundli);
  bindTooltips(hero);
}

function currentHora(today, now) {
  return today.horas.find(h => now >= h.start && now < h.end) || today.horas[0];
}

function renderTodayHero(daily, kundli) {
  const t = daily.today;
  const tara = t.tara || {};
  const cb = t.chandra_bala || {};
  const level = LEVEL_META[t.level] || LEVEL_META[0];
  const date = parseISODate(t.date);
  const now = Date.now();
  const tz = daily.location ? daily.location.tz_offset : kundli && kundli.birth_input ? kundli.birth_input.tz_offset : 0;
  const civilDate = new Date(now + tz * 3600000).toISOString().slice(0, 10);
  const afterMidnight = Date.parse(civilDate + "T00:00:00Z") - Date.parse(t.date + "T00:00:00Z") === DAY_MS;
  const untilSunrise = afterMidnight && now < t.next_sunrise.start ? ` · until sunrise ${t.next_sunrise.start_label}` : "";
  const sunriseDay = (daily.calendar || []).find(d => d.date === t.date);
  const moonChanged = sunriseDay ? sunriseDay.nakshatra !== t.moon.nakshatra : t.nakshatra_change && t.now >= t.nakshatra_change.at;
  const place = (kundli && kundli.birth_input && kundli.birth_input.place) || "your birthplace";
  const pips = [0, 1, 2, 3].map(i => `<span class="pip ${i <= t.level ? "on" : ""}"></span>`).join("");

  return `
    <div>
      <div class="eyebrow today-date">${t.weekday} · ${fmtDate(date, { day: "numeric", month: "long", year: "numeric" })} · ${escapeHtml(place.split(",")[0])}${untilSunrise}</div>
      <h2 class="today-verdict">A <em>${escapeHtml(tara.name)}</em> day</h2>
      <div class="today-sub">Tara of ${escapeHtml(tara.english)} · the ${ordinal(tara.count)} star from your birth star</div>
      <p class="today-meaning">${escapeHtml(tara.meaning)}</p>
      <div class="chip-row">
        <span class="chip">${tara.quality === "bad" ? '<span class="no">✕</span>' : '<span class="ok">✓</span>'} Tara Bala · ${escapeHtml(tara.name)}</span>
        <span class="chip">${cb.good ? '<span class="ok">✓</span>' : '<span class="no">✕</span>'} Chandra Bala · Moon ${ordinal(cb.house)} from yours</span>
        <span class="chip">☽︎ Moon${moonChanged ? " now" : ""} in ${escapeHtml(t.moon.nakshatra)} · ${escapeHtml(t.moon.sign)}</span>
      </div>
      <div class="level-pips" title="Day score">${pips}<span style="margin-left:8px;">${level.name} day</span></div>
    </div>
    <div>${renderHoraDial(t, Date.now())}</div>`;
}

function renderHoraDial(today, now) {
  const S = 380, C = S / 2;
  const rise = today.sunrise.start, set = today.sunset.start, next = today.next_sunrise.start;
  const angleOf = ms => {
    if (ms <= set) return 180 + 180 * (ms - rise) / (set - rise);
    return 180 * (ms - set) / (next - set);
  };
  const cur = currentHora(today, now);
  let svg = `<svg class="hora-dial" viewBox="-46 0 ${S + 92} ${S}" role="img" aria-label="Planetary hours for today; current hora ${cur.ruler} until ${cur.end_label}">`;

  // Hora ring
  today.horas.forEach(h => {
    const a0 = angleOf(h.start), a1 = angleOf(h.end);
    const isCur = h === cur;
    const color = PLANET_COLORS_NIGHT[h.ruler];
    svg += `<path d="${arcPath(C, C, 134, 172, a0, a1)}" fill="${color}" fill-opacity="${isCur ? 0.95 : 0.3}"
              stroke="#131B16" stroke-width="2" data-tip="<strong>Hora of ${h.ruler}</strong><br>${h.start_label}–${h.end_label}<br><span class='tt-sub'>${h.quality}</span>"/>`;
    const [gx, gy] = polar(C, C, 153, (a0 + a1) / 2);
    svg += `<text x="${gx.toFixed(1)}" y="${gy.toFixed(1)}" text-anchor="middle" dominant-baseline="central" class="glyph"
              font-size="14" fill="${isCur ? "#FFFFFF" : "#CFCABB"}" pointer-events="none">${PLANET_GLYPHS[h.ruler]}</text>`;
  });

  // Inner windows ring
  svg += `<circle cx="${C}" cy="${C}" r="122" fill="none" stroke="rgba(239,235,223,0.08)" stroke-width="8"/>`;
  ["gulika", "yamaganda", "rahu_kaal", "abhijit"].forEach(key => {
    const w = today[key];
    if (!w || (key === "abhijit" && !w.observed)) return;
    const m = WINDOW_META[key];
    svg += `<path d="${arcPath(C, C, 118, 126, angleOf(w.start), angleOf(w.end))}" fill="${m.color}"
              data-tip="<strong>${m.name}</strong><br>${w.start_label}–${w.end_label}"/>`;
  });

  // Horizon
  svg += `<line x1="${C - 222}" y1="${C}" x2="${C + 222}" y2="${C}" stroke="rgba(239,235,223,0.22)" stroke-dasharray="2 4"/>`;
  svg += `<text x="${C - 178}" y="${C - 7}" fill="#EFEBDF" font-size="12" text-anchor="end">${today.sunrise.start_label}</text>`;
  svg += `<text x="${C - 178}" y="${C + 15}" fill="#A3AC9D" font-size="9" text-anchor="end" letter-spacing="1">SUNRISE</text>`;
  svg += `<text x="${C + 178}" y="${C - 7}" fill="#EFEBDF" font-size="12">${today.sunset.start_label}</text>`;
  svg += `<text x="${C + 178}" y="${C + 15}" fill="#A3AC9D" font-size="9" letter-spacing="1">SUNSET</text>`;
  svg += `<text x="${C}" y="10" fill="#A3AC9D" font-size="9" text-anchor="middle" letter-spacing="1">NOON</text>`;
  svg += `<text x="${C}" y="${S - 2}" fill="#A3AC9D" font-size="9" text-anchor="middle" letter-spacing="1">MIDNIGHT</text>`;

  // Needle
  if (now >= rise && now < next) {
    const a = angleOf(now);
    const [x0, y0] = polar(C, C, 104, a);
    const [x1, y1] = polar(C, C, 178, a);
    svg += `<line x1="${x0.toFixed(1)}" y1="${y0.toFixed(1)}" x2="${x1.toFixed(1)}" y2="${y1.toFixed(1)}" stroke="#E9D8A6" stroke-width="2" stroke-linecap="round"/>`;
    const still = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    svg += `<circle cx="${x1.toFixed(1)}" cy="${y1.toFixed(1)}" r="5" fill="#E9D8A6">${still ? "" : '<animate attributeName="r" values="4;7;4" dur="2.4s" repeatCount="indefinite"/>'}</circle>`;
  }

  // Centre
  svg += `<circle cx="${C}" cy="${C}" r="100" fill="#1A241E" stroke="rgba(239,235,223,0.08)"/>`;
  svg += `<text x="${C}" y="${C - 34}" text-anchor="middle" fill="#A3AC9D" font-size="10" letter-spacing="2">HORA OF</text>`;
  svg += `<text x="${C}" y="${C + 4}" text-anchor="middle" fill="#EFEBDF" font-size="34" font-family="Fraunces, Georgia, serif" font-weight="350">${cur.ruler}</text>`;
  svg += `<text x="${C}" y="${C + 28}" text-anchor="middle" fill="${PLANET_COLORS_NIGHT[cur.ruler]}" font-size="12" font-weight="600">until ${cur.end_label}</text>`;
  svg += `<text x="${C}" y="${C + 48}" text-anchor="middle" fill="#A3AC9D" font-size="10.5">${cur.quality}</text>`;
  svg += `</svg>`;
  return svg;
}

function renderDayWindows(today, kundli) {
  const now = Date.now();
  const rise = today.sunrise.start, set = today.sunset.start;
  const pct = ms => Math.min(100, Math.max(0, (ms - rise) / (set - rise) * 100));
  const tz = kundli && kundli.birth_input ? kundli.birth_input.tz_offset : null;
  const tzLabel = tz == null ? "" : `UTC${tz >= 0 ? "+" : "−"}${Math.floor(Math.abs(tz))}:${String(Math.round((Math.abs(tz) % 1) * 60)).padStart(2, "0")}`;

  const keys = ["abhijit", "rahu_kaal", "yamaganda", "gulika"].filter(k => today[k] && (k !== "abhijit" || today[k].observed));
  const segs = keys.map(k => {
    const w = today[k], m = WINDOW_META[k];
    return `<div class="day-track-seg" style="left:${pct(w.start)}%; width:${pct(w.end) - pct(w.start)}%; background:${m.color};"
              data-tip="<strong>${m.name}</strong><br>${w.start_label}–${w.end_label}"></div>`;
  }).join("");
  const nowMarker = now >= rise && now <= set ? `<div class="day-track-now" style="left:${pct(now)}%"></div>` : "";

  const rows = keys.map(k => {
    const w = today[k], m = WINDOW_META[k];
    let state = "", cls = "";
    if (now >= w.end) { state = "Passed"; cls = "is-past"; }
    else if (now >= w.start) { state = "Now"; cls = "is-now"; }
    else {
      const mins = Math.round((w.start - now) / 60000);
      state = mins >= 60 ? `in ${Math.floor(mins / 60)}h ${mins % 60}m` : `in ${mins}m`;
    }
    return { start: w.start, html: `
      <div class="window-item ${cls}">
        <span class="window-swatch" style="background:${m.color}"></span>
        <div>
          <div class="window-name">${m.name} ${m.good ? "✓" : ""}</div>
          <div class="window-time">${w.start_label} – ${w.end_label}</div>
          <div class="window-note">${m.note}</div>
        </div>
        <span class="window-state">${state}</span>
      </div>` };
  });
  const change = today.nakshatra_change;
  if (change && change.at > now) {
    rows.push({ start: change.at, html: `
      <div class="window-item">
        <div><div class="window-name">Moon enters ${escapeHtml(change.nakshatra)} · ${change.at_label} · ${escapeHtml(change.tara.name)}</div></div>
      </div>` });
  }
  const items = rows.sort((a, b) => a.start - b.start).map(r => r.html).join("");

  const nightNote = now > set ? `<p class="muted" style="font-size:0.85rem; margin-top:0.5rem;">The Sun has set. Night horas run until sunrise at ${today.next_sunrise.start_label}.</p>` : "";

  return `
    <div style="display:flex; justify-content:space-between; align-items:baseline; flex-wrap:wrap; gap:0.5rem;">
      <h3 style="font-size:1.3rem; color:var(--text-main);">Today's windows</h3>
      <span class="card-kicker">Times for ${escapeHtml(((kundli && kundli.birth_input && kundli.birth_input.place) || "").split(",")[0])} ${tzLabel}</span>
    </div>
    <div class="day-track">
      <div class="day-track-bar">${segs}</div>
      ${nowMarker}
    </div>
    <div class="day-track-labels"><span>☀︎ ${today.sunrise.start_label}</span><span>Midday</span><span>${today.sunset.start_label} ☾︎</span></div>
    ${nightNote}
    <div class="window-list">${items}</div>`;
}

function renderWeekStrip(daily) {
  const el = document.getElementById("today-week");
  if (!el) return;
  const days = (daily.calendar || []).slice(0, 7);
  const taraNames = (daily.taras || []).map(t => t.name);
  el.innerHTML = `
    <div class="week-strip">
      ${days.map((d, i) => {
        const dt = parseISODate(d.date);
        const lv = LEVEL_META[d.level];
        return `<div class="week-day ${i === 0 ? "is-today" : ""}" onclick="location.hash='#gooddays'" style="cursor:pointer" data-tip="<strong>${fmtDate(dt, { weekday: "long", day: "numeric", month: "short" })}</strong><br>${lv.name} · ${taraNames[d.tara - 1] || ""} Tara<br><span class='tt-sub'>Moon in ${d.nakshatra}</span>">
          <div>${WEEKDAYS_SHORT[d.weekday][0]}</div>
          <div class="wd-num">${dt.getDate()}</div>
          <div class="wd-bar" style="background:${lv.color}"></div>
        </div>`;
      }).join("")}
    </div>
    <p id="today-next-golden" class="muted" style="font-size:0.82rem; margin-top:0.85rem;" hidden>Next golden day · <strong style="color:var(--text-main)"></strong></p>`;
  bindTooltips(el);
  renderNextGoldenDay(daily);
}

function renderNextGoldenDay(daily) {
  const el = document.getElementById("today-next-golden");
  if (!el) return;
  const nextGolden = (daily.calendar || []).find((d, i) => i > 0 && d.level === 3);
  el.hidden = !nextGolden;
  if (nextGolden) {
    const date = fmtDate(parseISODate(nextGolden.date), { weekday: "long", day: "numeric", month: "short" });
    if (el.firstElementChild.textContent !== date) el.firstElementChild.textContent = date;
  }
}

/* ---------- Cosmic odometer ---------- */

const EARTH_KM_PER_SEC = 29.78;
const SIDEREAL_MONTH = 27.321661;
const SYNODIC_MONTH = 29.530589;
const SATURN_YEARS = 29.4571;
const PRECESSION_ARCSEC_YR = 50.29;

function renderOdometer(kundli) {
  const el = document.getElementById("today-odometer");
  if (!el || !kundli) return;
  const birth = birthDateOf(kundli);

  const nextSaturn = ((kundli.life_events && kundli.life_events.events) || [])
    .find(e => e.planet === "Saturn" && e.kind === "return" && parseISODate(e.date) > new Date());

  const tick = () => {
    const now = new Date();
    const secs = (now - birth) / 1000;
    const days = secs / 86400;
    const years = days / 365.2425;
    const drift = years * PRECESSION_ARCSEC_YR;
    const cells = [
      { num: fmtNumber(secs * EARTH_KM_PER_SEC), label: "km travelled around the Sun, +29.8 km every second" },
      { num: fmtNumber(Math.floor(days / SIDEREAL_MONTH)), label: `times the Moon has come back to ${escapeHtml(kundli.planets.Moon.nakshatra)}, your birth star` },
      { num: fmtNumber(Math.floor(days / SYNODIC_MONTH)), label: "full moons since you were born" },
      { num: fmtNumber(years / SATURN_YEARS, 2), label: `laps of the Sun by Saturn${nextSaturn ? `; your next Saturn return is in ${parseISODate(nextSaturn.date).getFullYear()}` : ""}` },
      { num: `${Math.floor(drift / 60)}′${String(Math.floor(drift % 60)).padStart(2, "0")}″`, label: "the equinox has slid against the stars since your birth (precession)" },
      { num: fmtNumber(Math.floor(days) + 1), label: "sunrises, counting the one you were born under" }
    ];
    el.innerHTML = `<div class="odometer">${cells.map(c => `<div class="odo-item"><div class="odo-num">${c.num}</div><div class="odo-label">${c.label}</div></div>`).join("")}</div>`;
  };
  tick();
  clearInterval(odometerTimer);
  odometerTimer = setInterval(() => {
    if (document.getElementById("view-today").classList.contains("active")) tick();
  }, 1000);
}
