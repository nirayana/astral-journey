/**
 * Good Days view: a year heatmap of personal day quality.
 * Level = Tara Bala (good 2 / Janma 1 / adverse 0) + Chandra Bala (1), capped at 3.
 * A dot marks birth-star days, when the Moon returns to your Janma nakshatra.
 */

let goodDaysSelected = null;

function renderGoodDaysView(daily) {
  const container = document.getElementById("container-gooddays");
  if (!container || !daily || !daily.calendar) return;
  const cal = daily.calendar;
  const taras = daily.taras || [];
  const today = cal[0];

  const nextGolden = cal.slice(1).find(d => d.level === 3);
  const golden30 = cal.slice(0, 30).filter(d => d.level === 3).length;
  const nextBirthStar = cal.slice(1).find(d => d.tara_count === 1);
  const daysUntil = d => Math.round((parseISODate(d.date) - parseISODate(today.date)) / DAY_MS);

  container.innerHTML = `
    <div class="stat-row">
      <div class="stat">
        <div class="stat-label">Today</div>
        <div class="stat-value">${LEVEL_META[today.level].name}</div>
        <div class="stat-sub">${escapeHtml(taras[today.tara - 1] ? taras[today.tara - 1].name : "")} Tara · Moon in ${escapeHtml(today.nakshatra)}</div>
      </div>
      <div class="stat">
        <div class="stat-label">Next golden day</div>
        <div class="stat-value">${nextGolden ? fmtDate(parseISODate(nextGolden.date), { weekday: "short", day: "numeric", month: "short" }) : "—"}</div>
        <div class="stat-sub">${nextGolden ? `in ${daysUntil(nextGolden)} day${daysUntil(nextGolden) === 1 ? "" : "s"}` : "none in range"}</div>
      </div>
      <div class="stat">
        <div class="stat-label">Golden days, next 30</div>
        <div class="stat-value">${golden30}</div>
        <div class="stat-sub">${cal.filter(d => d.level === 3).length} across the year</div>
      </div>
      <div class="stat">
        <div class="stat-label">Next birth-star day</div>
        <div class="stat-value">${nextBirthStar ? fmtDate(parseISODate(nextBirthStar.date), { weekday: "short", day: "numeric", month: "short" }) : "—"}</div>
        <div class="stat-sub">Moon returns to ${escapeHtml(nextBirthStar ? nextBirthStar.nakshatra : "")}: rest, reflect</div>
      </div>
    </div>

    <div class="card gap-top">
      <div class="heatmap-wrap" id="gd-heatmap"></div>
      <div class="card-body" style="padding-top:0;">
        <div class="legend">
          ${LEVEL_META.map(l => `<span class="legend-item"><span class="legend-swatch" style="background:${l.color}"></span>${l.name}</span>`).join("")}
          <span class="legend-item"><svg width="12" height="12"><circle cx="6" cy="6" r="3" fill="#20251F" stroke="#fff" stroke-width="1"/></svg>Birth-star day</span>
          <span class="legend-item" style="margin-left:auto;">Hover a day for detail · click to pin it</span>
        </div>
        <p class="muted" style="font-size:0.82rem; margin-top:0.8rem;">Days run from sunrise to sunrise.</p>
      </div>
    </div>

    <div class="gd-layout">
      <div class="card day-detail"><div class="card-body" id="gd-detail"></div></div>
      <div>
        <div class="card">
          <div class="card-header"><h3>The nine-star cycle</h3><span class="card-kicker">counted from ${escapeHtml(currentKundli ? currentKundli.planets.Moon.nakshatra : "your birth star")}</span></div>
          <div class="card-body">
            <p class="muted" style="font-size:0.88rem; margin-bottom:1rem;">The Moon moves through the 27 nakshatras in about 27 days. Counted from your birth star they fall into nine Taras that repeat three times. Five support you, three resist, and your own star is neutral.</p>
            <div class="tara-cycle">
              ${taras.map(t => `
                <div class="tara-cell ${t.quality} ${t.number === today.tara ? "today" : ""}" title="${escapeHtml(t.meaning)}">
                  <div class="n">${t.number}</div>
                  <div><div class="t">${escapeHtml(t.name)}</div><div class="n">${escapeHtml(t.english)}${t.number === today.tara ? " · today" : ""}</div></div>
                  <div class="q">${t.quality === "good" ? "✓ Supports" : t.quality === "bad" ? "✕ Resists" : "◐ Neutral"}</div>
                </div>`).join("")}
            </div>
          </div>
        </div>
        <div class="card gap-top">
          <div class="card-header"><h3>Golden days ahead</h3><button class="btn btn-outline btn-sm" onclick="downloadGoodDaysCalendar()">Add to calendar (.ics)</button></div>
          <div class="card-body">
            <div class="golden-list">
              ${cal.slice(0, 90).filter(d => d.level === 3).map(d =>
                `<button class="chip" style="cursor:pointer;" onclick="selectGoodDay('${d.date}')">${fmtDate(parseISODate(d.date), { weekday: "short", day: "numeric", month: "short" })}</button>`
              ).join("") || '<span class="muted">No golden days in the next 90 days.</span>'}
            </div>
          </div>
        </div>
      </div>
    </div>`;

  renderHeatmap(cal, taras);
  selectGoodDay(goodDaysSelected && cal.some(d => d.date === goodDaysSelected) ? goodDaysSelected : today.date);
}

