/**
 * Life in Weeks: Tim Urban's 90-year grid, one row per year of age and one square
 * per week, coloured by Vimshottari Mahadasha. Planetary returns and destiny-point
 * crossings are marked on the week they happen; Sade Sati runs as a bracket.
 */

const LW_YEARS = 90;
const LW_COLS = 52;

function renderLifeWeeksView(data) {
  const el = document.getElementById("container-lifeweeks");
  if (!el || !data || !data.dashas) return;

  const birth = birthDateOf(data);
  birth.setHours(0, 0, 0, 0);
  const now = new Date();
  const life = data.life_events || { events: [], windows: [] };
  const inRange = d => d < addYears(birth, LW_YEARS);

  const mds = data.dashas.mahadashas.map(m => ({ lord: m.lord, start: parseDMY(m.start_date), end: parseDMY(m.end_date) }))
    .filter(m => m.start < addYears(birth, LW_YEARS));
  const current = dashaAt(data.dashas, now);
  const nextMd = mds.find(m => m.start > now);

  const weeksLived = Math.floor((now - birth) / (7 * DAY_MS));
  const weeksLeftMd = current ? Math.max(0, Math.ceil((current.mdEnd - now) / (7 * DAY_MS))) : 0;

  const events = life.events.filter(e => inRange(parseISODate(e.date)));
  const nextEventIdx = events.findIndex(e => parseISODate(e.date) > now);

  el.innerHTML = `
    <div class="lw-layout">
      <div class="card lw-grid-card" id="lw-grid"></div>
      <div class="lw-side">
        <div class="stat-row" style="grid-template-columns:1fr 1fr;">
          <div class="stat"><div class="stat-label">Weeks lived</div><div class="stat-value">${fmtNumber(weeksLived)}</div><div class="stat-sub">${Math.round(weeksLived / (LW_YEARS * LW_COLS) * 100)}% of ${LW_YEARS} years</div></div>
          <div class="stat"><div class="stat-label">Left in ${current ? escapeHtml(current.md) : "this"} era</div><div class="stat-value">${fmtNumber(weeksLeftMd)}</div><div class="stat-sub">weeks · ends ${current ? fmtDate(current.mdEnd, { month: "short", year: "numeric" }) : "—"}</div></div>
        </div>
        <div class="card">
          <div class="card-header"><h3>Chapters</h3><span class="card-kicker">hover to focus</span></div>
          <div class="card-body" style="padding:0.75rem;">
            <div class="lw-legend" id="lw-legend">
              ${mds.map(m => `
                <button data-md="${m.lord}" class="${current && current.md === m.lord ? "on" : ""}">
                  <span class="planet-dot" style="background:${PLANET_COLORS[m.lord]}; width:12px; height:12px;"></span>
                  <span>${m.lord}${current && current.md === m.lord ? ' <span class="tag">Now</span>' : ""}${nextMd && nextMd.lord === m.lord && nextMd.start.getTime() === m.start.getTime() ? ' <span class="muted" style="font-size:0.72rem;">next</span>' : ""}</span>
                  <span class="yrs">${m.start.getFullYear()}–${m.end.getFullYear()}</span>
                </button>`).join("")}
            </div>
          </div>
        </div>
        <div class="card">
          <div class="card-header"><h3>Milestones</h3><span class="card-kicker">from the ephemeris</span></div>
          <div class="card-body" style="padding-top:0.5rem; padding-bottom:0.5rem; max-height:560px; overflow-y:auto;">
            <div class="event-list">
              ${!data.life_events ? '<p class="muted" style="font-size:0.85rem; padding:0.5rem 0;">Milestones come from the updated server engine. Restart it with <code>python3 run.py</code>.</p>' : ""}
              ${events.map((e, i) => {
                const d = parseISODate(e.date);
                const cls = i === nextEventIdx ? "next" : d <= now ? "past" : "";
                return `<div class="event ${cls}">
                  <div class="age">${Math.floor(e.age)}<small>age</small></div>
                  <div>
                    <div class="t">${e.kind === "destiny" ? "◆" : "●"} ${escapeHtml(e.title)}${i === nextEventIdx ? ' <span class="tag">Next</span>' : ""}</div>
                    <div class="d">${fmtDate(d, { day: "numeric", month: "short", year: "numeric" })}${e.passes > 1 ? ` · ${e.passes} passes until ${fmtDate(parseISODate(e.end_date), { month: "short", year: "numeric" })}` : ""}</div>
                    ${i === nextEventIdx ? `<div class="n">${escapeHtml(e.note)}</div>` : ""}
                  </div>
                </div>`;
              }).join("")}
              ${(life.windows || []).filter(w => inRange(parseISODate(w.start))).map(w => {
                const s = parseISODate(w.start), e = parseISODate(w.end);
                const cls = e < now ? "past" : "";
                return `<div class="event ${cls}">
                  <div class="age">${Math.floor(w.age_start)}<small>to ${Math.floor(w.age_end)}</small></div>
                  <div>
                    <div class="t"><span style="display:inline-block; width:4px; height:14px; border-radius:2px; background:#C9776A;"></span> ${escapeHtml(w.title)}${s <= now && now <= e ? ' <span class="tag">Now</span>' : ""}</div>
                    <div class="d">${fmtDate(s, { month: "short", year: "numeric" })} – ${fmtDate(e, { month: "short", year: "numeric" })}</div>
                    <div class="n">Saturn crosses the 12th, 1st and 2nd from your Moon in ${escapeHtml(w.moon_sign)}: seven and a half years of pressure and maturing.</div>
                  </div>
                </div>`;
              }).join("")}
            </div>
          </div>
        </div>
      </div>
    </div>`;

  renderLifeGrid(data, birth, mds, events, life.windows || []);
}

