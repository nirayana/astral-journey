/**
 * HTML builders for the data-heavy parts of the app: planetary positions,
 * Avakahada, Panchanga, Dasha accordion, Ashtakavarga, doshas & yogas,
 * Bhava Chalit, synastry results and current transits.
 */

function getDignityBadge(dignity) {
  if (!dignity) return "";
  const dLower = dignity.toLowerCase();
  let cls = "badge-neutral";
  if (dLower.includes("exalted")) cls = "badge-exalted";
  else if (dLower.includes("debilitated")) cls = "badge-debilitated";
  else if (dLower.includes("own")) cls = "badge-own";
  else if (dLower.includes("moolatrikona")) cls = "badge-moolatrikona";
  else if (dLower.includes("friend")) cls = "badge-friend";
  else if (dLower.includes("enemy")) cls = "badge-enemy";
  const short = dignity.replace(/\s*\(.*\)\s*$/, "");
  return `<span class="badge ${cls}" title="${dignity}">${short}</span>`;
}

function renderPlanetaryTable(planets, ascendant) {
  const dot = name => {
    const c = (typeof PLANET_COLORS !== "undefined" && PLANET_COLORS[name]) || "#B9B4A7";
    return `<span class="planet-dot" style="background:${c}"></span>`;
  };
  const row = (label, p, isAsc) => {
    let motion = "";
    if (!isAsc) {
      if (p.is_retrograde) motion += `<span class="badge badge-retro">Retro</span>`;
      if (p.is_combust) motion += ` <span class="badge badge-combust">Combust</span>`;
    }
    return `
      <tr${isAsc ? ' class="row-asc"' : ""}>
        <td class="nowrap"><span class="planet-cell">${isAsc ? '<span class="planet-dot" style="background:transparent; box-shadow:inset 0 0 0 1.5px var(--text-main)"></span>' : dot(label)}<strong>${label}</strong></span></td>
        <td class="nowrap">${p.sign}</td>
        <td class="nowrap num">${p.dms}</td>
        <td class="nowrap">${motion || '<span class="muted">Direct</span>'}</td>
        <td class="nowrap">${p.nakshatra} <span class="muted">· ${p.pada}</span></td>
        <td class="nowrap">${p.nakshatra_lord} <span class="muted">/ ${p.sub_lord}</span></td>
        <td class="nowrap num">${isAsc ? 1 : p.house}</td>
        <td class="nowrap">${isAsc ? "—" : getDignityBadge(p.dignity)}</td>
        <td class="nowrap muted" title="${isAsc ? "" : (p.avastha || "")}">${isAsc ? "—" : (p.avastha || "—").replace(/\s*\(.*\)\s*$/, "")}</td>
      </tr>`;
  };

  const order = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu", "Uranus", "Neptune", "Pluto"];
  return `
    <div class="table-responsive">
      <table class="vedic-table planet-table">
        <thead>
          <tr>
            <th>Body</th><th>Sign</th><th>Degree</th><th>Motion</th><th>Nakshatra · pada</th>
            <th>Star / sub lord</th><th>House</th><th>Dignity</th><th>Avastha</th>
          </tr>
        </thead>
        <tbody>
          ${row("Ascendant", ascendant, true)}
          ${order.filter(n => planets[n]).map(n => row(n, planets[n], false)).join("")}
        </tbody>
      </table>
    </div>
  `;
}

function renderAvakahadaCard(avakahada, ascendant, moon) {
  const items = [
    ["Ascendant", `${ascendant.sign} (${ascendant.sign_lord})`],
    ["Moon sign", `${moon.sign} (${moon.sign_lord})`],
    ["Nakshatra · pada", `${moon.nakshatra} · ${moon.pada}`],
    ["Nakshatra lord", moon.nakshatra_lord],
    ["Sub lord", moon.sub_lord],
    ["Varna", avakahada.varna],
    ["Vashya", avakahada.vashya],
    ["Yoni", avakahada.yoni],
    ["Gana", avakahada.gana],
    ["Nadi", avakahada.nadi],
    ["Paya", avakahada.paya],
    ["Lucky numbers", avakahada.lucky_numbers],
    ["Lucky days", avakahada.lucky_days],
    ["Friendly signs", avakahada.friendly_signs]
  ];
  return `
    <div class="card">
      <div class="card-header"><h3>Avakahada Chakra</h3><span class="card-kicker">from the Moon</span></div>
      <div class="card-body">
        <dl class="kv-grid">
          ${items.map(([k, v]) => `<div><dt>${k}</dt><dd>${v || "—"}</dd></div>`).join("")}
        </dl>
      </div>
    </div>
  `;
}