function renderHeatmap(cal, taras) {
  const wrap = document.getElementById("gd-heatmap");
  if (!wrap) return;
  const cell = 13, gap = 3, step = cell + gap;
  const left = 30, top = 20;
  const startWd = cal[0].weekday;
  const cols = Math.ceil((cal.length + startWd) / 7);
  const W = left + cols * step, H = top + 7 * step;

  let svg = `<svg class="heatmap" viewBox="0 0 ${W} ${H}" width="100%" style="min-width:640px;" role="img" aria-label="Day quality heatmap for the next ${cal.length} days">`;
  [1, 3, 5].forEach(r => {
    svg += `<text x="0" y="${top + r * step + cell - 2}">${WEEKDAYS_SHORT[r]}</text>`;
  });

  const monthStarts = [];
  cal.forEach((d, i) => {
    const dt = parseISODate(d.date);
    if (i === 0 || dt.getDate() === 1) {
      const yr = dt.getMonth() === 0 || monthStarts.length === 0 ? ` ’${String(dt.getFullYear()).slice(2)}` : "";
      monthStarts.push({ col: Math.floor((i + startWd) / 7), label: MONTHS_SHORT[dt.getMonth()] + yr });
    }
  });
  if (monthStarts.length > 1 && monthStarts[1].col - monthStarts[0].col < 3) monthStarts.shift();
  monthStarts.forEach(m => { svg += `<text x="${left + m.col * step}" y="${top - 7}">${m.label}</text>`; });

  cal.forEach((d, i) => {
    const idx = i + startWd;
    const col = Math.floor(idx / 7), row = idx % 7;
    const x = left + col * step, y = top + row * step;
    const dt = parseISODate(d.date);
    const lv = LEVEL_META[d.level];
    const tara = taras[d.tara - 1] || {};
    const tip = `<strong>${fmtDate(dt, { weekday: "long", day: "numeric", month: "short", year: "numeric" })}</strong><br>` +
                `${lv.name} · ${tara.name || ""} Tara (${tara.english || ""})<br>` +
                `<span class='tt-sub'>Moon in ${d.nakshatra}, ${d.moon_sign} · ${d.tithi_name}</span>`;
    svg += `<rect class="day${i === 0 ? " is-today" : ""}" data-date="${d.date}" data-tip="${escapeHtml(tip)}" x="${x}" y="${y}" width="${cell}" height="${cell}" rx="3" fill="${lv.hex}"${i === 0 ? ' stroke="#20251F" stroke-width="1.5"' : ""}/>`;
    if (d.tara_count === 1) {
      svg += `<circle cx="${x + cell / 2}" cy="${y + cell / 2}" r="2.6" fill="#20251F" stroke="#fff" stroke-width="1" pointer-events="none"/>`;
    }
  });
  svg += `</svg>`;
  wrap.innerHTML = svg;

  bindTooltips(wrap);
  wrap.onclick = e => {
    const r = e.target.closest("rect.day");
    if (r) selectGoodDay(r.getAttribute("data-date"));
  };
}

