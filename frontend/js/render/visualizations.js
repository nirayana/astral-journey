/**
 * Blueprint and Dashas visuals, plus the planetary tone synthesiser.
 * 1. The Inner Council (Ascendant, Sun, Moon + Jaimini Atmakaraka)
 * 2. Elemental Geometry (4 elements x 3 modalities sign matrix + guna balance)
 * 3. The 4 Life Pillars (Purusharthas vs an even share of the 337 SAV points)
 * 4. The Lifepath Waveform (Vimshottari Mahadasha tape with "you are here")
 * 5. Planetary tones (Web Audio, Cousto cosmic-octave frequencies)
 */

// Web Audio API Ambient Planetary Chimes
let audioCtx = null;
let soundEnabled = true;

const PLANETARY_FREQUENCIES = {
  Sun: 126.22,      // Solar tone (B2)
  Moon: 210.42,     // Synodic lunar tone (G#3)
  Mars: 144.72,     // Action tone (D3)
  Mercury: 141.27,  // Intellectual tone (C#3)
  Jupiter: 183.58,  // Expansion tone (F#3)
  Venus: 221.23,    // Harmony & Beauty (A3)
  Saturn: 147.85,   // Discipline tone (D3)
  Rahu: 154.00,     // Cosmic north node
  Ketu: 138.00,     // Cosmic south node
  Ascendant: 136.10 // Earth Year / Ohm fundamental (C#3)
};

function toggleCelestialSound() {
  soundEnabled = !soundEnabled;
  const btn = document.getElementById("btn-sound-toggle");
  if (btn) {
    btn.classList.toggle("active", soundEnabled);
    btn.setAttribute("aria-pressed", String(soundEnabled));
    btn.title = soundEnabled ? "Planetary tones on" : "Planetary tones muted";
  }
}

function playCelestialTone(planetName) {
  if (!soundEnabled) return;
  try {
    const AudioContext = window.AudioContext || window.webkitAudioContext;
    if (!AudioContext) return;
    if (!audioCtx) audioCtx = new AudioContext();
    if (audioCtx.state === "suspended") {
      audioCtx.resume();
    }

    const freq = PLANETARY_FREQUENCIES[planetName] || 136.10;
    const now = audioCtx.currentTime;

    // Dual oscillator for rich, warm harmonic chime (fundamental + soft overtone)
    const osc1 = audioCtx.createOscillator();
    const osc2 = audioCtx.createOscillator();
    const gainNode = audioCtx.createGain();
    const filter = audioCtx.createBiquadFilter();

    osc1.type = "sine";
    osc1.frequency.setValueAtTime(freq, now);

    osc2.type = "sine";
    osc2.frequency.setValueAtTime(freq * 2.0, now); // 1st harmonic overtone

    // Lowpass filter to ensure soft, warm wellness acoustic
    filter.type = "lowpass";
    filter.frequency.setValueAtTime(600, now);

    // Exponential gentle bell envelope
    gainNode.gain.setValueAtTime(0.001, now);
    gainNode.gain.exponentialRampToValueAtTime(0.12, now + 0.06);
    gainNode.gain.exponentialRampToValueAtTime(0.0001, now + 1.2);

    osc1.connect(filter);
    osc2.connect(filter);
    filter.connect(gainNode);
    gainNode.connect(audioCtx.destination);

    osc1.start(now);
    osc2.start(now);
    osc1.stop(now + 1.25);
    osc2.stop(now + 1.25);
  } catch (e) {
    // Graceful fallback if audio is blocked by browser policy
  }
}

/**
 * 1. The Inner Council
 */