function renderPanchangCard(panchang) {
  const t = panchang.tithi || {};
  const y = panchang.yoga || {};
  const k = panchang.karana || {};
  const v = panchang.vaar || {};

  return `
    <div class="grid-2">
      <div class="card">
        <div class="card-header">
          <h3>Panchanga</h3>
        </div>
        <div class="card-body" style="padding:0;">
          <table class="vedic-table">
            <tbody>
              <tr><td><strong>Tithi</strong></td><td>${t.full_name || '-'} (${t.elapsed_percentage || 0}% elapsed)</td></tr>
              <tr><td><strong>Weekday</strong></td><td>${v.name || '-'} (${v.sanskrit || '-'}) - Lord: ${v.lord || '-'}</td></tr>
              <tr><td><strong>Yoga</strong></td><td>${y.name || '-'} (${y.elapsed_percentage || 0}% elapsed)</td></tr>
              <tr><td><strong>Karana</strong></td><td>${k.name || '-'}</td></tr>
              <tr><td><strong>Ishtakaal</strong></td><td>${panchang.ishtakaal || '-'}</td></tr>
            </tbody>
          </table>
        </div>
      </div>
      <div class="card">
        <div class="card-header">
          <h3>Solar Times</h3>
        </div>
        <div class="card-body" style="padding:0;">
          <table class="vedic-table">
            <tbody>
              <tr><td><strong>Sunrise</strong></td><td>${panchang.sunrise || '-'}</td></tr>
              <tr><td><strong>Sunset</strong></td><td>${panchang.sunset || '-'}</td></tr>
              <tr><td><strong>Day Duration</strong></td><td>${panchang.day_duration || '-'}</td></tr>
              <tr><td><strong>Standard</strong></td><td>Geocentric Refracted Sunrise</td></tr>
            </tbody>
          </table>
        </div>
      </div>
    </div>
  `;
}

function formatSpan(years) {
  const total = Math.round(Number(years) * 12);
  const y = Math.floor(total / 12), m = total % 12;
  return [y ? `${y}y` : "", m ? `${m}m` : ""].filter(Boolean).join(" ") || "<1m";
}

function renderDashaAccordion(dashas) {
  const cur = dashas.current_running || {};
  const dot = lord => `<span class="planet-dot" style="background:${(typeof PLANET_COLORS !== "undefined" && PLANET_COLORS[lord]) || "#999"}"></span>`;
  let html = `
    <div class="dasha-summary">
      <div>
        <span class="eyebrow">Balance at birth</span>
        <strong>${dashas.balance_at_birth}</strong>
      </div>
      ${cur.summary ? `
        <div class="dasha-running">
          <span class="badge" style="background:var(--matcha-dark); color:var(--on-accent);">Now · ${cur.summary}</span>
          <small>Mahadasha ends ${cur.md_end}</small>
        </div>` : ""}
    </div>
    <div class="dasha-list">
  `;

  dashas.mahadashas.forEach((md, idx) => {
    const rows = md.antardashas.map(ad => {
      const chips = ad.pratyantardashas.map(pd =>
        `<span class="pd-chip${pd.is_active ? " on" : ""}" title="${pd.start_date} → ${pd.end_date}">${pd.lord}</span>`).join("");
      return `
        <tr${ad.is_active ? ' class="ad-active"' : ""}>
          <td class="nowrap"><span class="planet-cell">${dot(ad.lord)}<strong>${ad.lord}</strong>${ad.is_active ? ' <span class="tag">Now</span>' : ""}</span></td>
          <td class="nowrap num">${formatSpan(ad.duration_years)}</td>
          <td class="nowrap num muted">${ad.start_date} → ${ad.end_date}</td>
          <td><div class="pd-chips">${chips}</div></td>
        </tr>`;
    }).join("");

    html += `
      <div class="dasha-accordion-item">
        <div class="dasha-header ${md.is_active ? "active-dasha" : ""}" onclick="toggleDashaBody(${idx})">
          <div class="dasha-title">
            ${dot(md.lord)}<strong>${md.lord}</strong>
            <span class="muted dasha-span">${formatSpan(md.duration_years)}</span>
            ${md.is_active ? '<span class="tag">Now</span>' : ""}
          </div>
          <div class="dasha-dates">
            <span>${md.start_date} → ${md.end_date}</span>
            <span id="dasha-arrow-${idx}" class="dasha-arrow">${md.is_active ? "▴" : "▾"}</span>
          </div>
        </div>
        <div class="dasha-body ${md.is_active ? "open" : ""}" id="dasha-body-${idx}" style="padding:0;">
          <table class="vedic-table planet-table">
            <thead><tr><th>Antardasha</th><th>Span</th><th>Dates</th><th>Pratyantardashas</th></tr></thead>
            <tbody>${rows}</tbody>
          </table>
        </div>
      </div>`;
  });

  html += `</div>`;
  return html;
}

