/**
 * Hidden Signatures view.
 * Birth star in the real sky + name syllable, the tropical/sidereal zodiac shift,
 * birth lunar phase, Yogi/Avayogi, Lagna vs Arudha, Chara Karakas,
 * the Bhrigu Bindu destiny point and Vargottama planets.
 */

function planetTag(p, night) {
  const c = (night ? PLANET_COLORS_NIGHT : PLANET_COLORS)[p] || "#999";
  return `<span style="display:inline-flex; align-items:center; gap:6px;"><span class="planet-dot" style="background:${c}"></span>${escapeHtml(p)}</span>`;
}

/** The Mahadasha of a planet that is running now or comes next. */
function upcomingMahadasha(dashas, planet) {
  const now = new Date();
  const md = ((dashas && dashas.mahadashas) || []).find(m => m.lord === planet && parseDMY(m.end_date) > now);
  if (!md) return null;
  return { start: parseDMY(md.start_date), end: parseDMY(md.end_date), running: parseDMY(md.start_date) <= now };
}

function renderSignaturesView(data) {
  const el = document.getElementById("container-signatures");
  if (!el || !data) return;
  const sig = data.signatures;
  if (!sig) {
    el.innerHTML = `<div class="card"><div class="view-notice">Signatures are computed by the updated server engine. Restart the server with <code>python3 run.py</code> and reload.</div></div>`;
    return;
  }

  el.innerHTML = `
    <div class="bento">
      ${renderBirthStarCard(sig.birth_star)}
      ${renderZodiacShiftCard(sig.zodiac_shift, data)}
      ${renderMoonPhaseCard(sig.lunar_phase, data)}
      ${renderYogiCard(sig.yogi, data.dashas)}
      ${renderTwoSelvesCard(sig, data)}
      ${renderKarakasCard(sig.chara_karakas)}
      ${renderDestinyCard(sig.bhrigu_bindu, data.life_events)}
      ${renderVargottamaCard(sig.vargottama, data)}
    </div>`;
}

function renderBirthStarCard(star) {
  const syllables = star.pada_syllables.map((s, i) =>
    `<div class="syllable ${i + 1 === star.pada ? "on" : ""}">${escapeHtml(s)}<small>Pada ${i + 1}</small></div>`).join("");
  return `
    <div class="night span-6 birthstar">
      <div>
        <div class="eyebrow">Your birth star · Moon's nakshatra</div>
        <h2 class="birthstar-name">${escapeHtml(star.nakshatra)}</h2>
        <p class="birthstar-sky">It's a real place in the night sky: <b>${escapeHtml(star.stars)}</b>. The Moon was passing through it when you were born.</p>
        <div class="facts">
          <div class="fact"><div class="k">Presiding deity</div><div class="v">${escapeHtml(star.deity)}</div></div>
          <div class="fact"><div class="k">Symbol</div><div class="v">${escapeHtml(star.symbol)}</div></div>
          <div class="fact"><div class="k">Shakti</div><div class="v">${escapeHtml(star.shakti.charAt(0).toUpperCase() + star.shakti.slice(1))}</div></div>
          <div class="fact"><div class="k">Animal (yoni)</div><div class="v">${escapeHtml(star.animal)}</div></div>
          <div class="fact"><div class="k">Temperament (gana)</div><div class="v">${escapeHtml(star.gana)}</div></div>
          <div class="fact"><div class="k">Ruling planet</div><div class="v">${planetTag(star.lord, true)}</div></div>
        </div>
      </div>
      <div class="name-sound">
        <div class="eyebrow">The sound of your name</div>
        <div class="big">${escapeHtml(star.name_syllable)}</div>
        <p class="muted" style="font-size:0.9rem;">In the Namakshar tradition each quarter (pada) of a nakshatra carries a seed syllable. Names beginning with <b style="color:var(--gold-soft)">“${escapeHtml(star.name_syllable)}”</b> resonate with your Moon in ${escapeHtml(star.nakshatra)} pada ${star.pada}.</p>
        <div class="syllables">${syllables}</div>
      </div>
    </div>`;
}