function renderInnerCouncil(data) {
  const asc = data.ascendant || {};
  const sun = (data.planets && data.planets.Sun) || {};
  const moon = (data.planets && data.planets.Moon) || {};
  const jaimini = data.jaimini_karakas || {};
  const ak = jaimini.atmakaraka || { planet: "Moon", sign: moon.sign || "-", dms: moon.dms || "", meaning: "", nakshatra: moon.nakshatra || "" };

  return `
    <div class="grid-4" style="gap: 1.5rem; margin-bottom: 3rem;">
      <!-- Ascendant -->
      <div class="card council-card" onclick="playCelestialTone('Ascendant')">
        <div class="card-body">
          <div class="council-badge">The Mask</div>
          <h3 class="council-title">${asc.sign || '-'}</h3>
          <div class="council-subtitle">Ascendant · ${asc.dms || ''}</div>
          <p class="council-body">Your physical embodiment, somatic presence, and the filter through which you project into the world.</p>
          <div class="council-footer">Lord: <strong>${asc.sign_lord || '-'}</strong> · ${asc.nakshatra || ''}</div>
        </div>
      </div>

      <!-- Sun -->
      <div class="card council-card" onclick="playCelestialTone('Sun')">
        <div class="card-body">
          <div class="council-badge" style="background: rgba(179,142,93,0.15); color: light-dark(#8F6932, #E2C27A);">The Core</div>
          <h3 class="council-title">${sun.sign || '-'}</h3>
          <div class="council-subtitle">Sun · ${sun.dms || ''}</div>
          <p class="council-body">Your vital soul fire, creative will, and the steady light that fuels your conscious purpose.</p>
          <div class="council-footer">House: <strong>${sun.house || '-'}th</strong> · ${sun.nakshatra || ''}</div>
        </div>
      </div>

      <!-- Moon -->
      <div class="card council-card" onclick="playCelestialTone('Moon')">
        <div class="card-body">
          <div class="council-badge" style="background: rgba(104,125,97,0.15); color: light-dark(#3F523B, #A9BCA1);">The Sanctuary</div>
          <h3 class="council-title">${moon.sign || '-'}</h3>
          <div class="council-subtitle">Moon · ${moon.dms || ''}</div>
          <p class="council-body">Your inner haven, emotional memory, and the instinctive rituals your nervous system needs to feel safe.</p>
          <div class="council-footer">House: <strong>${moon.house || '-'}th</strong> · ${moon.nakshatra || ''}</div>
        </div>
      </div>

      <!-- Atmakaraka -->
      <div class="card council-card" onclick="playCelestialTone('${ak.planet || 'Moon'}')" style="border: 1px solid var(--matcha);">
        <div class="card-body">
          <div class="council-badge" style="background: var(--matcha-dark); color: var(--on-accent);">Soul King (Atmakaraka)</div>
          <h3 class="council-title">${ak.planet || '-'}</h3>
          <div class="council-subtitle">${ak.sign || '-'} · ${ak.dms || ''}</div>
          <p class="council-body">${ak.meaning || "Your soul's primary karmic compass and evolutionary focus in this lifetime."}</p>
          <div class="council-footer">Highest Degree · <strong>${ak.nakshatra || ''}</strong></div>
        </div>
      </div>
    </div>
  `;
}

/**
 * 2. Elemental Geometry
 * The zodiac is a 4 x 3 grid: four elements x three modalities, one sign per cell.
 * Each body sits in its sign, so row totals are the element balance and column
 * totals the modality balance.
 */
const ELEMENT_ROWS = [
  { name: "Fire", tint: "light-dark(#F7E8E1, #4A3028)", note: "initiative, vision, heat" },
  { name: "Earth", tint: "light-dark(#F1EBDC, #453B22)", note: "form, patience, craft" },
  { name: "Air", tint: "light-dark(#E9EEF2, #2B3C49)", note: "ideas, exchange, connection" },
  { name: "Water", tint: "light-dark(#E2EDE8, #24433A)", note: "feeling, memory, intuition" }
];
const MODALITY_COLS = [
  { name: "Cardinal", key: "Cardinal", note: "You start things: energy goes into beginnings and leading." },
  { name: "Fixed", key: "Fixed", note: "You sustain: energy goes into holding a course and finishing." },
  { name: "Mutable", key: "Dual", note: "You adapt: energy goes into adjusting, learning and connecting." }
];
const GEOMETRY_BODIES = ["Ascendant", "Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"];