function toggleDashaBody(idx) {
  const body = document.getElementById(`dasha-body-${idx}`);
  const arrow = document.getElementById(`dasha-arrow-${idx}`);
  if (body) {
    body.classList.toggle("open");
    if (arrow) {
      arrow.textContent = body.classList.contains("open") ? "▴" : "▾";
    }
  }
}

function renderAshtakavargaSection(ashtakavarga) {
  const sav = ashtakavarga.sarvashtakavarga || {};
  const byHouse = sav.by_house || [];
  const bav = ashtakavarga.bhinnashtakavarga || {};

  let html = `
    <div class="card" style="margin-bottom: 2rem;">
      <div class="card-header">
        <h3>Sarvashtakavarga (SAV)</h3>
        <span class="badge badge-own">Total Points: ${sav.total_points}</span>
      </div>
      <div class="card-body">
        <p style="font-size:0.85rem; color:var(--text-muted); margin-bottom:1.5rem;">
          Houses with 28+ points are strong, 25-27 are moderate, and below 25 require support.
        </p>
        <div class="sav-grid">
  `;

  byHouse.forEach(h => {
    const cls = h.points >= 28 ? "strong" : (h.points >= 25 ? "moderate" : "weak");
    html += `
      <div class="sav-box ${cls}">
        <div class="sav-sign">H${h.house} (${h.sign.substring(0, 3)})</div>
        <div class="sav-pts">${h.points}</div>
        <div style="font-size:0.65rem; text-transform:uppercase; letter-spacing:1px; color:var(--text-muted);">${h.strength}</div>
      </div>
    `;
  });

  html += `</div></div></div>`;

  html += `
    <div class="card">
      <div class="card-header">
        <h3>Bhinnashtakavarga (BAV)</h3>
        <div>
          <select id="bav-planet-select" class="form-control form-control-sm" onchange="updateBavDisplay()" aria-label="Planet for Bhinnashtakavarga">
            ${["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"].map(p =>
              `<option value="${p}">${p} BAV (${bav[p] ? bav[p].total_points : "–"} pts)</option>`).join("")}
          </select>
        </div>
      </div>
      <div class="card-body" id="bav-table-container" style="padding:0;">
        <!-- Injected dynamically via updateBavDisplay -->
      </div>
    </div>
  `;

  return html;
}