function addYears(date, n) {
  const d = new Date(date);
  d.setFullYear(d.getFullYear() + n);
  return d;
}

/** Row/column of a date on the grid (row = completed years of age). */
function weekCellOf(birth, date) {
  let row = date.getFullYear() - birth.getFullYear();
  if (addYears(birth, row) > date) row -= 1;
  const col = Math.min(LW_COLS - 1, Math.floor((date - addYears(birth, row)) / (7 * DAY_MS)));
  return { row, col };
}

function renderLifeGrid(data, birth, mds, events, windows) {
  const wrap = document.getElementById("lw-grid");
  if (!wrap) return;
  const cell = 10, gap = 2, step = cell + gap;
  const left = 40, top = 22;
  const gridW = LW_COLS * step;
  const bracketX = left + gridW + 6;
  const labelX = bracketX + 14;
  const W = labelX + 104, H = top + LW_YEARS * step + 4;
  const now = new Date();
  const nowCell = weekCellOf(birth, now);

  const eventsByCell = {};
  events.forEach(e => {
    const c = weekCellOf(birth, parseISODate(e.date));
    (eventsByCell[`${c.row}:${c.col}`] = eventsByCell[`${c.row}:${c.col}`] || []).push(e);
  });

  let svg = `<svg class="lifegrid" id="lifegrid" viewBox="0 0 ${W} ${H}" width="100%" style="max-width:${W * 1.25}px; min-width:560px;" role="img" aria-label="Life in weeks, coloured by Mahadasha">`;
  [1, 13, 26, 39, 52].forEach(w => {
    svg += `<text x="${left + (w - 1) * step + cell / 2}" y="${top - 8}" text-anchor="middle">${w === 1 ? "Week 1" : w}</text>`;
  });

  let mdIdx = 0;
  for (let r = 0; r < LW_YEARS; r++) {
    const rowStart = addYears(birth, r);
    if (r === nowCell.row) {
      svg += `<text x="${left - 5}" y="${top + r * step + cell - 1}" text-anchor="end" class="now-label">now ▸</text>`;
    } else if (r % 5 === 0 && Math.abs(r - nowCell.row) > 1) {
      svg += `<text x="${left - 6}" y="${top + r * step + cell - 1}" text-anchor="end">${r}</text>`;
    }
    for (let c = 0; c < LW_COLS; c++) {
      const wkStart = new Date(rowStart.getTime() + c * 7 * DAY_MS);
      while (mdIdx < mds.length - 1 && wkStart >= mds[mdIdx].end) mdIdx++;
      const md = mds[mdIdx];
      const past = r < nowCell.row || (r === nowCell.row && c < nowCell.col);
      const isNow = r === nowCell.row && c === nowCell.col;
      const x = left + c * step, y = top + r * step;
      const key = `${r}:${c}`;
      svg += `<rect class="wk md-${md.lord}${isNow ? " now-cell" : ""}" data-tip="1" data-r="${r}" data-c="${c}" x="${x}" y="${y}" width="${cell}" height="${cell}" rx="2"
                fill="${PLANET_COLORS[md.lord]}" fill-opacity="${past || isNow ? 1 : 0.26}"${isNow ? ' stroke="#20251F" stroke-width="2"' : ""}/>`;
      if (eventsByCell[key]) {
        const destiny = eventsByCell[key].some(e => e.kind === "destiny");
        svg += destiny
          ? `<rect x="${x + cell / 2 - 2.6}" y="${y + cell / 2 - 2.6}" width="5.2" height="5.2" transform="rotate(45 ${x + cell / 2} ${y + cell / 2})" fill="#FFFFFF" stroke="#20251F" stroke-width="1.2" pointer-events="none"/>`
          : `<circle cx="${x + cell / 2}" cy="${y + cell / 2}" r="3" fill="#FFFFFF" stroke="#20251F" stroke-width="1.2" pointer-events="none"/>`;
      }
    }
  }

  // Sade Sati brackets
  windows.forEach(w => {
    const s = weekCellOf(birth, parseISODate(w.start));
    const e = weekCellOf(birth, parseISODate(w.end));
    if (s.row >= LW_YEARS) return;
    const y0 = top + s.row * step + (s.col / LW_COLS) * step;
    const y1 = top + Math.min(LW_YEARS, e.row + (e.col + 1) / LW_COLS) * step;
    svg += `<rect x="${bracketX}" y="${y0.toFixed(1)}" width="5" height="${(y1 - y0).toFixed(1)}" rx="2.5" fill="#C9776A"
              data-tip="<strong>${escapeHtml(w.title)}</strong><br>${fmtDate(parseISODate(w.start), { month: "short", year: "numeric" })} – ${fmtDate(parseISODate(w.end), { month: "short", year: "numeric" })}<br><span class='tt-sub'>Age ${Math.floor(w.age_start)}–${Math.floor(w.age_end)}</span>"/>`;
  });

  // Mahadasha direct labels
  let lastY = -100;
  mds.forEach(m => {
    const c = m.start <= birth ? { row: 0, col: 0 } : weekCellOf(birth, m.start);
    let y = top + c.row * step + cell - 1;
    if (y - lastY < 13) y = lastY + 13;
    lastY = y;
    const years = Math.round((m.end - m.start) / (365.2425 * DAY_MS) * 10) / 10;
    svg += `<circle cx="${labelX + 4}" cy="${y - 3.5}" r="3.5" fill="${PLANET_COLORS[m.lord]}"/>`;
    svg += `<text class="md-label" x="${labelX + 12}" y="${y}">${m.lord} <tspan font-weight="400" fill="#686E63">${years}y</tspan></text>`;
  });

  svg += `</svg>`;
  wrap.innerHTML = `
    ${svg}
    <div class="legend" style="margin-top:1rem; justify-content:center;">
      <span class="legend-item"><svg width="12" height="12"><rect x="1" y="1" width="10" height="10" rx="2" fill="#879" fill-opacity="1"/></svg>Lived</span>
      <span class="legend-item"><svg width="12" height="12"><rect x="1" y="1" width="10" height="10" rx="2" fill="#879" fill-opacity="0.26"/></svg>Ahead</span>
      <span class="legend-item"><svg width="12" height="12"><circle cx="6" cy="6" r="3.5" fill="#fff" stroke="#20251F" stroke-width="1.2"/></svg>Planet return</span>
      <span class="legend-item"><svg width="12" height="12"><rect x="3.4" y="3.4" width="5.2" height="5.2" transform="rotate(45 6 6)" fill="#fff" stroke="#20251F" stroke-width="1.2"/></svg>Destiny point</span>
      <span class="legend-item"><span style="display:inline-block; width:5px; height:12px; border-radius:2px; background:#C9776A;"></span>Sade Sati</span>
    </div>`;

  bindTooltips(wrap, el => {
    if (!el.hasAttribute("data-r")) return el.getAttribute("data-tip");
    const r = +el.getAttribute("data-r"), c = +el.getAttribute("data-c");
    const start = new Date(addYears(birth, r).getTime() + c * 7 * DAY_MS);
    const d = dashaAt(data.dashas, start);
    const evs = eventsByCell[`${r}:${c}`] || [];
    return `<strong>Age ${r} · week ${c + 1}</strong><br>${fmtDate(start, { day: "numeric", month: "short", year: "numeric" })}` +
           (d ? `<br>${d.md} Mahadasha${d.ad ? ` · ${d.ad} sub-period` : ""}` : "") +
           evs.map(e => `<br>${e.kind === "destiny" ? "◆" : "●"} ${escapeHtml(e.title)}`).join("");
  });

  const grid = document.getElementById("lifegrid");
  const legend = document.getElementById("lw-legend");
  if (legend && grid) {
    legend.addEventListener("mouseover", e => {
      const b = e.target.closest("button[data-md]");
      if (b) grid.setAttribute("data-focus", b.getAttribute("data-md"));
    });
    legend.addEventListener("mouseleave", () => grid.removeAttribute("data-focus"));
    legend.addEventListener("focusin", e => {
      const b = e.target.closest("button[data-md]");
      if (b) grid.setAttribute("data-focus", b.getAttribute("data-md"));
    });
    legend.addEventListener("focusout", () => grid.removeAttribute("data-focus"));
  }
}