function renderZodiacShiftCard(shift, data) {
  if (!shift || !shift.ayanamsa_value) {
    return `<div class="card span-4 sig-card"><div class="eyebrow">Zodiac shift</div><h3>Tropical chart selected</h3><p class="muted">Switch the ayanamsa to Lahiri to compare Western and Vedic signs.</p></div>`;
  }
  const b = shift.bodies;
  const sunMoved = b.Sun.changed;
  const headline = sunMoved
    ? `Western apps call you a ${b.Sun.tropical_sign}. The stars say ${b.Sun.sidereal_sign}.`
    : `Your Sun stays in ${b.Sun.sidereal_sign} in both zodiacs.`;
  const rows = ["Sun", "Moon", "Ascendant"].map(k => `
      <tr>
        <td>${k === "Ascendant" ? "Rising" : k}</td>
        <td>${escapeHtml(b[k].tropical_sign)} <span class="muted" style="font-size:0.78rem;">${escapeHtml(b[k].tropical_dms)}</span></td>
        <td class="${b[k].changed ? "changed" : ""}">${escapeHtml(b[k].sidereal_sign)} <span class="muted" style="font-size:0.78rem;">${escapeHtml(b[k].sidereal_dms)}</span></td>
      </tr>`).join("");

  return `
    <div class="card span-4 sig-card">
      <div class="eyebrow">The zodiac shift</div>
      <h3>${escapeHtml(headline)}</h3>
      <div class="shift-layout">
        <div>
          <p class="muted">Western astrology pins Aries to the spring equinox, and Vedic astrology pins it to the stars. Earth's axis wobbles, so the equinox slides back one degree every ${shift.years_per_degree} years. The two zodiacs last matched around ${shift.alignment_year} CE and are now ${escapeHtml(shift.ayanamsa_dms)} apart.</p>
          <table class="zodiac-shift-table">
            <thead><tr><th></th><th>Western</th><th>Vedic</th></tr></thead>
            <tbody>${rows}</tbody>
          </table>
        </div>
        ${renderShiftWheel(data, shift.ayanamsa_value)}
      </div>
    </div>`;
}

/** Two concentric zodiacs: outer tropical, inner sidereal rotated by the ayanamsa. */
function renderShiftWheel(data, ayanamsa) {
  const S = 240, C = S / 2;
  const sunTrop = (data.planets.Sun.longitude + ayanamsa) % 360;
  const ang = lonTrop => 180 - lonTrop;   // Aries at the left, zodiac runs counter-clockwise
  const sunTropSign = Math.floor(sunTrop / 30), sunSidSign = data.planets.Sun.sign_index;

  let svg = `<svg class="shift-visual" viewBox="0 0 ${S} ${S}" role="img" aria-label="Tropical and sidereal zodiac rings with the Sun's direction">`;
  for (let i = 0; i < 12; i++) {
    const tA = ang(i * 30), tB = ang(i * 30 + 30);
    svg += `<path d="${arcPath(C, C, 88, 114, tB, tA)}" fill="${i === sunTropSign ? "light-dark(#E9D8A6, #6B5828)" : "light-dark(#F4F1EA, #243028)"}" stroke="var(--bg-card)" stroke-width="1.5"/>`;
    const [tx, ty] = polar(C, C, 101, ang(i * 30 + 15));
    svg += `<text x="${tx.toFixed(1)}" y="${ty.toFixed(1)}" text-anchor="middle" dominant-baseline="central" class="glyph" font-size="11" fill="var(--text-muted)">${SIGN_GLYPHS[i]}</text>`;

    const sA = ang(i * 30 + ayanamsa), sB = ang(i * 30 + 30 + ayanamsa);
    svg += `<path d="${arcPath(C, C, 58, 84, sB, sA)}" fill="${i === sunSidSign ? "light-dark(#87A17D, #566C50)" : "light-dark(#E7E3D9, #2E3C31)"}" stroke="var(--bg-card)" stroke-width="1.5"/>`;
    const [sx, sy] = polar(C, C, 71, ang(i * 30 + 15 + ayanamsa));
    svg += `<text x="${sx.toFixed(1)}" y="${sy.toFixed(1)}" text-anchor="middle" dominant-baseline="central" class="glyph" font-size="11" fill="${i === sunSidSign ? "#FFFFFF" : "var(--text-muted)"}">${SIGN_GLYPHS[i]}</text>`;
  }
  const [x0, y0] = polar(C, C, 58, ang(sunTrop));
  const [x1, y1] = polar(C, C, 118, ang(sunTrop));
  svg += `<line x1="${x0.toFixed(1)}" y1="${y0.toFixed(1)}" x2="${x1.toFixed(1)}" y2="${y1.toFixed(1)}" stroke="#C8651F" stroke-width="2" stroke-linecap="round"/>`;
  svg += `<circle cx="${x1.toFixed(1)}" cy="${y1.toFixed(1)}" r="5" fill="#C8651F" stroke="#fff" stroke-width="1.5"/>`;
  svg += `<text x="${C}" y="${C - 4}" text-anchor="middle" font-size="9" fill="#686E63" letter-spacing="1">OUTER · WESTERN</text>`;
  svg += `<text x="${C}" y="${C + 9}" text-anchor="middle" font-size="9" fill="#3F5E39" letter-spacing="1">INNER · VEDIC</text>`;
  svg += `</svg>`;
  return svg;
}