function renderDoshasAndYogas(mangal, sade, kaal, yogas, sadeSatiWindows) {
  let html = `<div class="grid-2" style="margin-bottom: 2rem;">`;

  const mBadge = mangal.severity === "None" ? "badge-exalted" : (mangal.is_cancelled ? "badge-friend" : "badge-debilitated");
  html += `
    <div class="card">
      <div class="card-header">
        <h3>Mangal Dosha</h3>
        <span class="badge ${mBadge}">${mangal.severity}</span>
      </div>
      <div class="card-body">
        <p style="font-size:0.95rem; margin-bottom:1rem; color:var(--text-main);"><strong>${mangal.summary}</strong></p>
        <ul style="font-size:0.85rem; color:var(--text-muted); padding-left:1.25rem; margin-bottom:1rem;">
          <li>From Lagna: House ${mangal.details.from_lagna_house} (${mangal.details.is_from_lagna ? 'Afflicted' : 'Clear'})</li>
          <li>From Moon: House ${mangal.details.from_moon_house} (${mangal.details.is_from_moon ? 'Afflicted' : 'Clear'})</li>
          <li>From Venus: House ${mangal.details.from_venus_house} (${mangal.details.is_from_venus ? 'Afflicted' : 'Clear'})</li>
        </ul>
        ${mangal.cancellations && mangal.cancellations.length > 0 ? `
          <div style="background:var(--bg-main); border:1px solid var(--border-light); border-radius:var(--radius-sm); padding:1rem;">
            <strong style="color:var(--matcha-dark); font-size:0.8rem; text-transform:uppercase; letter-spacing:1px;">Cancellations:</strong>
            <ul style="font-size:0.85rem; color:var(--text-muted); padding-left:1.2rem; margin-top:0.5rem;">
              ${mangal.cancellations.map(c => `<li>${c}</li>`).join('')}
            </ul>
          </div>
        ` : ''}
      </div>
    </div>
  `;

  const sBadge = sade.status === "Active" ? "badge-debilitated" : "badge-exalted";
  html += `
    <div class="card">
      <div class="card-header">
        <h3>Sade Sati</h3>
        <span class="badge ${sBadge}">${sade.status}</span>
      </div>
      <div class="card-body">
        <p style="font-size:0.9rem; margin-bottom:0.75rem;"><strong>Phase:</strong> ${sade.phase}</p>
        <p style="font-size:0.85rem; color:var(--text-muted); margin-bottom:1rem;">${sade.description}</p>
        <div style="font-size:0.8rem; color:var(--text-main); background:var(--bg-main); padding:0.75rem 1rem; border-radius:var(--radius-sm);">
          <span>Transit Saturn: <strong>${sade.transit_saturn_sign}</strong> | Natal Moon: <strong>${sade.natal_moon_sign}</strong> (House ${sade.relative_house})</span>
        </div>
        ${renderSadeSatiWindowLine(sadeSatiWindows)}
      </div>
    </div>
  `;

  html += `</div>`;

  html += `
    <div class="card" style="margin-bottom: 2rem;">
      <div class="card-header">
        <h3>Kaal Sarp Dosha</h3>
        <span class="badge ${kaal.has_dosha ? 'badge-debilitated' : (kaal.is_partial ? 'badge-own' : 'badge-exalted')}">${kaal.type}</span>
      </div>
      <div class="card-body">
        <p style="font-size:0.95rem;">${kaal.description}</p>
      </div>
    </div>

    <div class="card">
      <div class="card-header">
        <h3>Auspicious Yogas</h3>
        <span style="font-size:0.75rem; text-transform:uppercase; letter-spacing:1px; color:var(--text-muted);">${yogas.length} Formations</span>
      </div>
      <div class="card-body">
        <div class="grid-2">
  `;

  if (yogas.length === 0) {
    html += `<p style="color:var(--text-muted); font-size:0.9rem;">No major classic planetary formations detected.</p>`;
  } else {
    yogas.forEach(yg => {
      html += `
        <div style="border: 1px solid var(--border-light); background: var(--bg-main); border-radius: var(--radius-sm); padding: 1.25rem;">
          <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:0.75rem;">
            <strong style="color:var(--matcha-dark); font-family:var(--font-serif); font-size:1.1rem;">${yg.name}</strong>
            <span class="badge badge-exalted">${yg.nature}</span>
          </div>
          <p style="font-size:0.85rem; color:var(--text-muted); line-height:1.5;">${yg.description}</p>
          <div style="margin-top:0.75rem; font-size:0.75rem; text-transform:uppercase; letter-spacing:1px; color:var(--text-main);">
            <span>Planets: <strong>${yg.planet}</strong></span>
          </div>
        </div>
      `;
    });
  }

  html += `</div></div></div>`;
  return html;
}

/** "Now until X" or "Next: X – Y" from the lifetime Sade Sati scan. */
function renderSadeSatiWindowLine(windows) {
  if (!windows || !windows.length) return "";
  const today = new Date().toISOString().slice(0, 10);
  const fmt = iso => new Date(iso + "T00:00:00").toLocaleDateString(undefined, { month: "short", year: "numeric" });
  const current = windows.find(w => w.start <= today && today <= w.end);
  const next = windows.find(w => w.start > today);
  const line = current
    ? `Current window runs until <strong>${fmt(current.end)}</strong> (${current.title}).`
    : next ? `Next window: <strong>${fmt(next.start)} – ${fmt(next.end)}</strong>, from age ${Math.floor(next.age_start)}.` : "";
  return line ? `<p style="font-size:0.82rem; color:var(--text-muted); margin-top:0.75rem;">${line} <a href="#lifeweeks">See it on your life grid →</a></p>` : "";
}