function selectGoodDay(dateStr) {
  if (!dailyData) return;
  const d = dailyData.calendar.find(x => x.date === dateStr);
  if (!d) return;
  goodDaysSelected = dateStr;
  document.querySelectorAll("#gd-heatmap rect.day").forEach(r => r.classList.toggle("selected", r.getAttribute("data-date") === dateStr));

  const tara = dailyData.taras[d.tara - 1] || {};
  const lv = LEVEL_META[d.level];
  const dt = parseISODate(d.date);
  const el = document.getElementById("gd-detail");
  if (!el) return;
  el.innerHTML = `
    <div class="eyebrow">${d.date === dailyData.calendar[0].date ? "Today" : "Selected day"}</div>
    <div class="dd-date">${fmtDate(dt, { weekday: "long", day: "numeric", month: "long" })}</div>
    <div class="dd-level"><span class="legend-swatch" style="background:${lv.color}; width:14px; height:14px;"></span>${lv.name} day</div>
    <p class="muted" style="font-size:0.88rem; margin-bottom:1rem;">${lv.note}</p>
    <div class="dd-rows">
      <div class="dd-row">
        <div class="k">Tara Bala · ${ordinal(d.tara_count)} star from yours</div>
        <div class="v"><strong>${escapeHtml(tara.name)}</strong> (${escapeHtml(tara.english)}) ${tara.quality === "good" ? "✓" : tara.quality === "bad" ? "✕" : "◐"}</div>
        <div class="muted" style="font-size:0.85rem;">${escapeHtml(tara.meaning)}</div>
      </div>
      <div class="dd-row">
        <div class="k">Chandra Bala</div>
        <div class="v">Moon in the ${ordinal(d.chandra_house)} from your Moon ${d.chandra_good ? "✓ supportive" : "✕ not supportive"}</div>
        <div class="muted" style="font-size:0.85rem;">The 1st, 3rd, 6th, 7th, 10th and 11th are favourable.</div>
      </div>
      <div class="dd-row">
        <div class="k">Sky at sunrise</div>
        <div class="v">Moon in ${escapeHtml(d.nakshatra)}, ${escapeHtml(d.moon_sign)} · ${escapeHtml(d.tithi_name)}</div>
      </div>
      ${d.tara_count === 1 ? `<div class="dd-row"><div class="k">Birth-star day</div><div class="v">The Moon is back in your Janma nakshatra. Traditionally a day to rest and turn inward, not to launch.</div></div>` : ""}
    </div>`;
}

/** All-day calendar events for golden days and birth-star days in the loaded year. */
function downloadGoodDaysCalendar() {
  if (!dailyData) return;
  const taras = dailyData.taras || [];
  const ymd = d => d.replace(/-/g, "");
  const nextDay = d => {
    const dt = parseISODate(d);
    dt.setDate(dt.getDate() + 1);
    return `${dt.getFullYear()}${String(dt.getMonth() + 1).padStart(2, "0")}${String(dt.getDate()).padStart(2, "0")}`;
  };
  const stamp = new Date().toISOString().replace(/[-:]/g, "").replace(/\.\d+/, "");
  const esc = t => String(t).replace(/([,;\\])/g, "\\$1");
  const events = [];
  dailyData.calendar.forEach(d => {
    const tara = taras[d.tara - 1] || {};
    if (d.level === 3) {
      events.push(["golden", d.date, `✦ Golden day · ${tara.name} Tara`,
        `Tara Bala and Chandra Bala both align. Moon in ${d.nakshatra}, ${d.moon_sign}. ${tara.meaning || ""}`]);
    }
    if (d.tara_count === 1) {
      events.push(["birthstar", d.date, `☽ Birth-star day · Moon in ${d.nakshatra}`,
        "The Moon returns to your Janma nakshatra. Traditionally a day to rest and turn inward, not to launch."]);
    }
  });
  const lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Astral Journey//Good Days//EN", "CALSCALE:GREGORIAN",
                 "X-WR-CALNAME:Astral Journey · Good Days"];
  events.forEach(([kind, date, summary, desc]) => {
    lines.push("BEGIN:VEVENT", `UID:${ymd(date)}-${kind}@astral-journey`, `DTSTAMP:${stamp}`,
               `DTSTART;VALUE=DATE:${ymd(date)}`, `DTEND;VALUE=DATE:${nextDay(date)}`,
               `SUMMARY:${esc(summary)}`, `DESCRIPTION:${esc(desc)}`, "TRANSP:TRANSPARENT", "END:VEVENT");
  });
  lines.push("END:VCALENDAR");
  const blob = new Blob([lines.join("\r\n")], { type: "text/calendar;charset=utf-8" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = "astral-journey-good-days.ics";
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}