function renderElementalGeometry(elemData, data) {
  if (!elemData || !data) return '';
  const gunas = elemData.guna_percentages || {};
  const counts = elemData.elements || {};
  const modes = elemData.modalities || {};

  const bySign = Array.from({ length: 12 }, () => []);
  GEOMETRY_BODIES.forEach(name => {
    const body = name === "Ascendant" ? data.ascendant : data.planets[name];
    if (body) bySign[body.sign_index].push({ name, body });
  });

  const maxCount = Math.max(1, ...ELEMENT_ROWS.map(r => counts[r.name] || 0));
  const topMode = MODALITY_COLS.reduce((a, b) => ((modes[b.key] || 0) > (modes[a.key] || 0) ? b : a));

  const chip = ({ name, body }) => {
    const tip = `${name} in ${body.sign} ${body.dms || ""}`.replace(/"/g, "&quot;");
    if (name === "Ascendant") return `<span class="geo-chip asc" title="${tip}">Asc</span>`;
    return `<span class="geo-chip" title="${tip}"><span class="planet-dot" style="background:${PLANET_COLORS[name]}"></span><span class="nm">${name}</span></span>`;
  };

  let rows = "";
  ELEMENT_ROWS.forEach((row, e) => {
    const n = counts[row.name] || 0;
    const dominant = row.name === elemData.dominant_element;
    rows += `<div class="geo-row-head ${dominant ? "dominant" : ""}" style="--tint:${row.tint}">
        <div class="geo-el">${row.name}</div>
        <div class="geo-count">${n} of 10</div>
        <div class="geo-bar"><span style="width:${(n / maxCount) * 100}%"></span></div>
      </div>`;
    MODALITY_COLS.forEach((col, m) => {
      const sign = [...Array(12).keys()].find(i => i % 4 === e && i % 3 === m);
      const occupants = bySign[sign];
      rows += `<div class="geo-cell ${dominant ? "dominant" : ""} ${occupants.length ? "" : "empty"}" style="--tint:${row.tint}">
          <div class="geo-sign"><span class="glyph">${SIGN_GLYPHS[sign]}</span> ${SIGN_NAMES[sign]}</div>
          <div class="geo-chips">${occupants.map(chip).join("")}</div>
        </div>`;
    });
  });

  const foot = MODALITY_COLS.map(col => `<div class="geo-col-foot ${col === topMode ? "top" : ""}"><strong>${col.name}</strong> · ${modes[col.key] || 0}</div>`).join("");

  return `
    <div class="geo-layout">
      <div>
        <div class="geo-grid">
          <div></div>
          ${MODALITY_COLS.map(c => `<div class="geo-col-head">${c.name}</div>`).join("")}
          ${rows}
          <div></div>
          ${foot}
        </div>
        <p class="muted" style="font-size:0.8rem; margin-top:0.9rem;">Every sign is one element crossed with one modality. Your Ascendant and the nine grahas fall into these twelve cells.</p>
      </div>

      <div class="geo-story">
        <div class="eyebrow">Dominant nature</div>
        <h3 class="geo-title">${escapeHtml(elemData.dominant_element || "")}</h3>
        <p>${escapeHtml(elemData.dominant_insight || "")}</p>
        <div class="geo-mode-line"><strong>${topMode.name} leads.</strong> ${topMode.note}</div>

        <div class="geo-guna">
          <div class="geo-guna-head"><span>Ayurvedic guna balance</span><span>of the nine grahas</span></div>
          <div class="geo-guna-bar">
            <div style="width:${gunas.Sattva || 0}%; background:#87A17D;"></div>
            <div style="width:${gunas.Rajas || 0}%; background:#D9B45A;"></div>
            <div style="width:${gunas.Tamas || 0}%; background:#9A6A5F;"></div>
          </div>
          <div class="geo-guna-legend">
            <span><i style="background:#87A17D"></i>Sattva ${gunas.Sattva || 0}% <small>clarity</small></span>
            <span><i style="background:#D9B45A"></i>Rajas ${gunas.Rajas || 0}% <small>drive</small></span>
            <span><i style="background:#9A6A5F"></i>Tamas ${gunas.Tamas || 0}% <small>grounding</small></span>
          </div>
        </div>
      </div>
    </div>
  `;
}

/**
 * 3. The 4 Life Pillars (Purusharthas)
 * Each pillar is three houses of Sarvashtakavarga; an even split of 337 is 84.25,
 * so the story is the deviation from that line.
 */
const HOUSE_THEMES = {
  1: "self and vitality", 2: "wealth, family and speech", 3: "courage and initiative",
  4: "home and inner peace", 5: "creativity, children and joy", 6: "work, health and service",
  7: "partnership", 8: "transformation and shared resources", 9: "fortune, teachers and faith",
  10: "career and reputation", 11: "gains and networks", 12: "rest, retreat and letting go"
};

function renderPurusharthaGauges(pillars, ashtakavarga) {
  if (!pillars) return '';
  const pKeys = ["dharma", "artha", "kama", "moksha"];
  const even = (pillars.total_points || 337) / 4;
  const span = 12;
  const byHouse = {};
  (((ashtakavarga || {}).sarvashtakavarga || {}).by_house || []).forEach(h => { byHouse[h.house] = h; });

  const deviation = pKeys.map(k => {
    const p = pillars[k];
    if (!p) return "";
    const d = p.points - even;
    const w = Math.min(50, Math.abs(d) / span * 50);
    const good = d >= 0;
    return `<div class="dev-row">
        <div class="dev-name">${p.name}</div>
        <div class="dev-track">
          <div class="dev-mid"></div>
          <div class="dev-bar ${good ? "up" : "down"}" style="${good ? "left:50%" : `left:${50 - w}%`}; width:${w}%"></div>
        </div>
        <div class="dev-val">${good ? "+" : "−"}${Math.abs(d).toFixed(1)}</div>
      </div>`;
  }).join("");

  const cards = pKeys.map(k => {
    const p = pillars[k];
    if (!p) return "";
    const tone = p.status === "High Momentum" ? "up" : p.status === "Conscious Cultivation" ? "down" : "even";
    const houses = (p.houses || []).map(h => {
      const hh = byHouse[h];
      return `<span class="house-pt"><b>${ordinal(h)}</b> ${hh ? hh.points : "–"}</span>`;
    }).join("");
    const ranked = (p.houses || []).filter(h => byHouse[h]).sort((a, b) => byHouse[b].points - byHouse[a].points);
    let insight = p.insight || "";
    if (ranked.length === 3) {
      const hi = ranked[0], lo = ranked[2];
      insight = `Carried by the ${ordinal(hi)} house (${byHouse[hi].points}): ${HOUSE_THEMES[hi]}. ` +
        (byHouse[lo].points < 25 ? `Needs care in the ${ordinal(lo)} (${byHouse[lo].points}): ${HOUSE_THEMES[lo]}.`
                                 : `Lightest in the ${ordinal(lo)} (${byHouse[lo].points}): ${HOUSE_THEMES[lo]}.`);
    }
    return `
      <div class="card pillar-card">
        <div class="card-body">
          <div class="pillar-top">
            <h4>${p.name || ''}</h4>
            <span class="pillar-pts">${p.points}<small> pts</small></span>
          </div>
          <div class="pillar-title">${p.title || ''}</div>
          <span class="pillar-status ${tone}">${p.status || ''}</span>
          <p class="pillar-insight">${insight}</p>
          <div class="pillar-houses">${houses}</div>
        </div>
      </div>`;
  }).join("");

  return `
    <div class="card" style="margin-bottom:1.25rem;">
      <div class="card-body">
        <div class="dev-head"><span>Points above or below an even share (${even.toFixed(2)} each)</span><span>SAV total ${pillars.total_points || 337}</span></div>
        ${deviation}
      </div>
    </div>
    <div class="grid-4">${cards}</div>
  `;
}

/**
 * Strongest and weakest planets from the engine's composite strength index.
 */
function renderStrengthSection(strength) {
  if (!strength || !strength.ranking) {
    return `<div class="card"><div class="view-notice">Planet strength needs the updated server. Restart it with <code>python3 run.py</code>.</div></div>`;
  }
  const byName = Object.fromEntries(strength.ranking.map(r => [r.planet, r]));
  const tile = (kind, s) => {
    const r = byName[s.planet];
    return `<div class="strength-tile ${kind}">
      <div class="eyebrow">${kind === "strong" ? "Strongest planet" : "Weakest planet"}</div>
      <div class="strength-head">
        <span class="strength-glyph glyph" style="--pc:${PLANET_COLORS[s.planet]}">${PLANET_GLYPHS[s.planet]}</span>
        <div><h3>${s.planet}</h3><div class="muted">${escapeHtml(r.sign)} · house ${r.house}</div></div>
        <div class="strength-score">${Math.round(s.score)}<small>/100</small></div>
      </div>
      <p>${kind === "strong" ? "Carries" : "Asks for care around"} ${escapeHtml(s.themes)}.</p>
      <div class="chip-row">${s.why.map(w => `<span class="chip">${escapeHtml(w)}</span>`).join("")}</div>
    </div>`;
  };
  const rows = strength.ranking.map(r => `
    <details class="strength-row">
      <summary>
        <span class="sr-rank">${r.rank}</span>
        <span class="sr-name"><span class="planet-dot" style="background:${PLANET_COLORS[r.planet]}"></span>${r.planet}</span>
        <span class="sr-bar"><span style="width:${r.score}%"></span></span>
        <span class="sr-score">${Math.round(r.score)}</span>
      </summary>
      <div class="sr-parts">
        ${r.components.map(c => `<div class="sr-part ${c.points < 0 ? "neg" : ""}">
          <span class="sr-part-label">${escapeHtml(c.label)}</span>
          <span class="sr-part-bar">${c.weight ? `<span style="width:${c.value * 100}%"></span>` : ""}</span>
          <span class="sr-part-pts">${c.points > 0 ? "+" : ""}${c.points}${c.weight ? `<small>/${c.weight}</small>` : ""}</span>
          <span class="sr-part-note">${escapeHtml(c.note)}</span>
        </div>`).join("")}
      </div>
    </details>`).join("");
  return `
    <div class="strength-tiles">${tile("strong", strength.strongest)}${tile("weak", strength.weakest)}</div>
    <div class="card gap-top">
      <div class="card-header"><h3>All seven, ranked</h3><span class="card-kicker">open a planet to see why</span></div>
      <div class="card-body">
        ${rows}
        <p class="muted" style="font-size:0.8rem; margin-top:0.9rem;">${escapeHtml(strength.method)}</p>
      </div>
    </div>`;
}

const ASSISTANTS = [
  { key: "claude", label: "Claude", url: "https://claude.ai/new" },
  { key: "chatgpt", label: "ChatGPT", url: "https://chatgpt.com/" },
  { key: "perplexity", label: "Perplexity", url: "https://www.perplexity.ai/" },
];

// A self-contained prompt: works with the Astral Journey MCP tools connected, or on its own
function buildAssistantPrompt(data) {
  const b = data.birth_input;
  const pad = n => String(n).padStart(2, "0");
  const s = data.strength;
  const run = data.dashas.current_running;
  const p = data.planets;
  const line = x => `${x.planet} (${Math.round(x.score)}/100): ${x.why.join("; ")}`;
  const profile = typeof currentProfileId !== "undefined" && currentProfileId ? Store.getProfile(currentProfileId) : null;
  const accuracy = profile && profile.timeAccuracy;
  return [
    "I'd like a reading of my Vedic birth chart.",
    `Born ${b.year}-${pad(b.month)}-${pad(b.day)} at ${pad(b.hour)}:${pad(b.minute)} (UTC${b.tz_offset >= 0 ? "+" : ""}${b.tz_offset}) in ${b.place || "an unnamed place"} (${b.lat.toFixed(2)}, ${b.lon.toFixed(2)}).`,
    ...(accuracy === "approx" || accuracy === "unknown"
      ? [`My birth time is ${accuracy === "approx" ? "approximate" : "unknown"}, so flag anything that depends on the Ascendant or houses.`]
      : []),
    "",
    "If you have the Astral Journey tools (astral_*), use them for every position and date. Otherwise, here is what the Astral Journey engine calculated (Nirayana, JPL DE440s):",
    `- Ascendant ${data.ascendant.sign}; Moon ${p.Moon.sign} in ${p.Moon.nakshatra}; Sun ${p.Sun.sign}`,
    `- Strongest planet: ${line(s.strongest)}`,
    `- Weakest planet: ${line(s.weakest)}`,
    `- Running period: ${run.mahadasha} Mahadasha, ${run.antardasha} Antardasha (until ${run.ad_end})`,
    "",
    "Explain what my strongest and weakest planets suggest in practical terms, and how the current period plays into them. Describe tendencies rather than fixed fate, and don't suggest remedies, gemstones or rituals.",
  ].join("\n");
}

function renderAskAssistant(data) {
  if (!data.strength || !data.strength.strongest) return "";
  return `
    <div class="card gap-top ask-ai">
      <div class="card-header"><h3>Talk it through with your assistant</h3><span class="card-kicker">no remedies, just the reading</span></div>
      <div class="card-body">
        <p>Copy a prompt with your chart and these results, then paste it into the assistant you already use.
          Your birth details go to the clipboard, never into a link.</p>
        <div class="ask-ai-row">
          ${ASSISTANTS.map(a => `<button class="btn btn-outline btn-sm" onclick="askAssistant('${a.key}', this)">Copy &amp; open ${a.label}</button>`).join("")}
          <button class="btn-link" onclick="askAssistant(null, this)">Copy prompt only</button>
        </div>
        <p class="muted ask-ai-tip">Want live answers about dashas, transits and compatibility? Connect the Astral Journey
          MCP server (see <code>docs/MCP.md</code>) and your assistant can calculate them itself.</p>
      </div>
    </div>`;
}

async function copyText(text) {
  if (navigator.clipboard && window.isSecureContext) {
    try { await navigator.clipboard.writeText(text); return; }
    catch (_) { /* Try the legacy clipboard path. */ }
  }
  const active = document.activeElement;
  const area = Object.assign(document.createElement("textarea"), { value: text });
  area.style.position = "fixed";
  area.style.opacity = "0";
  area.setAttribute("readonly", "");
  area.setAttribute("aria-hidden", "true");
  document.body.appendChild(area);
  try {
    area.select();
    if (!document.execCommand("copy")) throw new Error("Clipboard unavailable");
  } finally {
    area.remove();
    if (active && active.isConnected) active.focus({ preventScroll: true });
  }
}

function showManualCopy(text) {
  const dialog = document.getElementById("copy-ai-dialog");
  const field = document.getElementById("copy-ai-manual");
  field.value = text;
  dialog.addEventListener("close", () => { field.value = ""; }, { once: true });
  if (!dialog.open) dialog.showModal();
  field.focus();
  field.select();
}

function askAssistant(key, button) {
  if (!currentKundli || !currentKundli.strength || !currentKundli.strength.strongest) return;
  if (button.dataset.copying === "true") return;
  const prompt = buildAssistantPrompt(currentKundli);
  const done = copyText(prompt);
  const target = ASSISTANTS.find(a => a.key === key);
  // Only the existing explicitly labelled "Copy & open" buttons open a new tab.
  // The generic Copy for AI button never navigates or sends data to an assistant.
  if (target) window.open(target.url, "_blank", "noopener");
  const label = button.textContent;
  button.dataset.copying = "true";
  const restore = () => {
    button.textContent = label;
    delete button.dataset.copying;
  };
  done.then(() => {
    button.textContent = target ? "Copied. Paste it in the chat" : "Copied";
    setTimeout(restore, 2600);
  }).catch(() => {
    restore();
    showManualCopy(prompt);
  });
}

/**
 * 4. The Lifepath Waveform (Visual Vimshottari Scrubber)
 */
function renderLifepathWaveform(dashas, birthInput) {
  if (!dashas || !dashas.mahadashas) return '';
  const mahadashas = dashas.mahadashas || [];
  const running = dashas.current_running || dashas.running || {};

  const majorLord = running.mahadasha || running.major_lord || (mahadashas.find(m => m.is_active) || {}).lord || 'Jupiter';
  const subLord = running.antardasha || running.sub_lord || '';
  const subEnd = running.ad_end || running.sub_end || '';
  const mdEnd = running.md_end || '';

  // Calculate current age
  const birthYear = (birthInput && birthInput.year) || 1989;
  const birthMonth = (birthInput && birthInput.month) || 12;
  const birthDay = (birthInput && birthInput.day) || 4;
  const birthDate = new Date(birthYear, birthMonth - 1, birthDay);
  const now = new Date();
  const ageYears = Math.max(0, (now - birthDate) / (1000 * 60 * 60 * 24 * 365.25));

  const totalCycleYears = 120;

  const majorThemes = {
    Sun: "vital sovereignty, conscious purpose, self-actualization, and creative authority",
    Moon: "emotional sanctuary, intuitive depth, home rituals, and somatic inner restoration",
    Mars: "focused courage, strategic breakthrough, establishing energetic sovereignty, and physical vitality",
    Mercury: "intellectual agility, commercial enterprise, high-velocity learning, and articulate expression",
    Jupiter: "philosophical expansion, spiritual wisdom, fortunate mentorship, and abundant long-range vision",
    Venus: "aesthetic discernment, harmonious relationships, artistic refinement, and conscious wealth",
    Saturn: "karmic maturity, structural perseverance, enduring mastery, and grounded discipline",
    Rahu: "unconventional breakthroughs, innovation, boundary dissolution, and amplified ambition",
    Ketu: "spiritual liberation, introspective insight, releasing outworn attachments, and transcendent mastery"
  };

  const subThemes = {
    Sun: "clarity, executive confidence, and conscious alignment",
    Moon: "nurturing emotional recalibration and intuitive receptivity",
    Mars: "decisive momentum, bold initiative, and boundary-setting",
    Mercury: "intellectual synthesis, sharp negotiations, and practical communication",
    Jupiter: "philosophical perspective, mentorship, and opportunistic growth",
    Venus: "relational balance, aesthetic refinement, and graceful partnership",
    Saturn: "structural grounding, enduring discipline, and karmic culmination",
    Rahu: "sudden expansion, unconventional insights, and boundary breakthroughs",
    Ketu: "intuitive release, deep spiritual reflection, and quiet mastery"
  };

  let timelineHtml = `
    <div class="card" style="margin-bottom: 2.5rem; overflow: hidden;">
      <div class="card-body" style="padding: 2.5rem;">
        <div style="display: flex; justify-content: space-between; align-items: baseline; margin-bottom: 1.5rem; flex-wrap: wrap; gap: 1rem;">
          <div>
            <h3 style="font-family: var(--font-serif); font-size: 1.75rem; color: var(--matcha-dark); margin-bottom: 0.25rem;">
              Lifepath Era: ${majorLord}${subLord ? ' — ' + subLord : ''}
            </h3>
            <p style="color: var(--text-muted); font-size: 0.95rem; margin: 0;">
              Current Age: <strong>${ageYears.toFixed(1)} years</strong>${subEnd ? ` · Active sub-cycle until ${subEnd}` : ''}
            </p>
          </div>
          <div class="badge badge-own" style="font-size: 0.85rem; padding: 0.5rem 1rem;">
            Cycle Phase: Major ${majorLord} Era
          </div>
        </div>

        <!-- Continuous Horizontal Lifepath Tape -->
        <div class="waveform-container" style="position: relative; margin: 2rem 0 3rem 0;">
          <div class="waveform-tape" style="display: flex; height: 36px; border-radius: 8px; overflow: hidden; background: light-dark(#E0DDD4, #2A352D); box-shadow: inset 0 2px 4px rgba(0,0,0,0.05);">
  `;

  // Shared planet identity colours (cosmos.js), so every view agrees
  const rulerColors = PLANET_COLORS;

  mahadashas.forEach(d => {
    const isCurrent = d.is_active || d.lord === majorLord;
    const color = rulerColors[d.lord] || "#687D61";
    const duration = parseFloat(d.duration_years || d.years || 0);
    const widthPct = Math.max(0.5, (duration / totalCycleYears) * 100).toFixed(2);

    timelineHtml += `
      <div class="waveform-segment ${isCurrent ? 'active-era' : ''}" 
           style="width: ${widthPct}%; background: ${color}; opacity: ${isCurrent ? '1' : '0.65'}; position: relative; cursor: pointer; transition: all 0.3s;"
           title="${d.lord} Mahadasha (${d.start_date || ''} - ${d.end_date || ''}) · ${duration} yrs"
           onclick="playCelestialTone('${d.lord}')">
        <span class="segment-label">${d.lord.substring(0, 3)}</span>
      </div>
    `;
  });

  const pinPct = Math.min(Math.max((ageYears / totalCycleYears) * 100, 0), 100).toFixed(1);

  timelineHtml += `
          </div>

          <!-- Active Marker Pin -->
          <div class="age-marker-pin" style="left: ${pinPct}%;">
            <div class="pulse-node"></div>
            <div class="pin-label">You: ${ageYears.toFixed(1)}y</div>
          </div>
        </div>

        <!-- Chapter Description Card -->
        <div style="background: var(--bg-secondary); padding: 1.5rem; border-radius: var(--radius-sm); border-left: 3px solid var(--matcha-dark);">
          <h4 style="font-family: var(--font-serif); font-size: 1.25rem; color: var(--matcha-dark); margin-bottom: 0.5rem;">
            Cosmic Season: The ${majorLord} Mahadasha
          </h4>
          <p style="margin: 0; color: var(--text-main); font-size: 0.95rem; line-height: 1.7;">
            Under the planetary stewardship of <strong>${majorLord}</strong>, life themes center on ${majorThemes[majorLord] || 'evolutionary growth and conscious maturation'}. ${subLord ? `The active sub-period of <strong>${subLord}</strong> directs focused momentum toward ${subThemes[subLord] || 'grounded calibration and focus'}${subEnd ? ` through ${subEnd}` : ''}.` : ''}
          </p>
        </div>
      </div>
    </div>
  `;

  return timelineHtml;
}