function renderChalitTable(chalit) {
  const cusp = (sign, dms) => {
    const m = /(\d+)°\s*(\d+)'/.exec(dms || "");
    return `${(sign || "").slice(0, 3)} ${m ? `${+m[1]}°${m[2]}′` : dms}`;
  };
  const rows = chalit.bhavas.map(b => `
      <tr>
        <td class="nowrap"><strong>${b.house}</strong></td>
        <td class="nowrap num muted">${cusp(b.start_sign, b.start_dms)}</td>
        <td class="nowrap num"><strong>${cusp(b.mid_sign, b.mid_dms)}</strong></td>
        <td class="nowrap num muted">${cusp(b.end_sign, b.end_dms)}</td>
        <td>${b.planets.length ? b.planets.map(p => `<span class="chalit-pl">${p}</span>`).join(" ") : '<span class="muted">—</span>'}</td>
      </tr>`).join("");
  return `
    <div class="table-responsive">
      <table class="vedic-table planet-table">
        <thead><tr><th>Bhava</th><th>Starts</th><th>Midpoint</th><th>Ends</th><th>Planets</th></tr></thead>
        <tbody>${rows}</tbody>
      </table>
    </div>
  `;
}

const TARA_NAMES = ["Janma", "Sampat", "Vipat", "Kshema", "Pratyari", "Sadhaka", "Vadha", "Mitra", "Parama Mitra"];