function moonPhaseSvg(elongation, southern) {
  const r = 50, C = 60;
  const e = ((elongation % 360) + 360) % 360;
  const waxing = e < 180;
  const rx = Math.abs(Math.cos(e * Math.PI / 180)) * r;
  const limb = waxing ? `M${C},${C - r} A${r},${r} 0 0 1 ${C},${C + r}` : `M${C},${C - r} A${r},${r} 0 0 0 ${C},${C + r}`;
  const crescent = e < 90 || e > 270;
  const sweep = waxing ? (crescent ? 0 : 1) : (crescent ? 1 : 0);
  const term = `A${rx.toFixed(2)},${r} 0 0 ${sweep} ${C},${C - r} Z`;
  const flip = southern ? ` transform="translate(${2 * C},0) scale(-1,1)"` : "";
  return `
    <svg class="moon-art" viewBox="0 0 120 120" role="img" aria-label="Moon phase at birth">
      <defs><radialGradient id="moonlit" cx="40%" cy="35%" r="70%"><stop offset="0%" stop-color="#FBF6E6"/><stop offset="100%" stop-color="#E4D9B8"/></radialGradient></defs>
      <circle cx="${C}" cy="${C}" r="${r}" fill="#26332B"/>
      <path d="${limb} ${term}" fill="url(#moonlit)"${flip}/>
      <circle cx="${C}" cy="${C}" r="${r}" fill="none" stroke="rgba(239,235,223,0.25)"/>
    </svg>`;
}

function renderMoonPhaseCard(phase, data) {
  const southern = data.birth_input && data.birth_input.lat < 0;
  return `
    <div class="night span-2 sig-card">
      <div class="eyebrow">Moon phase at birth</div>
      <div class="moon-row">${moonPhaseSvg(phase.elongation, southern)}</div>
      <div>
        <h3 style="font-size:1.6rem;">${escapeHtml(phase.phase)}</h3>
        <div class="muted" style="font-size:0.82rem;">${Math.round(phase.illumination * 100)}% lit · ${phase.waxing ? "waxing" : "waning"} · ${phase.elongation.toFixed(0)}° from the Sun</div>
      </div>
      <p>${escapeHtml(phase.meaning)}</p>
      <p class="muted" style="font-size:0.78rem;">Dane Rudhyar's eight lunation types, from the Sun–Moon angle at birth.</p>
    </div>`;
}

function renderYogiCard(yogi, dashas) {
  const md = upcomingMahadasha(dashas, yogi.yogi.planet);
  const mdLine = md
    ? (md.running ? `You are in your Yogi's Mahadasha now, until ${md.end.getFullYear()}.`
                  : `Its Mahadasha runs ${md.start.getFullYear()}–${md.end.getFullYear()}, a long window when this luck is switched on.`)
    : "";
  const cell = (label, p, note, cls) => `
    <div class="yogi-cell ${cls || ""}">
      <div class="k">${label}</div>
      <div class="v">${planetTag(p.planet)}</div>
      <div class="s">${escapeHtml(p.sign || "")} · ${ordinal(p.house)} house</div>
      <div class="s">${note}</div>
    </div>`;
  return `
    <div class="card span-3 sig-card">
      <div class="eyebrow">Luck planet · Yogi</div>
      <h3>${escapeHtml(yogi.yogi.planet)} is your amplifier</h3>
      <p class="muted">Add the Sun's and Moon's longitudes plus 93°20′ and you get your Yogi point (${escapeHtml(yogi.yogi_point.sign)} ${escapeHtml(yogi.yogi_point.dms)}, ${escapeHtml(yogi.yogi_point.nakshatra)}). Its ruler brings prosperity when you work with it. ${mdLine}</p>
      <div class="yogi-grid">
        ${cell("Yogi", yogi.yogi, "Brings luck", "primary")}
        ${cell("Deputy", yogi.duplicate_yogi, "Supports it")}
        ${cell("Avayogi", yogi.avayogi, "Drains it")}
      </div>
    </div>`;
}