function renderMatchingResults(data) {
  const m = data.matching || data || {};
  const koots = m.koots || [];
  const dynamics = m.dynamics || [];
  const max = m.max_score || 36;
  const pct = Math.max(0, Math.min(1, (m.total_score || 0) / max));
  const nameA = (data.names && data.names[0]) || "Person A";
  const nameB = (data.names && data.names[1]) || "Person B";

  // Score ring
  const R = 52, C = 2 * Math.PI * R;
  const ring = `
    <svg class="score-ring" viewBox="0 0 140 140" role="img" aria-label="${m.total_score} of ${max} points">
      <circle cx="70" cy="70" r="${R}" fill="none" stroke="var(--bg-secondary)" stroke-width="12"/>
      <circle cx="70" cy="70" r="${R}" fill="none" stroke="var(--matcha-dark)" stroke-width="12" stroke-linecap="round"
        stroke-dasharray="${(C * pct).toFixed(1)} ${C.toFixed(1)}" transform="rotate(-90 70 70)"/>
      <line x1="70" y1="10" x2="70" y2="26" stroke="#FFFFFF" stroke-width="3" transform="rotate(${18 / max * 360} 70 70)"><title>18-point threshold</title></line>
      <text x="70" y="70" text-anchor="middle" font-family="Fraunces, Georgia, serif" font-size="30" fill="var(--text-main)">${m.total_score}</text>
      <text x="70" y="90" text-anchor="middle" font-size="11" fill="var(--text-muted)">of ${max}</text>
    </svg>`;

  // Moon to moon: how many nakshatras apart, and the Tara each falls in for the other
  let moons = "";
  const a = data.boy_chart && data.boy_chart.planets && data.boy_chart.planets.Moon;
  const b = data.girl_chart && data.girl_chart.planets && data.girl_chart.planets.Moon;
  if (a && b) {
    const ab = (b.nakshatra_index - a.nakshatra_index + 27) % 27 + 1;
    const ba = (a.nakshatra_index - b.nakshatra_index + 27) % 27 + 1;
    const tara = n => TARA_NAMES[(n - 1) % 9];
    moons = `
      <div class="moon-pair">
        <div><span class="eyebrow">${escapeHtml(nameA)}'s Moon</span><strong>${a.nakshatra}</strong><small>${a.sign}</small></div>
        <div class="moon-link"><span>${ab === 1 ? "same star" : `${Math.min(ab, ba) - 1} star${Math.min(ab, ba) - 1 === 1 ? "" : "s"} apart`}</span></div>
        <div><span class="eyebrow">${escapeHtml(nameB)}'s Moon</span><strong>${b.nakshatra}</strong><small>${b.sign}</small></div>
      </div>
      <p class="muted" style="font-size:0.85rem; margin-top:0.6rem;">From ${escapeHtml(nameA)}'s star, ${escapeHtml(nameB)}'s Moon falls in the <b>${tara(ab)}</b> Tara; the other way round it is <b>${tara(ba)}</b>. This is the same nine-star cycle Good Days uses.</p>`;
  }

  const rows = koots.map(k => {
    const fill = k.max_points ? (k.obtained / k.max_points) * 100 : 0;
    const zero = k.obtained <= 0;
    return `
      <tr>
        <td class="nowrap"><strong>${k.name}</strong></td>
        <td class="koot-score">
          <div class="koot-track" style="width:${(k.max_points / 8) * 100}%"><div class="koot-fill${zero ? " zero" : ""}" style="width:${fill}%"></div></div>
          <span class="num">${k.obtained} / ${k.max_points}</span>
        </td>
        <td>${k.desc}</td>
      </tr>`;
  }).join("");

  return `
    <div class="card match-hero">
      ${ring}
      <div>
        <div class="eyebrow">Guna Milan · ${m.percentage || 0}%</div>
        <h3>${m.verdict || "Compatibility analysis"}</h3>
        <p class="muted">${m.recommendation || ""} The notch on the ring marks 18 points.</p>
        ${moons}
      </div>
    </div>

    ${renderBeyondTheScore(data.insights, nameA, nameB)}
    ${data.boy_chart && data.girl_chart ? `
      <div class="card gap-top syn-wheel-card">
        <div>${renderSynastryWheel(data.boy_chart, data.girl_chart)}</div>
        <div>
          <div class="eyebrow">Two skies, one wheel</div>
          <h3 style="font-size:1.5rem; color:var(--text-main); margin:0.3rem 0 0.6rem;">Where your planets meet</h3>
          <p class="muted">${escapeHtml(nameA)}'s planets sit on the inner ring and ${escapeHtml(nameB)}'s on the outer ring, against the same zodiac. Planets that share a sign across the two rings are where your lives touch most directly.</p>
          <div class="legend" style="margin-top:1rem;">
            <span class="legend-item"><span class="ring-key inner"></span>${escapeHtml(nameA)} (inner)</span>
            <span class="legend-item"><span class="ring-key outer"></span>${escapeHtml(nameB)} (outer)</span>
            <span class="legend-item"><span class="ring-key asc"></span>Ascendant</span>
          </div>
          ${renderSharedSigns(data.boy_chart, data.girl_chart, nameA, nameB)}
        </div>
      </div>` : ""}

    <div class="card gap-top">
      <div class="card-header"><h3>Ashtakoot breakdown</h3><span class="card-kicker">bar length = weight of each koot</span></div>
      <div class="card-body flush">
        <div class="table-responsive">
          <table class="vedic-table">
            <thead><tr><th>Koot</th><th style="width:34%">Score</th><th>Reading</th></tr></thead>
            <tbody>${rows}</tbody>
          </table>
        </div>
      </div>
    </div>

    ${dynamics.length ? `
      <h2 class="section-title">Relational dynamics</h2>
      <div class="grid-2">
        ${dynamics.map(d => `<div class="card"><div class="card-body" style="padding:1.75rem;"><h4 style="font-size:1.2rem; color:var(--text-main); margin-bottom:0.5rem;">${d.title}</h4><p style="line-height:1.65;">${d.body}</p></div></div>`).join("")}
      </div>` : ""}
  `;
}

const TONE_META = {
  supportive: { icon: "✓", label: "Supportive", cls: "tone-good" },
  mixed: { icon: "◐", label: "Mixed", cls: "tone-mixed" },
  caution: { icon: "!", label: "Worth watching", cls: "tone-watch" }
};

function renderBeyondTheScore(insights, nameA, nameB) {
  if (!insights || !insights.findings) return "";
  const c = insights.counts || {};
  const cards = insights.findings.map(f => {
    const t = TONE_META[f.tone] || TONE_META.mixed;
    return `<div class="finding ${t.cls}">
      <div class="finding-top"><span class="finding-area">${escapeHtml(f.area)}</span><span class="tone-chip ${t.cls}"><b>${t.icon}</b> ${t.label}</span></div>
      <div class="finding-title">${escapeHtml(f.title)}</div>
      <p>${escapeHtml(f.detail)}</p>
    </div>`;
  }).join("");
  return `
    <div class="card gap-top">
      <div class="card-header">
        <h3>Beyond the score</h3>
        <span class="card-kicker">${c.supportive || 0} supportive · ${c.mixed || 0} mixed · ${c.caution || 0} worth watching</span>
      </div>
      <div class="card-body">
        <p class="muted" style="margin-bottom:1rem;">Guna Milan compares only the two Moons. A Jyotishi also reads each partnership house, Venus, the Navamsha, Mars, and how the two charts point at each other. These notes read the whole of both charts.</p>
        <div class="findings">${cards}</div>
      </div>
    </div>`;
}

function renderSharedSigns(a, b, nameA, nameB) {
  const bodies = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"];
  const pts = chart => [["Ascendant", chart.ascendant.sign_index]].concat(bodies.map(p => [p, chart.planets[p].sign_index]));
  const pa = pts(a), pb = pts(b);
  const shared = [];
  pa.forEach(([na, sa]) => pb.forEach(([nb, sb]) => { if (sa === sb) shared.push({ na, nb, sign: sa }); }));
  const key = ["Ascendant", "Moon", "Venus", "Sun"];
  shared.sort((x, y) => (key.includes(y.na) + key.includes(y.nb)) - (key.includes(x.na) + key.includes(x.nb)));
  if (!shared.length) return `<p class="muted" style="margin-top:1rem; font-size:0.86rem;">No planets share a sign across the two charts.</p>`;
  return `<div class="shared-list">${shared.slice(0, 6).map(x =>
    `<div class="shared-row"><span class="glyph">${SIGN_GLYPHS[x.sign]}</span> ${escapeHtml(nameA)}'s <b>${x.na}</b> and ${escapeHtml(nameB)}'s <b>${x.nb}</b> in ${SIGN_NAMES[x.sign]}</div>`).join("")}</div>`;
}

function renderSynastryWheel(a, b) {
  const S = 360, C = S / 2;
  const ang = lon => 180 - lon;
  const bodies = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"];
  let svg = `<svg class="syn-wheel" viewBox="0 0 ${S} ${S}" role="img" aria-label="Both charts on one zodiac wheel">`;
  for (let i = 0; i < 12; i++) {
    svg += `<path d="${arcPath(C, C, 150, 172, ang(i * 30 + 30), ang(i * 30))}" fill="${i % 2 ? "var(--bg-secondary)" : "var(--bg-sunken)"}" stroke="var(--bg-card)" stroke-width="1.5"/>`;
    const [tx, ty] = polar(C, C, 161, ang(i * 30 + 15));
    svg += `<text x="${tx.toFixed(1)}" y="${ty.toFixed(1)}" text-anchor="middle" dominant-baseline="central" class="glyph" font-size="12" fill="var(--text-muted)">${SIGN_GLYPHS[i]}</text>`;
    const [x0, y0] = polar(C, C, 40, ang(i * 30)), [x1, y1] = polar(C, C, 150, ang(i * 30));
    svg += `<line x1="${x0.toFixed(1)}" y1="${y0.toFixed(1)}" x2="${x1.toFixed(1)}" y2="${y1.toFixed(1)}" stroke="var(--border-light)"/>`;
  }
  svg += `<circle cx="${C}" cy="${C}" r="100" fill="none" stroke="var(--border-light)" stroke-dasharray="3 3"/>`;
  const ring = (chart, r, person) => {
    const placed = [];
    let out = "";
    bodies.forEach(name => {
      const lon = chart.planets[name].longitude;
      let rr = r;
      placed.forEach(q => { if (Math.abs(((lon - q.lon + 540) % 360) - 180) < 8 && q.r === rr) rr -= 18; });
      placed.push({ lon, r: rr });
      const [x, y] = polar(C, C, rr, ang(lon));
      const p = chart.planets[name];
      const tip = `<strong>${person} · ${name}</strong><br>${p.sign} ${p.dms}`;
      out += `<g data-tip="${escapeHtml(tip)}"><circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="9.5" fill="${person === "A" ? "#FFFFFF" : "#20251F"}" stroke="${PLANET_COLORS[name]}" stroke-width="2"/>
        <text x="${x.toFixed(1)}" y="${y.toFixed(1)}" text-anchor="middle" dominant-baseline="central" class="glyph" font-size="11" fill="${person === "A" ? "#20251F" : "#FFFFFF"}" pointer-events="none">${PLANET_GLYPHS[name]}</text></g>`;
    });
    const [ax, ay] = polar(C, C, r + 14, ang(chart.ascendant.longitude));
    const [bx, by] = polar(C, C, 40, ang(chart.ascendant.longitude));
    out += `<line x1="${bx.toFixed(1)}" y1="${by.toFixed(1)}" x2="${ax.toFixed(1)}" y2="${ay.toFixed(1)}" stroke="${person === "A" ? "#B88A3E" : "#3F523B"}" stroke-width="1.5" stroke-dasharray="${person === "A" ? "0" : "4 3"}"/>`;
    return out;
  };
  svg += ring(a, 80, "A");
  svg += ring(b, 128, "B");
  svg += `<circle cx="${C}" cy="${C}" r="38" fill="var(--bg-card)" stroke="var(--border-light)"/>`;
  svg += `<text x="${C}" y="${C - 4}" text-anchor="middle" font-size="10" fill="var(--text-muted)" letter-spacing="1">INNER · A</text>`;
  svg += `<text x="${C}" y="${C + 10}" text-anchor="middle" font-size="10" fill="var(--text-muted)" letter-spacing="1">OUTER · B</text>`;
  svg += `</svg>`;
  return svg;
}