function renderTwoSelvesCard(sig, data) {
  const al = sig.arudha_lagna, ul = sig.upapada_lagna;
  const same = al.sign === data.ascendant.sign;
  return `
    <div class="card span-3 sig-card">
      <div class="eyebrow">The two selves · Arudha Lagna</div>
      <h3>${same ? "What people see is who you are" : `You are ${escapeHtml(data.ascendant.sign)}. The world sees ${escapeHtml(al.sign)}.`}</h3>
      <div class="two-selves">
        <div class="self-box"><div class="k">Who you are</div><div class="v">${SIGN_GLYPHS[data.ascendant.sign_index]} ${escapeHtml(data.ascendant.sign)}</div><div class="s">Lagna · 1st house</div></div>
        <div class="self-arrow">→</div>
        <div class="self-box"><div class="k">How you're seen</div><div class="v">${SIGN_GLYPHS[al.sign_index]} ${escapeHtml(al.sign)}</div><div class="s">Arudha · ${ordinal(al.house)} house</div></div>
      </div>
      <p class="muted">In Jaimini astrology the Arudha is the image the world builds of you: reputation, status, the “brand”. The gap between the two boxes is the gap between inner life and public persona. Your Upapada, the mirror of partnership, falls in <b style="color:var(--text-main)">${escapeHtml(ul.sign)}</b> (${ordinal(ul.house)} house).</p>
    </div>`;
}

function renderKarakasCard(karakas) {
  const cells = karakas.map(k => `
    <div class="karaka ${k.short === "AK" || k.short === "DK" ? "highlight" : ""}" title="${escapeHtml(k.role)}: ${escapeHtml(k.meaning)}">
      <div class="abbr">${k.short}</div>
      <div class="pl"><span class="planet-dot" style="background:${PLANET_COLORS[k.planet]}"></span>${escapeHtml(k.planet)}</div>
      <div class="dom">${escapeHtml(k.domain)}</div>
    </div>`).join("");
  const ak = karakas[0], dk = karakas[karakas.length - 1];
  return `
    <div class="card span-6 sig-card">
      <div class="eyebrow">Soul roles · Jaimini Chara Karakas</div>
      <h3>${escapeHtml(ak.planet)} leads your soul; ${escapeHtml(dk.planet)} is the partner you meet</h3>
      <p class="muted">Rank the seven planets by how far each has travelled through its sign. The furthest along becomes the Atmakaraka, the soul's king, and the least becomes the Darakaraka, the archetype of your spouse or closest partner. Everyone gets a different cast.</p>
      <div class="karaka-row">${cells}</div>
    </div>`;
}

function renderDestinyCard(bb, life) {
  const now = new Date();
  const destiny = ((life && life.events) || []).filter(e => e.kind === "destiny");
  const next = destiny.find(e => parseISODate(e.date) > now);
  const last = [...destiny].reverse().find(e => parseISODate(e.date) <= now);
  const evLine = e => `${escapeHtml(e.planet)} · ${fmtDate(parseISODate(e.date), { month: "short", year: "numeric" })} (age ${Math.floor(e.age)})`;
  return `
    <div class="card span-3 sig-card">
      <div class="eyebrow">Destiny point · Bhrigu Bindu</div>
      <h3>${escapeHtml(bb.sign)} ${escapeHtml(bb.dms)}, your ${ordinal(bb.house)} house</h3>
      <p class="muted">The exact midpoint between your Moon (the mind) and Rahu (karmic hunger), in ${escapeHtml(bb.nakshatra)}. Classical Nadi texts treat the moments when Jupiter or Saturn cross this degree as turning points.</p>
      <div class="dd-rows" style="margin-top:0.4rem;">
        ${next ? `<div class="dd-row"><div class="k">Next activation</div><div class="v">${evLine(next)}</div><div class="muted" style="font-size:0.82rem;">${escapeHtml(next.note)}</div></div>` : ""}
        ${last ? `<div class="dd-row"><div class="k">Last activation</div><div class="v">${evLine(last)}</div></div>` : ""}
      </div>
    </div>`;
}

function renderVargottamaCard(list, data) {
  const names = list.filter(n => n !== "Ascendant");
  const lagna = list.includes("Ascendant");
  const body = list.length
    ? `<div class="chip-row" style="margin:0.3rem 0 0.2rem;">${list.map(n => `<span class="chip">${n === "Ascendant" ? "Ascendant" : planetTag(n)}</span>`).join("")}</div>`
    : "";
  return `
    <div class="card span-3 sig-card">
      <div class="eyebrow">Vargottama · same inside and out</div>
      <h3>${list.length ? `${list.length} placement${list.length > 1 ? "s" : ""} hold${list.length > 1 ? "" : "s"} steady` : "No vargottama placements"}</h3>
      ${body}
      <p class="muted">A planet is vargottama when it sits in the same sign in your birth chart (D1) and your Navamsha (D9). What it promises on the surface it delivers at the root, so these are the steadiest voices in your chart.${lagna ? " Your Ascendant is vargottama too, which classically makes for a strong, self-consistent personality." : ""}</p>
    </div>`;
}