function renderCosmicWeather(weatherData) {
  const transits = (weatherData && weatherData.transits) ? weatherData.transits : {};
  const insights = (weatherData && weatherData.insights) ? weatherData.insights : [];
  const dot = name => `<span class="planet-dot" style="background:${(typeof PLANET_COLORS !== "undefined" && PLANET_COLORS[name]) || "#999"}"></span>`;

  const notes = insights.length
    ? insights.map(i => `<div class="transit-note">✧ ${i}</div>`).join("")
    : `<div class="transit-note muted">No major transit pressure on your natal Moon today.</div>`;

  const rows = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"].filter(p => transits[p]).map(p => {
    const t = transits[p];
    const rx = t.retrograde && p !== "Rahu" && p !== "Ketu" ? ' <span class="badge badge-retro">Retro</span>' : "";
    return `
      <tr>
        <td class="nowrap"><span class="planet-cell">${dot(p)}<strong>${p}</strong>${rx}</span></td>
        <td class="nowrap">${t.sign}</td>
        <td class="nowrap num muted">${t.dms}</td>
        <td class="nowrap num">${ordinal(t.house_from_moon)}</td>
        <td class="nowrap num">${ordinal(t.house_from_asc)}</td>
      </tr>`;
  }).join("");

  return `
    <div class="card">
      <div class="card-body" style="padding-bottom:0.5rem;">${notes}</div>
      <div class="table-responsive">
        <table class="vedic-table planet-table">
          <thead><tr><th>Planet</th><th>Sign now</th><th>Degree</th><th>From your Moon</th><th>From your Ascendant</th></tr></thead>
          <tbody>${rows}</tbody>
        </table>
      </div>
    </div>
  `;
}

function renderNarrativeSection(narrativeList) {
  if (!narrativeList || narrativeList.length === 0) return '';
  let html = `<div class="grid-2">`;
  
  narrativeList.forEach(n => {
    html += `<div class="card" style="border: 1px solid var(--border-light); background: var(--bg-card); box-shadow: 0 4px 15px rgba(0,0,0,0.03);">
      <div class="card-body" style="padding: 2.5rem;">
        <h3 style="font-family: var(--font-serif); font-size: 1.35rem; color: var(--matcha-dark); margin-bottom: 1rem;">${n.title}</h3>
        <p style="font-family: var(--font-sans); color: var(--text-main); line-height: 1.8; font-size: 1rem; margin: 0;">${n.body}</p>
      </div>
    </div>`;
  });
  
  html += `</div>`;
  return html;
}
