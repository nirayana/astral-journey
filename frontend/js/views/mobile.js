/**
 * Mobile-matched iOS/iPadOS 3.4 views & web reports:
 * - Chart Home (ChartHomeView.swift)
 * - Your chart, explained (ExplainedView.swift + ReferenceSplit)
 * - Charts · 16 Shodashavarga divisions + Compare-all-16 grid (ChartsView.swift)
 * - Strength: Shadbala + Bhava Bala + Inner Council + Elemental Geometry (BlueprintView.swift & HousesSection.swift)
 * - Birth panchang: Limbs, Avakahada, SAV bars, 4 Pillars, BAV heatmap (ChartsView.swift)
 * - Dashas: Active MD·AD·PD night card, 120-yr ChapterTape, three-level period tables, Milestones (DashasView.swift)
 * - Daily panchang: Date & City Almanac, Windows, Day/Night Choghadiya, 24 Horas, Lagna Timetable
 * - Transits · Gochar: Any-date sky Kundli + Moon/Ascendant Gochar table & personal insights
 * - Annual chart · Varshaphal: Exact solar return, Muntha house & Annual Kundli
 * - People & Full-screen ChartCanvas
 */

const VARGA_CODES = ["D1", "D2", "D3", "D4", "D7", "D9", "D10", "D12", "D16", "D20", "D24", "D27", "D30", "D40", "D45", "D60"];
const HOUSE_AREAS = ["Self", "Wealth", "Courage", "Home", "Creativity", "Work", "Partnership", "Change", "Fortune", "Career", "Gains", "Retreat"];
const SIGN_SHORT_2 = ["Ar", "Ta", "Ge", "Cn", "Le", "Vi", "Li", "Sc", "Sg", "Cp", "Aq", "Pi"];

const DEFAULT_PLANET_THEMES = {
  Sun: "vitality, authority, confidence and core direction",
  Moon: "mind, emotional rhythm, home and adaptability",
  Mars: "energy, courage, initiative and decisive effort",
  Mercury: "speech, analysis, learning and trade",
  Jupiter: "wisdom, teachers, children and wider meaning",
  Venus: "love, art, harmony, partnerships and comfort",
  Saturn: "discipline, endurance, craft and long responsibility",
  Rahu: "ambition, reach, appetite and unfamiliar ground",
  Ketu: "detachment, discernment, inward study and release"
};

let readingCache = null;
let readingForChart = null;
let chartHomeSelectedPlanet = null;
let chartHomeReference = "lagna";
let allChartsSelectedPlanet = null;
let allChartsCompareGrid = false;
let allChartsExpanded = false;
let referenceSelectedPlanet = null;
let referenceHighlightPlanets = [];
let strengthLens = "planets";
let openShadbalaPlanet = null;
let openBhavaHouse = null;
let allToolsExpanded = false;

// Almanac / Transits / Varshaphal state
let almanacState = { date: null, city: null, data: null, selectedPlanet: null };
let transitsState = { dateTime: null, data: null, selectedPlanet: null, reference: "moon", loading: false, error: "" };
let varshaState = { year: new Date().getFullYear(), city: null, varga: "D1", data: null, selectedPlanet: null };

function isSimpleDepth() {
  return Store.pref("depth", "detailed") === "simple";
}

function planetGlyphHtml(planet, size = 28) {
  const bg = PLANET_COLORS[planet] || (planet === "Ascendant" ? "var(--matcha)" : "#687D61");
  const glyph = planet === "Ascendant" ? "As" : (PLANET_GLYPHS[planet] || planet.slice(0, 2));
  const fs = planet === "Ascendant" ? Math.round(size * 0.42) : Math.round(size * 0.52);
  return `<span class="planet-glyph-circle" style="width:${size}px;height:${size}px;background:${bg};font-size:${fs}px;${planet === "Ascendant" ? "color:var(--on-accent);" : ""}" aria-hidden="true">${glyph}</span>`;
}

function strengthFromMinimum(ratio) {
  const pct = Math.round(ratio * 100) - 100;
  if (pct === 0) return "right at its minimum";
  return `${Math.abs(pct)}% ${pct > 0 ? "above" : "below"} its minimum`;
}

function prettyDMY(dmy) {
  const d = parseDMY(dmy);
  return d ? fmtDate(d, { day: "numeric", month: "short", year: "numeric" }) : (dmy || "—");
}

function planetThemeText(planet) {
  if (readingCache && readingCache.planet_themes && readingCache.planet_themes[planet]) {
    return readingCache.planet_themes[planet];
  }
  return DEFAULT_PLANET_THEMES[planet] || "its classical significations";
}

function toolSvg(key) {
  const icons = {
    explained: '<svg viewBox="0 0 24 24"><path d="M6 8h12M6 12h12M6 16h8"/></svg>',
    strength: '<svg viewBox="0 0 24 24"><path d="M5 19V10M12 19V5M19 19v-7"/></svg>',
    charts: '<svg viewBox="0 0 24 24"><rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/></svg>',
    panchang: '<svg viewBox="0 0 24 24"><rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 10h18M9 4v16"/></svg>',
    dashas: '<svg viewBox="0 0 24 24"><path d="M3 12h4l3-7 4 14 3-7h4"/></svg>',
    birthtime: '<svg viewBox="0 0 24 24"><circle cx="12" cy="13" r="8"/><path d="M12 9v4l2.5 2.5M9 2h6"/></svg>',
    synastry: '<svg viewBox="0 0 24 24"><circle cx="9" cy="12" r="5.5"/><circle cx="15" cy="12" r="5.5"/></svg>',
    almanac: '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4"/></svg>',
    transits: '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="8.5"/><circle cx="12" cy="12" r="3"/></svg>',
    varshaphal: '<svg viewBox="0 0 24 24"><path d="M12 3a9 9 0 1 0 9 9"/><path d="M12 7v5l3 3"/><path d="M18 3v4h4"/></svg>',
    more: '<svg viewBox="0 0 24 24"><rect x="4" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1.5"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1.5"/></svg>'
  };
  return icons[key] || icons.charts;
}

/** Fetch /api/reading once per chart (includes reading, shadbala and houses). */
let readingReqId = 0;
async function ensureReadingData(kundli) {
  if (!kundli) return null;
  if (readingForChart === kundli && readingCache) return readingCache;
  if (pendingReading?.chart === kundli) return pendingReading.promise;
  const promise = fetchReading(kundli);
  pendingReading = {chart:kundli, promise};
  try { return await promise; }
  finally { if (pendingReading?.promise === promise) pendingReading = null; }
}

let pendingReading;
async function fetchReading(kundli) {
  const req = ++readingReqId;
  const profile = currentProfileId ? Store.getProfile(currentProfileId) : null;
  const payload = Object.assign({}, kundli.birth_input, {
    time_accuracy: (profile && profile.timeAccuracy) || "exact",
    today: civilDateAt(kundli.birth_input)
  });
  try {
    // Do not reuse a pre-Rahu-convention reading from browser storage on the day of this release.
    const currentAspectConvention = data => data?.glossary?.some(term =>
      term.term === "Aspect (drishti)" && term.meaning.includes("Ketu aspects are not assigned"));
    const res = await Store.post("/api/reading", payload, currentProfileId, kundli.birth_input, currentAspectConvention);
    if (!res.ok) throw new Error("Reading endpoint failed");
    const data = await res.json();
    if (req !== readingReqId || kundli !== currentKundli) return null;
    readingCache = data;
    readingForChart = kundli;
    // Refresh Chart Home's strongest-planet subtitle if Chart Home is rendered
    if (!document.activeElement?.closest("#chart-home-diagram")) renderChartHomeView(kundli);
    return data;
  } catch (e) {
    console.error(e);
    return null;
  }
}

/* ==========================================================================
    Interactive Chart Card Helper (North/South + Tap-Planet Colored Drishti)
   ========================================================================== */

function renderInteractiveChartBlock({ containerId, varga, rawPlanets, selectedPlanet, highlightPlanets, showHeader = true, showSubtitle = true, headerRightHtml = "", headerBelowHtml = "" }) {
  const fn = currentChartStyle === "south" ? renderSouthIndianChart : renderNorthIndianChart;
  const svg = fn(varga, rawPlanets || {}, {
    size: 420,
    selectedPlanet: selectedPlanet || null,
    highlightPlanets: highlightPlanets || null
  });
  const focusHtml = formatDrishtiFocusHtml(varga, selectedPlanet, rawPlanets);
  return `
    <div class="card chart-diagram-card" id="${containerId}">
      ${showHeader ? `
        <div class="chart-card-top">
          <div>
            <h3 style="white-space:nowrap;">${escapeHtml(varga.code || "D1")} · ${escapeHtml(varga.title || "Rashi")}</h3>
            ${showSubtitle && varga.description ? `<div class="muted" style="font-size:0.78rem;">${escapeHtml(varga.description)}</div>` : ""}
          </div>
          <div class="chart-card-actions">${headerRightHtml}</div>
        </div>` : ""}
      ${headerBelowHtml}
      <div class="chart-svg-stage" data-interactive-svg="true">${svg}</div>
      <div class="chart-focus-caption" aria-live="polite">${focusHtml}</div>
    </div>`;
}

function bindInteractiveChartClicks(rootEl, getCurrentPlanet, onSelectPlanet) {
  if (!rootEl) return;
  const stage = rootEl.querySelector("[data-interactive-svg]");
  if (!stage) return;
  stage.querySelector("svg")?.setAttribute("role","group");
  for (const label of stage.querySelectorAll(".chart-planet-label")) {
    label.setAttribute("role","button");
    label.setAttribute("tabindex","0");
    label.setAttribute("aria-label",label.dataset.body + " aspects");
    label.setAttribute("aria-pressed",getCurrentPlanet() === label.dataset.body);
  }
  stage.onkeydown = event => {
    if (!["Enter"," "].includes(event.key) || !event.target.dataset.body) return;
    event.preventDefault();
    const name = event.target.dataset.body;
    const id = stage.parentElement.id;
    stage.onclick(event);
    document.getElementById(id)?.querySelector(`.chart-planet-label[data-body="${name}"]`)?.focus({preventScroll:true});
  };
  stage.onclick = (e) => {
    const target = e.target.closest("[data-body]");
    const clicked = target ? target.getAttribute("data-body") : null;
    if (!clicked) {
      if (getCurrentPlanet()) onSelectPlanet(null);
      return;
    }
    if (clicked === "Ascendant") {
      onSelectPlanet(getCurrentPlanet() === "Ascendant" ? null : "Ascendant");
      return;
    }
    onSelectPlanet(getCurrentPlanet() === clicked ? null : clicked);
  };
}

function restoreChartStyleControl(_previous, label) {
  const dialog = document.getElementById("chart-canvas-dialog");
  const root = dialog?.open ? dialog : document.querySelector(".view.active");
  [...(root?.querySelectorAll('[aria-label="Chart layout"] button') || [])].find(b => b.textContent.trim() === label)?.focus({preventScroll:true});
}

function focusChartChoice(container, selector) {
  document.getElementById(container)?.querySelector(selector)?.focus({preventScroll:true});
}

function chartStyleMiniToggleHtml(onChangeExpr) {
  return `
    <div class="ios-segmented" role="group" aria-label="Chart layout">
      <button type="button" class="seg-option ${currentChartStyle === "north" ? "active" : ""}" aria-pressed="${currentChartStyle === "north"}" onclick="setGlobalChartStyle('north'); ${onChangeExpr}; restoreChartStyleControl(this, 'North')">North</button>
      <button type="button" class="seg-option ${currentChartStyle === "south" ? "active" : ""}" aria-pressed="${currentChartStyle === "south"}" onclick="setGlobalChartStyle('south'); ${onChangeExpr}; restoreChartStyleControl(this, 'South')">South</button>
    </div>`;
}

function expandButtonHtml(code = "D1") {
  return `<button type="button" class="topbar-pill-btn" style="padding:5px 9px;" title="Full screen chart" aria-label="Open full screen chart" onclick="openChartCanvas('${code}', this)">⤢</button>`;
}

/* ==========================================================================
   1. CHART HOME (ChartHomeView.swift — matches ipad-chart.png)
   ========================================================================== */

function setChartHomeReference(reference) {
  chartHomeReference = reference;
  chartHomeSelectedPlanet = null;
  renderChartHomeView(currentKundli);
  document.querySelector('#chart-home-diagram [aria-pressed="true"]')?.focus({preventScroll:true});
}

function renderChartHomeView(kundli) {
  const el = document.getElementById("container-chart-home");
  if (!el || !kundli) return;
  const simple = isSimpleDepth();
  const moon = kundli.planets.Moon;
  const sun = kundli.planets.Sun;
  const d1 = kundli.vargas.D1;
  const chandra = makeMoonRashiChart(d1);
  const moonMode = chartHomeReference === "moon" && !!chandra;
  const navamshaMode = chartHomeReference === "navamsha" && !!kundli.vargas.D9;
  const profile = currentProfileId ? Store.getProfile(currentProfileId) : null;
  const acc = profile?.timeAccuracy || "exact";

  let strongestLine = "Planet and house strength, with the reasons";
  if (readingCache && readingCache.shadbala && readingCache.shadbala.planets) {
    const top = [...readingCache.shadbala.planets].sort((a, b) => a.rank - b.rank)[0];
    if (top) strongestLine = `${top.planet} is strongest, ${strengthFromMinimum(top.ratio)}`;
  }

  const timeBanner = (acc === "unknown" || acc === "approx") ? `
    <div style="margin-top:12px; padding:12px 14px; border-radius:14px; background:var(--bg-sunken); border:1px solid var(--border-light);">
      <div style="font-weight:600; font-size:0.86rem; color:var(--warning);">◷ ${acc === "unknown" ? "Birth time unknown" : "Birth time approximate"}</div>
      <div class="muted" style="font-size:0.83rem; margin-top:3px;">${acc === "unknown"
        ? "Until a birth time is added, the rising sign and houses are only an estimate. The Moon can also change signs during the day."
        : "The rising sign and houses can shift if the recorded time is off; a Moon close to a sign boundary can also shift."}</div>
      <div style="margin-top:8px; display:flex; gap:14px; font-size:0.84rem; font-weight:600;">
        <a href="#birthtime">See what depends on it →</a>
      </div>
    </div>` : "";

  const summaryCard = `
    <div class="card kundli-summary-card">
      <div class="ios-eyebrow">${escapeHtml(kundli.name)} · ${kundli.birth_input.day} ${MONTHS_SHORT[kundli.birth_input.month-1]} ${kundli.birth_input.year} · ${[kundli.birth_input.hour, kundli.birth_input.minute].map(n=>String(n).padStart(2,"0")).join(":")} · ${escapeHtml(kundli.birth_input.place.split(",")[0])}</div>
      <div class="kundli-rising-title">${escapeHtml(kundli.ascendant.sign)} rising</div>
      ${simple ? `
        <div class="kundli-gloss">How you meet the world.</div>
        <div class="kundli-placements-lines">
          <div><strong>Chandra Rashi · ${escapeHtml(moon.sign)}</strong> <span class="muted">· Moon sign${acc !== "exact" ? " (estimated time)" : ""}</span></div>
          <div><strong>Sun in ${escapeHtml(sun.sign)}</strong> <span class="muted">· the core self</span></div>
        </div>
      ` : `
        <div class="kundli-gloss">Sun in ${escapeHtml(sun.sign)}</div>
        <div class="kundli-placements-lines">
          <div><strong>Chandra Rashi · ${escapeHtml(moon.sign)}</strong> <span class="muted">· ${escapeHtml(moon.dms)} · ${escapeHtml(moon.nakshatra)} (Pada ${moon.pada})${acc !== "exact" ? " · estimated time" : ""}</span></div>
          <div><strong>Ascendant</strong> <span class="muted">· ${escapeHtml(kundli.ascendant.dms)} · ${escapeHtml(kundli.ascendant.nakshatra)} · Lord ${escapeHtml(kundli.ascendant.sign_lord)}</span></div>
        </div>
      `}
      ${timeBanner}
      <div>
        <a class="compare-pill-cta" href="#synastry">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="9" cy="12" r="5"/><circle cx="15" cy="12" r="5"/></svg>
          Compare with someone
        </a>
        <a class="compare-pill-cta" href="#transits">☽︎ View transits · Gochar</a>
      </div>
    </div>`;

  const d1Right = `
    ${chartStyleMiniToggleHtml("renderChartHomeView(currentKundli)")}
    <a href="#charts" style="font-size:0.86rem; font-weight:600; text-decoration:none; color:var(--matcha-dark); white-space:nowrap;">More charts</a>
    ${expandButtonHtml(moonMode ? "CHANDRA" : navamshaMode ? "D9" : "D1")}`;

  const chartCard = renderInteractiveChartBlock({
    containerId: "chart-home-diagram",
    varga: moonMode ? chandra : navamshaMode ? kundli.vargas.D9 : d1,
    rawPlanets: kundli.planets,
    selectedPlanet: chartHomeSelectedPlanet,
    showSubtitle: moonMode || navamshaMode,
    headerRightHtml: d1Right,
    headerBelowHtml: chandra ? `<div class="ios-segmented" role="group" aria-label="Chart reference" style="margin:10px 0;">
      <button type="button" class="seg-option ${!moonMode && !navamshaMode ? "active" : ""}" aria-pressed="${!moonMode && !navamshaMode}" onclick="setChartHomeReference('lagna')">Lagna</button>
      ${kundli.vargas.D9 ? `<button type="button" class="seg-option ${navamshaMode ? "active" : ""}" aria-pressed="${navamshaMode}" onclick="setChartHomeReference('navamsha')">D9</button>` : ""}
      <button type="button" class="seg-option ${moonMode ? "active" : ""}" aria-pressed="${moonMode}" onclick="setChartHomeReference('moon')">Chandra Rashi</button>
    </div>` : ""
  });

  const run = kundli.dashas && kundli.dashas.current_running;
  const periodCard = run ? `
    <a class="period-night-card" href="#dashas">
      <div>
        <div class="ios-eyebrow" style="color:rgba(239,235,223,0.68);">The period you're in</div>
        <h3>${escapeHtml(run.mahadasha)} · ${escapeHtml(run.antardasha)}</h3>
        <div class="period-night-sub">${escapeHtml(run.mahadasha)} until ${prettyDMY(run.md_end)} · ${escapeHtml(run.antardasha)} until ${prettyDMY(run.ad_end)}</div>
        <div class="period-night-theme">A ${escapeHtml(run.mahadasha)} chapter: ${escapeHtml(planetThemeText(run.mahadasha))}.</div>
      </div>
      <span style="color:rgba(239,235,223,0.6); font-size:1.1rem;">›</span>
    </a>` : "";

  const rowHtml = (href, icon, title, desc) => `
    <a class="tool-row" href="#${href}">
      <span class="tool-icon-box">${toolSvg(icon)}</span>
      <span class="tool-row-body">
        <span class="tool-row-title">${escapeHtml(title)}</span>
        <span class="tool-row-desc">${escapeHtml(desc)}</span>
      </span>
      <span class="tool-row-chev" aria-hidden="true">›</span>
    </a>`;

  const groupCard = (title, rows) => `
    <div class="card tool-group-card">
      <div class="tool-group-title">${escapeHtml(title)}</div>
      <div>${rows.join("")}</div>
    </div>`;

  let groupsHtml = "";
  if (simple) {
    groupsHtml += groupCard("Read your chart", [
      rowHtml("explained", "explained", "Your chart, explained", "Self, work, relationships, resources and this chapter, in plain words"),
      rowHtml("strength", "strength", "Strength", strongestLine)
    ]);
    groupsHtml += groupCard("Your life's periods", [
      rowHtml("dashas", "dashas", "Dashas", "Every chapter and sub-chapter")
    ]);
    groupsHtml += groupCard("Almanac & transits", [
      rowHtml("almanac", "almanac", "Daily panchang", "Today's limbs, Choghadiya, Horas and rising signs for any city"),
      rowHtml("transits", "transits", "Transits", "Planets right now from your Moon and rising sign")
    ]);
    groupsHtml += groupCard("Check and compare", [
      ...(acc === "approx" || acc === "unknown" ? [rowHtml("birthtime", "birthtime", "Birth time", "See what changes if the recorded time does")] : []),
      rowHtml("synastry", "synastry", "Compare charts", "Guna Milan, and beyond the score")
    ]);
    groupsHtml += `
      <div class="card tool-group-card">
        <button type="button" class="stmt-btn" onclick="allToolsExpanded = !allToolsExpanded; renderChartHomeView(currentKundli);" aria-expanded="${allToolsExpanded}">
          <span style="display:flex; align-items:center; gap:14px;">
            <span class="tool-icon-box">${toolSvg("more")}</span>
            <span>
              <span class="tool-row-title" style="font-family:var(--font-serif); font-size:1.08rem;">All chart tools</span>
              <span class="tool-row-desc">Charts (16 divisions), Birth panchang, Annual chart${acc === "exact" ? " and Birth time" : ""}</span>
            </span>
          </span>
          <span class="stmt-chev" style="${allToolsExpanded ? "transform:rotate(180deg)" : ""}">▾</span>
        </button>
        ${allToolsExpanded ? `<div style="margin-top:10px; border-top:1px solid var(--border-light); padding-top:6px;">
          ${rowHtml("charts", "charts", "Charts · 16 divisions", "Every varga, North or South style")}
          ${rowHtml("panchang", "panchang", "Birth panchang", "The five limbs of your birth day, Avakahada and Ashtakavarga")}
          ${rowHtml("varshaphal", "varshaphal", "Annual chart · Varshaphal", "Solar return chart and Muntha for any year")}
          ${acc === "exact" ? rowHtml("birthtime", "birthtime", "Birth time", "See what changes if the recorded time does") : ""}
        </div>` : ""}
      </div>`;
  } else {
    groupsHtml += groupCard("Read & study", [
      rowHtml("explained", "explained", "Your chart, explained", "Self, work, relationships, resources, placements and yogas, with their rules"),
      rowHtml("charts", "charts", "Charts · 16 divisions", "Every Shodashavarga division, North or South style"),
      rowHtml("strength", "strength", "Strength", strongestLine),
      rowHtml("panchang", "panchang", "Birth panchang", "The five limbs of your birth day, Avakahada and Ashtakavarga")
    ]);
    groupsHtml += groupCard("Almanac & transits", [
      rowHtml("almanac", "almanac", "Daily panchang", "Any date and city: sunrise limbs, Choghadiya, Horas and Lagna timetable"),
      rowHtml("transits", "transits", "Transits · Gochar", "Live or any-date sky from your Moon and rising sign"),
      rowHtml("varshaphal", "varshaphal", "Annual chart · Varshaphal", "Solar return chart and Muntha for any year")
    ]);
    groupsHtml += groupCard("Time & comparison", [
      rowHtml("dashas", "dashas", "Dashas", "Every chapter, sub-chapter and milestones ahead"),
      rowHtml("birthtime", "birthtime", "Birth time", "See what changes if the recorded time does"),
      rowHtml("synastry", "synastry", "Compare charts", "Ashtakoot Guna Milan, and beyond the score")
    ]);
  }


  el.innerHTML = `
    <div class="ios-columns">
      <div class="ios-stack">
        ${summaryCard}
        ${chartCard}
        ${periodCard}
      </div>
      <div class="ios-stack">
        ${groupsHtml}
        <div class="card"><div class="card-header"><h3>Reference tools</h3></div>
          <div class="card-body tool-links">${Object.entries(referenceTools).map(([id,[title]]) =>
             `<a class="topbar-pill-btn" href="#${id}">${title}</a>`).join("")}</div>
        </div>
      </div>
    </div>`;

  bindInteractiveChartClicks(document.getElementById("chart-home-diagram"), () => chartHomeSelectedPlanet, (p) => {
    chartHomeSelectedPlanet = p;
    renderChartHomeView(kundli);
  });
}

/* ==========================================================================
   2. YOUR CHART, EXPLAINED (ExplainedView.swift + ReferenceSplit)
   ========================================================================== */

const MINI_HOUSE_POLYGONS = [
  "50,0 75,25 50,50 25,25",
  "0,0 50,0 25,25",
  "0,0 25,25 0,50",
  "0,50 25,25 50,50 25,75",
  "0,50 25,75 0,100",
  "0,100 25,75 50,100",
  "50,100 25,75 50,50 75,75",
  "50,100 75,75 100,100",
  "100,100 75,75 100,50",
  "100,50 75,75 50,50 75,25",
  "100,50 75,25 100,0",
  "100,0 75,25 50,0"
];

function renderMiniHouseChartSvg(litHouses) {
  if (!litHouses || !litHouses.length) return "";
  const fills = litHouses
    .filter(h => h >= 1 && h <= 12)
    .map(h => `<polygon points="${MINI_HOUSE_POLYGONS[h - 1]}" fill="var(--matcha)" fill-opacity="0.52"/>`)
    .join("");
  return `<svg class="mini-house-chart" viewBox="0 0 100 100" aria-label="Houses ${litHouses.join(", ")} highlighted">
    ${fills}
    <rect x="1" y="1" width="98" height="98" fill="none" stroke="var(--text-faint)" stroke-opacity="0.6" stroke-width="2"/>
    <line x1="1" y1="1" x2="99" y2="99" stroke="var(--text-faint)" stroke-opacity="0.6" stroke-width="1.6"/>
    <line x1="99" y1="1" x2="1" y2="99" stroke="var(--text-faint)" stroke-opacity="0.6" stroke-width="1.6"/>
    <polygon points="50,1 99,50 50,99 1,50" fill="none" stroke="var(--text-faint)" stroke-opacity="0.6" stroke-width="1.6"/>
  </svg>`;
}

function renderBirthMoonSvg(illumination, waxing) {
  const r = 20, cx = 22, cy = 22;
  const k = Math.max(0, Math.min(1, illumination ?? 0.5));
  const side = waxing ? 1 : -1;
  const pts = [];
  for (let i = 0; i <= 32; i++) {
    const t = Math.PI * i / 32;
    pts.push(`${(cx + side * r * Math.sin(t)).toFixed(1)},${(cy - r * Math.cos(t)).toFixed(1)}`);
  }
  const e = r * Math.abs(1 - 2 * k);
  const bulge = k < 0.5 ? side : -side;
  for (let i = 0; i <= 32; i++) {
    const t = Math.PI * i / 32;
    pts.push(`${(cx + bulge * e * Math.sin(t)).toFixed(1)},${(cy + r * Math.cos(t)).toFixed(1)}`);
  }
  return `<svg width="44" height="44" viewBox="0 0 44 44" aria-hidden="true" style="flex-shrink:0;">
    <circle cx="${cx}" cy="${cy}" r="${r}" fill="rgba(0,0,0,0.38)" stroke="rgba(255,255,255,0.24)" stroke-width="1"/>
    <polygon points="${pts.join(" ")}" fill="#F2EBD1"/>
  </svg>`;
}

function renderGlanceVisualHtml(kundli) {
  const sig = kundli.signatures || {};
  const star = sig.birth_star || {};
  const phase = sig.lunar_phase || {};
  const shift = (sig.zodiac_shift && sig.zodiac_shift.bodies) || {};
  const tiles = [
    ["Rising", "Ascendant", kundli.ascendant.sign, "how you meet the world"],
    ["Moon", "Moon", kundli.planets.Moon.sign, "the mind and heart"],
    ["Sun", "Sun", kundli.planets.Sun.sign, "the core self"]
  ];
  return `
    <div class="glance-tiles">
      ${tiles.map(([label, body, sign, gloss]) => {
        const w = shift[body];
        const west = w && w.tropical_sign && w.tropical_sign !== sign
          ? `<div style="font-size:0.73rem; color:var(--text-faint); margin-top:4px;">${escapeHtml(w.tropical_sign)} in Western</div>`
          : "";
        return `<div class="glance-tile">
          <div class="ios-eyebrow">${label}</div>
          <strong>${escapeHtml(sign)}</strong>
          <div class="muted" style="font-size:0.79rem;">${gloss}</div>
          ${west}
        </div>`;
      }).join("")}
    </div>
    ${star.nakshatra ? `
      <div class="birth-star-night">
        ${renderBirthMoonSvg(phase.illumination, phase.waxing)}
        <div style="flex:1; min-width:0;">
          <div class="ios-eyebrow" style="color:var(--gold);">Born under the star</div>
          <div style="font-family:var(--font-serif); font-size:1.28rem; font-weight:600;">${escapeHtml(star.nakshatra)}</div>
          ${star.stars ? `<div style="font-size:0.78rem; font-style:italic; color:var(--gold);">${escapeHtml(star.stars)}</div>` : ""}
        </div>
        ${star.name_syllable ? `
          <div class="birth-star-sound">
            <strong>${escapeHtml(star.name_syllable)}</strong>
            <small>name sound</small>
          </div>` : ""}
      </div>` : ""}`;
}

function renderChapterTapeHtml(kundli) {
  const mds = (kundli.dashas && kundli.dashas.mahadashas) || [];
  if (!mds.length) return "";
  const start = parseDMY(mds[0].start_date);
  const end = parseDMY(mds[mds.length - 1].end_date);
  if (!start || !end) return "";
  const total = Math.max(1, end - start);
  const nowPct = Math.max(0, Math.min(100, ((Date.now() - start.getTime()) / total) * 100));

  const segs = mds.map(md => {
    const s = parseDMY(md.start_date), e = parseDMY(md.end_date);
    const pct = Math.max(1.2, ((e - s) / total) * 100);
    const bg = PLANET_COLORS[md.lord] || "#687D61";
    const glyph = pct > 5.5 ? (PLANET_GLYPHS[md.lord] || "") : "";
    return `<div class="chapter-seg" style="flex:${pct.toFixed(2)} 0 0; background:${bg};" title="${escapeHtml(md.lord)}: ${prettyDMY(md.start_date)} → ${prettyDMY(md.end_date)}">${glyph}</div>`;
  }).join("");

  return `
    <div class="chapter-tape-wrap">
      <div class="chapter-tape">${segs}</div>
      <div class="chapter-now-line"><div class="chapter-now-marker" style="left:${nowPct.toFixed(2)}%;"></div></div>
      <div style="display:flex; justify-content:space-between; font-size:0.74rem; color:var(--text-faint); margin-top:6px;">
        <span>${start.getFullYear()}</span>
        <strong style="color:var(--text-main);">Now</strong>
        <span>${end.getFullYear()}</span>
      </div>
    </div>`;
}

function calculationHref(stmt) {
  switch (stmt.calculation_kind) {
    case "planet":
      return { href: "#charts", label: `Show calculation · ${stmt.calculation_target || "Chart"}` };
    case "strength_planets":
      return { href: "#strength", label: "Show calculation · Planet strength", lens: "planets" };
    case "strength_houses":
      return { href: "#strength", label: "Show calculation · House strength", lens: "houses" };
    case "dashas":
      return { href: "#dashas", label: "Show calculation · Dashas" };
    default:
      return null;
  }
}

function renderStatementHtml(stmt, style, placementSource) {
  const calc = calculationHref(stmt);
  const planetsAttr = escapeHtml((stmt.planets || []).join(","));
  let bodyHtml = "";
  if (style === "idea") {
    bodyHtml = `<div class="stmt-idea">${escapeHtml(stmt.text)}</div>`;
  } else if (stmt.source === placementSource) {
    const pMatch = CHART_BODIES.find(p => (stmt.title || "").includes(p));
    const barColor = pMatch ? PLANET_COLORS[pMatch] : "var(--matcha)";
    bodyHtml = `
      <div class="stmt-quote">
        <span class="stmt-quote-bar" style="background:${barColor};"></span>
        <div>
          ${stmt.title ? `<div class="ios-eyebrow">${escapeHtml(stmt.title)}</div>` : ""}
          <div class="stmt-quote-text">${escapeHtml(stmt.text)}</div>
        </div>
      </div>`;
  } else if (style === "card") {
    bodyHtml = `<div style="font-size:0.9rem; line-height:1.5;">${escapeHtml(stmt.text)}</div>`;
  } else {
    bodyHtml = `
      <div>
        ${stmt.title ? `<div class="stmt-plain-title">${escapeHtml(stmt.title)}</div>` : ""}
        <div style="font-size:0.96rem; line-height:1.55;">${escapeHtml(stmt.text)}</div>
      </div>`;
  }

  return `
    <div class="stmt-row" data-planets="${planetsAttr}">
      <button type="button" class="stmt-btn" onclick="toggleStatementEvidence(this)">
        <div style="flex:1; min-width:0;">
          ${bodyHtml}
          ${stmt.time_note ? `<div style="font-size:0.77rem; color:var(--warning); margin-top:4px;">◷ ${escapeHtml(stmt.time_note)}</div>` : ""}
          <span class="stmt-why-hint">Why this was shown</span>
        </div>
        <span class="stmt-chev" aria-hidden="true">▾</span>
      </button>
      <div class="stmt-evidence">
        ${(stmt.facts || []).map(f => `<div class="stmt-fact">${escapeHtml(f)}</div>`).join("")}
        <div class="stmt-rule">Rule: ${escapeHtml(stmt.source)}</div>
        ${calc ? `<a class="stmt-calc-link" href="${calc.href}" ${calc.lens ? `onclick="strengthLens='${calc.lens}'"` : ""}>${escapeHtml(calc.label)} →</a>` : ""}
      </div>
    </div>`;
}

function toggleStatementEvidence(btn) {
  const row = btn.closest(".stmt-row");
  if (!row) return;
  const isOpen = row.classList.toggle("open");
  const planets = (row.getAttribute("data-planets") || "").split(",").filter(Boolean);
  referenceHighlightPlanets = isOpen ? planets : [];
  if (isOpen && planets.length === 1) referenceSelectedPlanet = planets[0];
  else if (!isOpen) referenceSelectedPlanet = null;
  refreshReferenceChart("explained-ref-chart");
}

function renderReferenceChartPane(paneId, kundli) {
  if (!kundli) return "";
  return `
    <div class="reference-sticky" id="${paneId}">
      ${renderInteractiveChartBlock({
        containerId: `${paneId}-card`,
        varga: kundli.vargas.D1,
        rawPlanets: kundli.planets,
        selectedPlanet: referenceSelectedPlanet,
        highlightPlanets: referenceHighlightPlanets,
        headerRightHtml: chartStyleMiniToggleHtml(`refreshReferenceChart('${paneId}')`)
      })}
    </div>`;
}

function refreshReferenceChart(paneId) {
  const pane = document.getElementById(paneId);
  if (!pane || !currentKundli) return;
  pane.innerHTML = renderInteractiveChartBlock({
    containerId: `${paneId}-card`,
    varga: currentKundli.vargas.D1,
    rawPlanets: currentKundli.planets,
    selectedPlanet: referenceSelectedPlanet,
    highlightPlanets: referenceHighlightPlanets,
    headerRightHtml: chartStyleMiniToggleHtml(`refreshReferenceChart('${paneId}')`)
  });
  bindInteractiveChartClicks(document.getElementById(`${paneId}-card`), () => referenceSelectedPlanet, (p) => {
    referenceSelectedPlanet = p;
    referenceHighlightPlanets = [];
    refreshReferenceChart(paneId);
  });
}

async function renderExplainedView(kundli) {
  const container = document.getElementById("container-explained");
  if (!container || !kundli) return;
  const data = await ensureReadingData(kundli);
  if (!data || kundli !== currentKundli) {
    if (kundli === currentKundli) container.innerHTML = `<div class="card"><div class="card-body">Could not load the reading right now.</div></div>`;
    return;
  }

  const simple = isSimpleDepth();
  const visibleTopics = (data.topics || []).filter(t => {
    const stmts = (t.statements || []).filter(s => !(simple && s.specialist));
    return stmts.length > 0 || t.omitted;
  });

  const seenParts = new Set();
  const jumpHtml = `
    <div class="jump-bar" role="navigation" aria-label="Reading topics">
      ${visibleTopics.map(t => {
        const short = t.id === "period" ? "Chapter" : t.title.split(",")[0];
        return `<button type="button" class="jump-pill" onclick="document.getElementById('topic-${t.id}')?.scrollIntoView({behavior:'smooth', block:'start'})">${escapeHtml(short)}</button>`;
      }).join("")}
    </div>`;

  const cardsHtml = visibleTopics.map(t => {
    const stmts = (t.statements || []).filter(s => !(simple && s.specialist));
    const idea = t.idea ? stmts.find(s => s.id === t.idea) : null;
    const rest = stmts.filter(s => !idea || s.id !== idea.id);
    let partHeader = "";
    if (t.part && !seenParts.has(t.part)) {
      seenParts.add(t.part);
      partHeader = `<div class="part-heading">${escapeHtml(t.part)}</div>`;
    }

    let innerHtml = "";
    if (t.id === "glance") innerHtml += renderGlanceVisualHtml(kundli);
    if (t.id === "period") innerHtml += `<div style="margin-bottom:10px;">${renderChapterTapeHtml(kundli)}</div>`;
    if (idea) innerHtml += renderStatementHtml(idea, "idea", data.placement_source);

    if (t.id === "planets") {
      innerHtml += `<div class="planet-reading-grid" style="margin-top:8px;">
        ${rest.map(s => {
          const pName = (s.id || "").split(".").pop();
          return `<div class="planet-reading-card">
            <div style="display:flex; align-items:center; gap:10px; margin-bottom:6px;">
              ${planetGlyphHtml(pName, 26)}
              <strong style="font-family:var(--font-serif); font-size:1.05rem;">${escapeHtml(s.title || pName)}</strong>
            </div>
            ${renderStatementHtml(s, "card", data.placement_source)}
          </div>`;
        }).join("")}
      </div>`;
    } else {
      innerHtml += rest.map(s => renderStatementHtml(s, "plain", data.placement_source)).join("");
    }

    if (t.omitted) {
      innerHtml += `<div style="font-size:0.82rem; color:var(--warning); margin-top:10px;">◷ ${escapeHtml(t.omitted)}</div>`;
    }

    return `
      ${partHeader}
      <div class="card topic-card" id="topic-${t.id}">
        <div class="topic-head">
          <h3>${escapeHtml(t.title)}</h3>
          ${renderMiniHouseChartSvg(t.lit_houses)}
        </div>
        ${innerHtml}
      </div>`;
  }).join("");

  container.innerHTML = `
    <div class="reference-split">
      ${renderReferenceChartPane("explained-ref-chart", kundli)}
      <div class="ios-stack">
        ${jumpHtml}
        ${cardsHtml}
        <div style="display:flex; flex-wrap:wrap; gap:10px; align-items:center; margin-top:4px;">
          <button type="button" class="topbar-pill-btn" onclick="downloadReadingText()">Save reading (.txt)</button>
          <button type="button" class="topbar-pill-btn" aria-live="polite" title="Copy a prompt containing your birth details and calculated chart summary" onclick="askAssistant(null, this)">Copy for AI</button>
          <span class="muted" style="font-size:0.78rem;">Every sentence comes from your chart as calculated. Tendencies, not fate.</span>
        </div>
      </div>
    </div>`;

  refreshReferenceChart("explained-ref-chart");
}

function downloadReadingText() {
  if (!readingCache || !currentKundli) return;
  const simple = isSimpleDepth();
  const lines = [
    `Astral Journey · Your chart, explained`,
    `${currentKundli.name || "Chart"} · ${currentKundli.ascendant.sign} rising`,
    ""
  ];
  (readingCache.topics || []).forEach(t => {
    const stmts = (t.statements || []).filter(s => s.saved && !(simple && s.specialist));
    if (!stmts.length) return;
    lines.push(`## ${t.title}`);
    stmts.forEach(s => {
      lines.push(`- ${s.title ? s.title + ": " : ""}${s.text}`);
    });
    lines.push("");
  });
  const blob = new Blob([lines.join("\n")], { type: "text/plain;charset=utf-8" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = `Reading_${(currentKundli.name || "Chart").replace(/\s+/g, "_")}.txt`;
  a.click();
  URL.revokeObjectURL(url);
}

/* ==========================================================================
   3. STRENGTH (BlueprintView.swift & HousesSection.swift — matches ipad-blueprint.png)
   ========================================================================== */

const SHADBALA_SOURCES = [
  ["sthana", "Position", 300],
  ["dig", "Direction", 60],
  ["kala", "Time", 300],
  ["chesta", "Motion", 60],
  ["naisargika", "Nature", 60],
  ["drik", "Aspects", 30]
];

async function renderStrengthMobileView(kundli) {
  const area = document.getElementById("strength-report");
  if (!area || !kundli) return;
  const data = await ensureReadingData(kundli);
  if (!data || kundli !== currentKundli) {
    if (kundli === currentKundli) area.innerHTML = `<div class="card"><div class="card-body">Could not calculate strength.</div></div>`;
    return;
  }

  const simple = isSimpleDepth();
  const { shadbala, houses } = data;
  const rankedPlanets = [...shadbala.planets].sort((a, b) => a.rank - b.rank);
  const topP = rankedPlanets[0], lowP = rankedPlanets[rankedPlanets.length - 1];
  const rankedHouses = [...houses.houses].sort((a, b) => a.rank - b.rank);
  const topH = rankedHouses[0], lowH = rankedHouses[rankedHouses.length - 1];

  const lensPicker = `
    <div class="ios-segmented" style="max-width:340px;" role="tablist" aria-label="Strength view">
      <button type="button" class="seg-option ${strengthLens === "planets" ? "active" : ""}" onclick="strengthLens='planets'; renderStrengthMobileView(currentKundli);">Planets</button>
      <button type="button" class="seg-option ${strengthLens === "houses" ? "active" : ""}" onclick="strengthLens='houses'; renderStrengthMobileView(currentKundli);">Houses</button>
    </div>`;

  let leftContent = "";
  if (strengthLens === "planets") {
    const pTile = (p, isStrong) => {
      const topSources = [...SHADBALA_SOURCES]
        .map(([k, label, typ]) => ({ label, score: (p[k] || 0) / typ }))
        .sort((a, b) => isStrong ? (b.score - a.score) : (a.score - b.score))
        .slice(0, 2);
      return `
        <div class="strength-highlight-tile ${isStrong ? "" : "low"}">
          <div style="display:flex; justify-content:space-between; align-items:baseline;">
            <span class="ios-eyebrow">${isStrong ? "Strongest" : "Lowest here"}</span>
            <strong style="font-family:var(--font-serif); font-size:1.35rem;">${p.ratio.toFixed(2)}×</strong>
          </div>
          <div style="display:flex; align-items:center; gap:10px; margin:6px 0 4px;">
            ${planetGlyphHtml(p.planet, 30)}
            <strong style="font-family:var(--font-serif); font-size:1.3rem;">${escapeHtml(p.planet)}</strong>
          </div>
          <div class="muted" style="font-size:0.82rem;">${strengthFromMinimum(p.ratio)}</div>
          <div style="font-size:0.84rem; margin-top:5px;">Carries ${escapeHtml(planetThemeText(p.planet))}.</div>
          <div style="display:flex; flex-wrap:wrap; gap:6px; margin-top:10px;">
            ${topSources.map(s => `<span style="font-size:0.73rem; padding:3px 9px; border-radius:999px; background:var(--bg-secondary);">${isStrong ? "Strong" : "Low"} in ${s.label.toLowerCase()}</span>`).join("")}
          </div>
        </div>`;
    };

    const rows = rankedPlanets.map(r => {
      const isOpen = !simple && openShadbalaPlanet === r.planet;
      const fillPct = Math.min(100, Math.max(4, (r.ratio / 2.0) * 100));
      const color = PLANET_COLORS[r.planet] || "#687D61";
      const role = (houses.roles || []).find(ro => ro.planet === r.planet);
      return `
        <div class="shadbala-row ${isOpen ? "open" : ""}">
          <div class="shadbala-bar-line" onclick="${simple ? "" : `openShadbalaPlanet = openShadbalaPlanet === '${r.planet}' ? null : '${r.planet}'; renderStrengthMobileView(currentKundli);`}">
            <div style="display:flex; align-items:center; gap:8px;">
              <span class="muted" style="font-size:0.78rem; width:12px;">${r.rank}</span>
              <span style="width:9px; height:9px; border-radius:50%; background:${color};"></span>
              <strong style="font-size:0.92rem;">${escapeHtml(r.planet)}</strong>
            </div>
            <div class="ratio-track" title="${r.ratio.toFixed(2)}× of classical minimum">
              <div class="ratio-fill" style="width:${fillPct.toFixed(1)}%; background:${color}; opacity:0.84;"></div>
              <div class="ratio-need-tick"></div>
            </div>
            <div style="text-align:right; font-family:var(--font-serif); font-weight:600; color:${Math.round(r.ratio * 100) < 100 ? "var(--danger)" : "var(--text-main)"};">
              ${r.ratio.toFixed(2)}×
            </div>
          </div>
          <div class="muted" style="font-size:0.77rem; margin-top:4px;">${strengthFromMinimum(r.ratio)}${!simple && role ? ` · ${escapeHtml(role.role)}, rules ${(role.owns || []).map(ordinal).join(" & ")}` : ""}</div>
          ${!simple ? `
            <div class="shadbala-detail">
              <div class="muted">${r.rupas.toFixed(2)} of ${r.required.toFixed(1)} rupas needed (${Math.round(r.total)} virupas)</div>
              ${SHADBALA_SOURCES.map(([k, label, typ]) => {
                const val = r[k] || 0;
                const w = Math.min(100, Math.max(0, (Math.abs(val) / typ) * 100));
                return `<div style="display:grid; grid-template-columns:78px minmax(0,1fr) 46px; align-items:center; gap:8px;">
                  <span>${label}</span>
                  <div class="ratio-track" style="height:6px;"><div class="ratio-fill" style="width:${w.toFixed(1)}%; background:${val < 0 ? "var(--danger)" : color};"></div></div>
                  <span style="text-align:right; font-variant-numeric:tabular-nums;">${Math.round(val)}</span>
                </div>`;
              }).join("")}
            </div>` : ""}
        </div>`;
    }).join("");

    leftContent = `
      <div class="strength-pair">${pTile(topP, true)}${pTile(lowP, false)}</div>
      <div class="card">
        <div class="card-header">
          <h3>All seven, against their need</h3>
          ${simple ? "" : '<span class="card-kicker">Tap for why</span>'}
        </div>
        <div class="card-body">
          ${rows}
          <p class="muted" style="font-size:0.78rem; margin-top:12px;">1.00× is what each planet needs: its own classical minimum from BPHS. ${escapeHtml(topP.planet)}, at ${topP.ratio.toFixed(2)}×, is ${strengthFromMinimum(topP.ratio)}. Strength measures force, not luck or fate.</p>
        </div>
      </div>`;
  } else {
    const hTile = (h, isStrong) => `
      <div class="strength-highlight-tile ${isStrong ? "" : "low"}">
        <div style="display:flex; justify-content:space-between; align-items:baseline;">
          <span class="ios-eyebrow">${isStrong ? "Strongest house" : "Lowest house"}</span>
          ${simple ? "" : `<strong style="font-family:var(--font-serif); font-size:1.25rem;">${h.rupas.toFixed(1)} <small style="font-size:0.75rem; font-weight:400;" class="muted">rupas</small></strong>`}
        </div>
        <div style="font-family:var(--font-serif); font-size:1.28rem; font-weight:600; margin:4px 0;">${ordinal(h.house)} house · ${HOUSE_AREAS[h.house - 1]}</div>
        ${simple ? "" : `<div class="muted" style="font-size:0.8rem;">${escapeHtml(h.sign)} · lord ${escapeHtml(h.lord)} in the ${ordinal(h.lord_house)}</div>`}
        <div style="font-size:0.84rem; margin-top:6px;">${escapeHtml((h.themes || "").charAt(0).toUpperCase() + (h.themes || "").slice(1))}.</div>
      </div>`;

    const listHouses = simple ? rankedHouses : houses.houses;
    const hRows = listHouses.map(h => {
      const isOpen = !simple && openBhavaHouse === h.house;
      const pct = Math.min(100, Math.max(6, (h.rupas / topH.rupas) * 100));
      return `
        <div class="shadbala-row ${isOpen ? "open" : ""}">
          <div class="shadbala-bar-line" style="grid-template-columns:138px minmax(0,1fr) ${simple ? "0px" : "46px"};" onclick="${simple ? "" : `openBhavaHouse = openBhavaHouse === ${h.house} ? null : ${h.house}; renderStrengthMobileView(currentKundli);`}">
            <div style="display:flex; align-items:baseline; gap:6px;">
              <span class="muted" style="font-size:0.78rem; width:18px;">${h.house}</span>
              <strong style="font-size:0.9rem;">${simple ? HOUSE_AREAS[h.house - 1] : escapeHtml(h.sign)}</strong>
              <span class="muted" style="font-size:0.75rem;">${simple ? ordinal(h.house) : HOUSE_AREAS[h.house - 1]}</span>
            </div>
            <div class="ratio-track">
              <div class="ratio-fill" style="width:${pct.toFixed(1)}%; background:var(--matcha);"></div>
            </div>
            ${simple ? "<span></span>" : `<div style="text-align:right; font-family:var(--font-serif); font-weight:600;">${h.rupas.toFixed(1)}</div>`}
          </div>
          ${!simple ? `
            <div class="shadbala-detail">
              <div>${escapeHtml((h.themes || "").charAt(0).toUpperCase() + (h.themes || "").slice(1))}.</div>
              ${(h.components || []).map(c => `<div style="display:flex; justify-content:space-between; gap:8px;">
                <strong>${escapeHtml(c.label)}</strong>
                <span class="muted" style="flex:1;">${escapeHtml(c.note || "")}</span>
                <span style="font-variant-numeric:tabular-nums;">${Math.round(c.points)}</span>
              </div>`).join("")}
              ${(h.facts || []).length ? `<div style="display:flex; flex-wrap:wrap; gap:5px; margin-top:4px;">
                ${h.facts.map(f => `<span style="font-size:0.73rem; padding:2px 8px; border-radius:999px; background:var(--bg-secondary);">${escapeHtml(f)}</span>`).join("")}
              </div>` : ""}
            </div>` : ""}
        </div>`;
    }).join("");

    leftContent = `
      <div class="strength-pair">${hTile(topH, true)}${hTile(lowH, false)}</div>
      <div class="card">
        <div class="card-header">
          <h3>${simple ? "All twelve, strongest first" : "All twelve, by Bhava Bala"}</h3>
          ${simple ? "" : '<span class="card-kicker">Tap for why</span>'}
        </div>
        <div class="card-body">
          ${hRows}
          <p class="muted" style="font-size:0.78rem; margin-top:12px;">Rupas compare the twelve houses within this chart; there is no pass mark. Strong isn't the same as easy.</p>
        </div>
      </div>`;
  }

  // Right column: Inner Council 4 tiles + Elemental Geometry (matching BlueprintView.swift)
  const ak = (kundli.jaimini_karakas && kundli.jaimini_karakas.atmakaraka) || { planet: "Sun", sign: kundli.planets.Sun.sign, meaning: "" };
  const councilTiles = [
    ["The mask", kundli.ascendant.sign, `Ascendant · ${kundli.ascendant.dms}`, `How you meet the world. Lord ${kundli.ascendant.sign_lord}.`, "Ascendant"],
    ["The core", kundli.planets.Sun.sign, `Sun · house ${kundli.planets.Sun.house}`, "Vitality, will and purpose.", "Sun"],
    ["The sanctuary", kundli.planets.Moon.sign, `Moon · ${kundli.planets.Moon.nakshatra}`, "Your inner world and what makes you feel safe.", "Moon"],
    ["Soul planet", ak.planet, `Atmakaraka · ${ak.sign}`, ak.meaning || "Your steepest personal teacher in Jaimini Jyotish.", ak.planet]
  ];

  const councilHtml = `
    <div class="council-grid-4">
      ${councilTiles.map(([eyebrow, title, sub, body, p]) => `
        <div class="council-tile">
          <div style="display:flex; justify-content:space-between; align-items:center;">
            <span class="ios-eyebrow" style="margin:0;">${eyebrow}</span>
            ${planetGlyphHtml(p, 26)}
          </div>
          <strong style="font-family:var(--font-serif); font-size:1.35rem;">${escapeHtml(title)}</strong>
          <div class="muted" style="font-size:0.78rem;">${escapeHtml(sub)}</div>
          <div style="font-size:0.83rem; color:var(--text-muted); margin-top:2px;">${escapeHtml(body)}</div>
        </div>`).join("")}
    </div>`;

  const elemHtml = !simple && kundli.elemental_geometry && typeof renderElementalGeometry === "function"
    ? `<div class="card"><div class="card-header"><h3>Elemental geometry</h3></div><div class="card-body">${renderElementalGeometry(kundli.elemental_geometry, kundli)}</div></div>`
    : "";

  area.innerHTML = `
    <div style="margin-bottom:16px;">${lensPicker}</div>
    <div class="ios-columns">
      <div class="ios-stack">${leftContent}</div>
      <div class="ios-stack">${councilHtml}${elemHtml}</div>
    </div>`;
}

/* ==========================================================================
   4. CHARTS · 16 DIVISIONS (ChartsView.swift — matches ipad-charts.png + All-16 Grid)
   ========================================================================== */

function renderIosPositionsCard(kundli, code) {
  const moonMode = code === "CHANDRA";
  const varga = moonMode ? makeMoonRashiChart(kundli.vargas.D1) : (kundli.vargas[code] || kundli.vargas.D1);
  if (code === "D1" || moonMode) {
    const rows = [
      ...(!moonMode ? [{
        name: "Ascendant",
        signDms: `${kundli.ascendant.sign} ${kundli.ascendant.dms}`,
        detail: `${kundli.ascendant.nakshatra} ${kundli.ascendant.pada}`,
        note: `Lord ${kundli.ascendant.sign_lord}`
      }] : []),
      ...CHART_BODIES.map(name => {
        const p = kundli.planets[name];
        const flags = [
          p.is_retrograde && name !== "Rahu" && name !== "Ketu" ? "R" : null,
          p.is_combust ? "C" : null
        ].filter(Boolean).join(" ");
        return {
          name,
          signDms: `${p.sign} ${p.dms}`,
          detail: `${p.nakshatra} ${p.pada} · house ${moonMode ? varga.placements[name].house + " from Moon" : p.house}`,
          note: (p.dignity || "") + (flags ? ` · ${flags}` : "")
        };
      })
    ];
    return `
      <div class="card">
        <div class="card-header">
          <h3>${moonMode ? "Positions from natal Moon" : "Planetary positions"}</h3>
          <span class="card-kicker">${escapeHtml((kundli.ayanamsa_name || "lahiri").toUpperCase())} ${escapeHtml(kundli.ayanamsa_dms || "")}</span>
        </div>
        <div class="card-body">
          ${rows.map(r => `
            <div class="pos-list-row"${moonMode ? "" : ` style="cursor:pointer;" onclick="allChartsSelectedPlanet = allChartsSelectedPlanet === '${r.name}' ? null : '${r.name}'; renderAllChartsView(currentKundli);"`}>
              ${planetGlyphHtml(r.name, 26)}
              <div class="pos-list-main">
                <div class="pos-list-top">
                  <strong>${escapeHtml(r.name)}</strong>
                  <span style="font-variant-numeric:tabular-nums;">${escapeHtml(r.signDms)}</span>
                </div>
                <div class="pos-list-sub">
                  <span>${escapeHtml(r.detail)}</span>
                  <span style="text-align:right;">${escapeHtml(r.note)}</span>
                </div>
              </div>
            </div>`).join("")}
          <div class="muted" style="font-size:0.74rem; margin-top:10px;">R retrograde · C combust · Tap any planet on the chart to show its drishti</div>
        </div>
      </div>`;
  }

  // Divisional placements card (D2..D60) with Vargottama badge
  const placements = varga.placements || {};
  return `
    <div class="card">
      <div class="card-header">
        <h3>Placements</h3>
        <span class="card-kicker">${escapeHtml(code)} · ${escapeHtml(varga.ascendant_sign)} rising</span>
      </div>
      <div class="card-body">
        ${CHART_BODIES.map(name => {
          const p = placements[name];
          if (!p) return "";
          const sameAsD1 = kundli.planets[name] && kundli.planets[name].sign_index === p.sign_index;
          return `
            <div class="pos-list-row" style="align-items:center; cursor:pointer;" onclick="allChartsSelectedPlanet = allChartsSelectedPlanet === '${name}' ? null : '${name}'; renderAllChartsView(currentKundli);">
              ${planetGlyphHtml(name, 24)}
              <strong style="flex:1; font-size:0.9rem;">${escapeHtml(name)}</strong>
              <span class="muted" style="font-size:0.88rem;">${escapeHtml(p.sign)} · house ${p.house}</span>
              ${sameAsD1 ? `<span title="Same sign as in D1 (Vargottama)" style="color:var(--gold); font-weight:700; margin-left:4px;">=</span>` : ""}
            </div>`;
        }).join("")}
        <div class="muted" style="font-size:0.74rem; margin-top:10px;">= Same sign as in D1</div>
      </div>
    </div>`;
}

function chartTimeWarningHtml() {
  const profile = currentProfileId ? Store.getProfile(currentProfileId) : null;
  const accuracy = profile?.timeAccuracy || "exact";
  if (accuracy === "exact") return "";
  return `<p class="chart-time-note" role="note">Birth time ${accuracy === "unknown" ? "unknown" : "approximate"}: rising signs, houses and divisional charts (especially D9 and higher divisions) are estimates. <a href="#birthtime" onclick="document.getElementById('chart-canvas-dialog')?.close()">Check birth time</a>.</p>`;
}

function renderAllChartsView(kundli) {
  const container = document.getElementById("container-charts-all");
  if (!container || !kundli) return;
  const code = activeVargaCode || "D1";
  const varga = kundli.vargas[code] || kundli.vargas.D1;

  const expanded = allChartsExpanded || allChartsCompareGrid || !["D1", "D9"].includes(code);
  const chipsHtml = `
    <div class="varga-strip" role="group" aria-label="Divisional charts">
      ${(expanded ? VARGA_CODES : ["D1", "D9"]).filter(c => kundli.vargas[c]).map(c => `
        <button type="button" class="chip-btn ${!allChartsCompareGrid && code === c ? "active" : ""}" aria-pressed="${!allChartsCompareGrid && code === c}" onclick="allChartsCompareGrid=false; activeVargaCode='${c}'; renderAllChartsView(currentKundli); focusChartChoice('container-charts-all', '[aria-pressed=true].chip-btn');">${c}</button>
      `).join("")}
      ${expanded ? `<button type="button" class="chip-btn ${allChartsCompareGrid ? "active" : ""}" onclick="allChartsCompareGrid=!allChartsCompareGrid; renderAllChartsView(currentKundli);">All 16 grid</button>` : ""}
      <button type="button" class="chip-btn" aria-expanded="${expanded}" onclick="allChartsExpanded=${!expanded}; if(!allChartsExpanded){allChartsCompareGrid=false; if(!['D1','D9'].includes(activeVargaCode)) activeVargaCode='D1';} renderAllChartsView(currentKundli); focusChartChoice('container-charts-all', '.chip-btn[aria-expanded]');">${expanded ? "Fewer charts" : "More charts"}</button>
    </div>`;

  if (allChartsCompareGrid) {
    const fn = currentChartStyle === "south" ? renderSouthIndianChart : renderNorthIndianChart;
    container.innerHTML = `
      ${chartTimeWarningHtml()}
      <div style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:10px; margin-bottom:12px;">
        ${chipsHtml}
        ${chartStyleMiniToggleHtml("renderAllChartsView(currentKundli)")}
      </div>
      <div style="display:grid; grid-template-columns:repeat(auto-fill, minmax(min(260px, 100%), 1fr)); gap:14px;">
        ${VARGA_CODES.filter(c => kundli.vargas[c]).map(c => {
          const vg = kundli.vargas[c];
          return `
            <div class="card" style="padding:14px; cursor:pointer;" onclick="allChartsCompareGrid=false; activeVargaCode='${c}'; renderAllChartsView(currentKundli);">
              <div style="display:flex; justify-content:space-between; align-items:baseline; margin-bottom:4px;">
                <strong style="font-family:var(--font-serif);">${escapeHtml(vg.code)} · ${escapeHtml(vg.title)}</strong>
                <span class="muted" style="font-size:0.75rem;">${escapeHtml(vg.ascendant_sign)}</span>
              </div>
              <div class="muted" style="font-size:0.74rem; margin-bottom:6px;">${escapeHtml(vg.description || "")}</div>
              <div class="chart-svg-stage">${fn(vg, kundli.planets, { size: 240 })}</div>
            </div>`;
        }).join("")}
      </div>`;
    return;
  }

  const rightControls = `
    ${chartStyleMiniToggleHtml("renderAllChartsView(currentKundli)")}
    ${expandButtonHtml(code)}`;

  const chalitHtml = !isSimpleDepth() && code === "D1" && kundli.chalit && typeof renderChalitTable === "function" ? `
    <details class="card" style="padding:14px 18px;">
      <summary style="font-family:var(--font-serif); font-weight:600; cursor:pointer;">Bhava Chalit · Sripati house cusps</summary>
      <div style="margin-top:12px;">${renderChalitTable(kundli.chalit)}</div>
    </details>` : "";

  container.innerHTML = `
    ${chartTimeWarningHtml()}
    <div style="margin-bottom:12px;">${chipsHtml}</div>
    <div class="ios-columns">
      <div class="ios-stack">
        ${renderInteractiveChartBlock({
          containerId: "all-charts-diagram",
          varga,
          rawPlanets: kundli.planets,
          selectedPlanet: allChartsSelectedPlanet,
          headerRightHtml: rightControls
        })}
      </div>
      <div class="ios-stack">
        ${renderIosPositionsCard(kundli, code)}
        ${chalitHtml}
      </div>
    </div>`;

  bindInteractiveChartClicks(document.getElementById("all-charts-diagram"), () => allChartsSelectedPlanet, (p) => {
    allChartsSelectedPlanet = p;
    renderAllChartsView(kundli);
  });
}

/* ==========================================================================
   5. BIRTH PANCHANG & ASHTAKAVARGA (PanchangView in ChartsView.swift)
   ========================================================================== */

function renderBirthPanchangView(kundli) {
  const el = document.getElementById("container-birth-panchang");
  if (!el || !kundli) return;
  const p = kundli.panchang || {};
  const av = p.avakahada || {};
  const moon = kundli.planets.Moon || {};
  const sav = (kundli.ashtakavarga && kundli.ashtakavarga.sarvashtakavarga) || { total_points: 337, by_house: [] };
  const bav = (kundli.ashtakavarga && kundli.ashtakavarga.bhinnashtakavarga) || {};
  const bavPlanets = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"];

  const kvRow = (k, v) => `
    <div style="display:flex; justify-content:space-between; gap:12px; padding:7px 0; border-bottom:1px solid var(--border-light); font-size:0.89rem;">
      <span class="muted">${escapeHtml(k)}</span>
      <span style="text-align:right; font-weight:500;">${escapeHtml(v || "—")}</span>
    </div>`;

  const savBars = (sav.by_house || []).map(h => {
    const pts = h.points || 0;
    const bg = pts >= 28 ? "var(--matcha)" : pts >= 25 ? "color-mix(in srgb, var(--matcha) 58%, transparent)" : "color-mix(in srgb, var(--warning) 65%, transparent)";
    return `
      <div style="flex:1; display:flex; flex-direction:column; align-items:center; gap:4px;">
        <span class="muted" style="font-size:0.72rem; font-variant-numeric:tabular-nums;">${pts}</span>
        <div style="width:100%; max-width:22px; height:${Math.max(18, pts * 2.6)}px; background:${bg}; border-radius:5px;"></div>
        <span style="font-size:0.7rem; color:var(--text-faint);">${h.house}</span>
      </div>`;
  }).join("");

  const pillarsHtml = kundli.purusharthas && typeof renderPurusharthaGauges === "function"
    ? `<div class="card"><div class="card-header"><h3>The four life pillars</h3><span class="card-kicker">Purusharthas</span></div><div class="card-body">${renderPurusharthaGauges(kundli.purusharthas, kundli.ashtakavarga)}</div></div>`
    : "";

  const bavGrid = `
    <div class="card">
      <div class="card-header"><h3>Bhinnashtakavarga</h3><span class="card-kicker">By sign</span></div>
      <div class="card-body" style="overflow-x:auto;">
        <table style="width:100%; border-collapse:separate; border-spacing:3px; font-size:0.78rem; font-variant-numeric:tabular-nums;">
          <thead>
            <tr>
              <th></th>
              ${SIGN_SHORT_2.map(s => `<th style="text-align:center; color:var(--text-muted); font-weight:500;">${s}</th>`).join("")}
              <th style="text-align:center; color:var(--text-muted);">Σ</th>
            </tr>
          </thead>
          <tbody>
            ${bavPlanets.filter(pl => bav[pl]).map(pl => {
              const row = bav[pl].by_sign || [];
              return `<tr>
                <td style="color:${PLANET_INK_VARS[pl]}; font-weight:700; text-align:center;">${PLANET_GLYPHS[pl]}</td>
                ${row.map(v => `<td style="text-align:center; padding:4px 2px; border-radius:5px; background:color-mix(in srgb, var(--matcha) ${Math.round((v / 8) * 55)}%, transparent);">${v}</td>`).join("")}
                <td style="text-align:center; font-weight:650;">${bav[pl].total_points}</td>
              </tr>`;
            }).join("")}
          </tbody>
        </table>
      </div>
    </div>`;

  el.innerHTML = `
    <div class="ios-columns">
      <div class="ios-stack">
        <div class="card">
          <div class="card-header"><h3>The day you were born</h3></div>
          <div class="card-body">
            ${kvRow("Tithi", p.tithi && p.tithi.full_name)}
            ${kvRow("Vaar", p.vaar ? `${p.vaar.name} (${p.vaar.sanskrit}), lord ${p.vaar.lord}` : "—")}
            ${kvRow("Nakshatra", `${moon.nakshatra || "—"} · pada ${moon.pada || "—"}`)}
            ${kvRow("Yoga", p.yoga && p.yoga.name)}
            ${kvRow("Karana", p.karana && p.karana.name)}
            ${kvRow("Sunrise · Sunset", `${p.sunrise || "—"} · ${p.sunset || "—"}`)}
            ${kvRow("Day length", p.day_duration)}
            ${kvRow("Ishtakaal", p.ishtakaal)}
          </div>
        </div>
        <div class="card">
          <div class="card-header"><h3>Avakahada Chakra</h3></div>
          <div class="card-body">
            ${kvRow("Varna", av.varna)}
            ${kvRow("Vashya", av.vashya)}
            ${kvRow("Yoni", av.yoni)}
            ${kvRow("Gana", av.gana)}
            ${kvRow("Nadi", av.nadi)}
            ${kvRow("Paya", av.paya)}
          </div>
        </div>
      </div>
      <div class="ios-stack">
        <div class="card">
          <div class="card-header"><h3>Sarvashtakavarga</h3><span class="card-kicker">${sav.total_points} points</span></div>
          <div class="card-body">
            <div style="display:flex; align-items:flex-end; gap:5px; height:140px; padding-top:10px;">${savBars}</div>
            <div class="muted" style="font-size:0.78rem; margin-top:10px;">28+ strong · under 25 weak</div>
          </div>
        </div>
        ${pillarsHtml}
        ${bavGrid}
      </div>
    </div>`;
}

/* ==========================================================================
   6. DASHAS (DashasView.swift + ReferenceSplit)
   ========================================================================== */

function renderMobileDashasView(kundli) {
  const el = document.getElementById("container-dashas-mobile");
  if (!el || !kundli || !kundli.dashas) return;
  const d = kundli.dashas;
  const simple = isSimpleDepth();
  const todayIso = civilDateAt(kundli.birth_input);
  const upcomingEvents = ((kundli.life_events && kundli.life_events.events) || []).filter(e => e.date >= todayIso).slice(0, 6);
  const upcomingWindows = ((kundli.life_events && kundli.life_events.windows) || []).filter(w => w.end >= todayIso).slice(0, 2);
  const milestonesHtml = !simple && (upcomingEvents.length || upcomingWindows.length) ? `
    <div class="card">
      <div class="card-header"><h3>Milestones ahead</h3><span class="card-kicker">100-year scan</span></div>
      <div class="card-body">
        ${upcomingEvents.map(e => `
          <div class="pos-list-row">
            ${planetGlyphHtml(e.planet, 26)}
            <div class="pos-list-main">
              <div style="font-weight:600; font-size:0.9rem;">${escapeHtml(e.title)}</div>
              <div class="muted" style="font-size:0.78rem;">${escapeHtml(e.date)} · age ${Number(e.age || 0).toFixed(1)}${e.passes > 1 ? ` · ${e.passes} passes until ${escapeHtml(e.end_date)}` : ""}</div>
              <div style="font-size:0.78rem; color:var(--text-faint);">${escapeHtml(e.note || "")}</div>
            </div>
          </div>`).join("")}
        ${upcomingWindows.map(w => `
          <div class="pos-list-row">
            ${planetGlyphHtml("Saturn", 26)}
            <div class="pos-list-main">
              <div style="font-weight:600; font-size:0.9rem;">${escapeHtml(w.title || "Sade Sati")}</div>
              <div class="muted" style="font-size:0.78rem;">${escapeHtml(w.start)} → ${escapeHtml(w.end)}</div>
            </div>
          </div>`).join("")}
      </div>
    </div>` : "";

  el.innerHTML = `<div id="period-tables"></div>
    <div class="card gap-top"><div class="card-body">${renderChapterTapeHtml(kundli)}</div></div>
    <div class="gap-top">${milestonesHtml}</div>`;
  renderPeriodTables(d, el.querySelector("#period-tables"));
}

/* ==========================================================================
   7. DAILY PANCHANG (AstroSage Parity: Any Date & City, Choghadiya, Hora, Lagna)
   ========================================================================== */

function fmtClockFromEpochSec(sec, tzOffsetHours) {
  const d = new Date((sec + tzOffsetHours * 3600) * 1000);
  return `${String(d.getUTCHours()).padStart(2, "0")}:${String(d.getUTCMinutes()).padStart(2, "0")}`;
}

function fmtClockFromEpochMs(ms, tzOffsetHours) {
  return fmtClockFromEpochSec(Math.round(ms / 1000), tzOffsetHours);
}

async function loadAndRenderAlmanac(kundli) {
  const container = document.getElementById("container-almanac");
  if (!container || !kundli) return;
  const b = kundli.birth_input;
  if (!almanacState.date) almanacState.date = civilDateAt(almanacState.city || b);
  if (!almanacState.city) {
    almanacState.city = {
      place: b.place || "Pune, India",
      lat: b.lat,
      lon: b.lon,
      tz_offset: b.tz_offset,
      time_zone: b.time_zone
    };
  }
  const [yr, mo, dy] = almanacState.date.split("-").map(Number);
  const c = almanacState.city;
  const payload = {
    year: yr, month: mo, day: dy, hour: 12, minute: 0, second: 0,
    lat: c.lat, lon: c.lon,
    ayanamsa: b.ayanamsa || "lahiri", node_type: b.node_type || "mean",
    moon_nakshatra_index: kundli.planets.Moon.nakshatra_index,
    moon_sign_index: kundli.planets.Moon.sign_index
  };
  if (c.time_zone) payload.time_zone = c.time_zone;
  else payload.tz_offset = c.tz_offset;

  const request = almanacState.request = Symbol();
  try {
    const res = await Store.post("/api/almanac", payload, currentProfileId, c);
    if (!res.ok) throw new Error((await res.json()).error || "Almanac error");
    const result = await res.json();
    if (request !== almanacState.request || kundli !== currentKundli) return;
    almanacState.data = result;
    drawAlmanacDom(kundli);
  } catch (err) {
    if (request !== almanacState.request || kundli !== currentKundli) return;
    container.innerHTML = `<div class="card"><div class="card-body">${escapeHtml(err.message)}</div></div>`;
  }
}

function shiftAlmanacDays(delta) {
  const d = parseISODate(almanacState.date || new Date().toISOString().slice(0, 10));
  d.setDate(d.getDate() + delta);
  almanacState.date = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
  loadAndRenderAlmanac(currentKundli);
}

function drawAlmanacDom(kundli) {
  const container = document.getElementById("container-almanac");
  const data = almanacState.data;
  if (!container || !data) return;
  const c = almanacState.city;
  const tz = data.sunrise_chart.tz_offset;
  const p = data.panchang || {};
  const w = data.windows || {};
  const moon = data.sunrise_chart.planets.Moon || {};

  const qualityBadge = (q) => {
    const map = {
      auspicious: ["var(--success)", "Auspicious"],
      good: ["var(--matcha-dark)", "Good"],
      caution: ["var(--danger)", "Caution"]
    };
    const [col, txt] = map[q] || ["var(--text-muted)", q];
    return `<span style="color:${col}; font-weight:600; font-size:0.78rem;">${txt}</span>`;
  };

  const dayChog = (data.choghadiya || []).filter(s => !s.is_night);
  const nightChog = (data.choghadiya || []).filter(s => s.is_night);

  container.innerHTML = `
    <div class="card" style="margin-bottom:16px;">
      <div class="card-body" style="display:flex; flex-wrap:wrap; gap:12px; align-items:flex-end;">
        <div>
          <label class="ios-eyebrow" for="alm-date" style="display:block;">Date</label>
          <input id="alm-date" type="date" class="ob-input" style="min-height:38px; padding:6px 10px;" min="1850-01-01" max="2049-12-31" value="${almanacState.date}">
        </div>
        <div style="display:flex; gap:6px;">
          <button type="button" class="topbar-pill-btn" onclick="shiftAlmanacDays(-1)">← Prev</button>
          <button type="button" class="topbar-pill-btn" onclick="almanacState.date = civilDateAt(almanacState.city); loadAndRenderAlmanac(currentKundli);">Today</button>
          <button type="button" class="topbar-pill-btn" onclick="shiftAlmanacDays(1)">Next →</button>
        </div>
        <div class="autocomplete-container" style="flex:1 1 220px; position:relative;">
          <label class="ios-eyebrow" for="alm-city" style="display:block;">City</label>
          <input id="alm-city" type="text" class="ob-input" style="min-height:38px; padding:6px 10px;" placeholder="Search any city…" value="${escapeHtml(c.place || "")}">
          <div id="alm-city-dd" class="autocomplete-dropdown"></div>
        </div>
      </div>
    </div>

    <div class="ios-columns">
      <div class="ios-stack">
        <div class="card">
          <div class="card-header">
            <h3>Five limbs at sunrise</h3>
            <span class="card-kicker">${escapeHtml(w.sunrise && w.sunrise.start_label)} – ${escapeHtml(w.sunset && w.sunset.start_label)}</span>
          </div>
          <div class="card-body">
            ${[
              ["Vaar (Weekday)", p.vaar ? `${p.vaar.name} (${p.vaar.sanskrit}) · Lord ${p.vaar.lord}` : "—"],
              ["Tithi", p.tithi ? p.tithi.full_name : "—"],
              ["Nakshatra", `${moon.nakshatra} · Pada ${moon.pada}${w.nakshatra_change ? ` (enters ${w.nakshatra_change.nakshatra} at ${w.nakshatra_change.at_label})` : ""}`],
              ["Yoga", p.yoga && p.yoga.name],
              ["Karana", p.karana && p.karana.name],
              ["Sunrise · Sunset", `${w.sunrise.start_label} · ${w.sunset.start_label} (next sunrise ${w.next_sunrise.start_label})`],
              ["Abhijit Muhurta", w.abhijit && w.abhijit.observed ? `${w.abhijit.start_label} – ${w.abhijit.end_label}` : "Not observed"],
              ["Rahu Kaal", w.rahu_kaal ? `${w.rahu_kaal.start_label} – ${w.rahu_kaal.end_label}` : "—"],
              ["Yamaganda", w.yamaganda ? `${w.yamaganda.start_label} – ${w.yamaganda.end_label}` : "—"],
              ["Gulika Kaal", w.gulika ? `${w.gulika.start_label} – ${w.gulika.end_label}` : "—"]
            ].map(([k, v]) => `
              <div style="display:flex; justify-content:space-between; gap:12px; padding:7px 0; border-bottom:1px solid var(--border-light); font-size:0.88rem;">
                <span class="muted">${escapeHtml(k)}</span>
                <span style="text-align:right; font-weight:500;">${escapeHtml(v || "—")}</span>
              </div>`).join("")}
          </div>
        </div>

        <div class="card">
          <div class="card-header"><h3>Choghadiya Muhurta</h3><span class="card-kicker">8 Day · 8 Night</span></div>
          <div class="card-body">
            <div class="ios-eyebrow">Day Choghadiya (Sunrise → Sunset)</div>
            ${dayChog.map(s => `
              <div class="pos-list-row" style="align-items:center;">
                ${planetGlyphHtml(s.ruler, 22)}
                <div style="flex:1;">
                  <strong>${escapeHtml(s.name)}</strong> <span class="muted" style="font-size:0.78rem;">· ${escapeHtml(s.ruler)}</span>
                </div>
                ${qualityBadge(s.quality)}
                <span class="muted" style="font-size:0.82rem; font-variant-numeric:tabular-nums; min-width:96px; text-align:right;">${fmtClockFromEpochMs(s.start, tz)} – ${fmtClockFromEpochMs(s.end, tz)}</span>
              </div>`).join("")}
            <div class="ios-eyebrow" style="margin-top:14px;">Night Choghadiya (Sunset → Next Sunrise)</div>
            ${nightChog.map(s => `
              <div class="pos-list-row" style="align-items:center;">
                ${planetGlyphHtml(s.ruler, 22)}
                <div style="flex:1;">
                  <strong>${escapeHtml(s.name)}</strong> <span class="muted" style="font-size:0.78rem;">· ${escapeHtml(s.ruler)}</span>
                </div>
                ${qualityBadge(s.quality)}
                <span class="muted" style="font-size:0.82rem; font-variant-numeric:tabular-nums; min-width:96px; text-align:right;">${fmtClockFromEpochMs(s.start, tz)} – ${fmtClockFromEpochMs(s.end, tz)}</span>
              </div>`).join("")}
          </div>
        </div>
      </div>

      <div class="ios-stack">
        ${renderInteractiveChartBlock({
          containerId: "almanac-sunrise-chart",
          varga: Object.assign({}, data.sunrise_chart.vargas.D1, { title: "Sunrise Kundli" }),
          rawPlanets: data.sunrise_chart.planets,
          selectedPlanet: almanacState.selectedPlanet,
          headerRightHtml: chartStyleMiniToggleHtml("drawAlmanacDom(currentKundli)")
        })}

        <div class="card">
          <div class="card-header"><h3>Lagna timetable</h3><span class="card-kicker">Exact rising windows</span></div>
          <div class="card-body">
            ${(data.rising || []).map(r => `
              <div class="pos-list-row" style="align-items:center;">
                <span style="width:24px; text-align:center; color:var(--matcha-dark);">${SIGN_GLYPHS[r.sign_index] || ""}</span>
                <strong style="flex:1; font-size:0.9rem;">${escapeHtml(r.sign)} Lagna</strong>
                <span class="muted" style="font-size:0.84rem; font-variant-numeric:tabular-nums;">${fmtClockFromEpochSec(r.start, tz)} – ${fmtClockFromEpochSec(r.end, tz)}</span>
              </div>`).join("")}
          </div>
        </div>

        <details class="card" style="padding:14px 18px;">
          <summary style="font-family:var(--font-serif); font-weight:600; cursor:pointer;">All 24 Planetary Horas</summary>
          <div style="margin-top:10px;">
            ${(w.horas || []).map(h => `
              <div class="pos-list-row" style="align-items:center;">
                ${planetGlyphHtml(h.ruler, 20)}
                <strong style="font-size:0.86rem;">${escapeHtml(h.ruler)}</strong>
                <span class="muted" style="flex:1; font-size:0.78rem; margin-left:6px;">${escapeHtml(h.quality || "")}</span>
                <span class="muted" style="font-size:0.8rem; font-variant-numeric:tabular-nums;">${escapeHtml(h.start_label)} – ${escapeHtml(h.end_label)}</span>
              </div>`).join("")}
          </div>
        </details>
      </div>
    </div>`;

  const dateInput = document.getElementById("alm-date");
  if (dateInput) dateInput.onchange = () => {
    if (dateInput.value) {
      almanacState.date = dateInput.value;
      loadAndRenderAlmanac(currentKundli);
    }
  };
  setupCityAutocomplete("alm-city", "alm-city-dd", (picked) => {
    if (picked) {
      almanacState.city = {
        place: [picked.name, picked.state, picked.country].filter(Boolean).join(", "),
        lat: picked.lat,
        lon: picked.lon,
        time_zone: picked.time_zone
      };
      loadAndRenderAlmanac(currentKundli);
    }
  });
  bindInteractiveChartClicks(document.getElementById("almanac-sunrise-chart"), () => almanacState.selectedPlanet, (p) => {
    almanacState.selectedPlanet = p;
    drawAlmanacDom(kundli);
  });
}

/* ==========================================================================
   8. TRANSITS · GOCHAR (AstroSage Parity: Any-Date Sky + Moon/Ascendant Gochar)
   ========================================================================== */

const SUPPORTIVE_GOCHAR_FROM_MOON = {
  Sun: [3, 6, 10, 11],
  Moon: [1, 3, 6, 7, 10, 11],
  Mars: [3, 6, 11],
  Mercury: [2, 4, 6, 8, 10, 11],
  Jupiter: [2, 5, 7, 9, 11],
  Venus: [1, 2, 3, 4, 5, 8, 9, 11, 12],
  Saturn: [3, 6, 11],
  Rahu: [3, 6, 10, 11],
  Ketu: [3, 6, 11]
};

// The Gochar table and sky chart are calculated together by AstralEngine. These
// views only re-count the same whole signs; they never calculate the planets.
function transitReferenceChart(sky, kind, natalSignIndex) {
  const base = sky.vargas.D1;
  if (kind === "sky") return Object.assign({}, base, {
    title: "Transit sky",
    description: "Rising sign at the birth location for the selected moment."
  });
  const houses = {}, placements = {};
  for (let house = 1; house <= 12; house++) {
    const sign = (natalSignIndex + house - 1) % 12;
    houses[house] = { sign: SIGN_NAMES[sign], sign_index: sign, planets: [] };
  }
  for (const name of CHART_BODIES) {
    const placement = base.placements[name];
    if (!placement) continue;
    const house = (placement.sign_index - natalSignIndex + 12) % 12 + 1;
    placements[name] = Object.assign({}, placement, { house });
    houses[house].planets.push(name);
  }
  return {
    code: "D1", title: kind === "moon" ? "From Moon" : "From Rising",
    description: kind === "moon" ? "Your natal Moon sign is house 1." : "Your natal Ascendant sign is house 1.",
    reference_kind: kind === "moon" ? "moon" : "natal_ascendant",
    ascendant_sign: SIGN_NAMES[natalSignIndex], ascendant_sign_index: natalSignIndex,
    houses, placements
  };
}

function localTransitDateTime(date = new Date()) {
  return new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0, 16);
}

function transitDateError(value) {
  const date = new Date(value);
  if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(value) ||
      !Number.isFinite(date.getTime()) || localTransitDateTime(date) !== value) {
    return "Choose a valid local date and time. The clocks may have skipped this time.";
  }
  if (value < "1850-01-01T00:00" || value > "2049-12-31T23:59") {
    return "Choose a date between 1850 and 2049.";
  }
  return "";
}

async function loadAndRenderTransits(kundli) {
  const container = document.getElementById("container-transits-view");
  if (!container || !kundli) return;
  if (!transitsState.dateTime) transitsState.dateTime = localTransitDateTime();
  const dateTime = transitsState.dateTime;
  const request = transitsState.request = Symbol();
  transitsState.data = null;
  transitsState.error = transitDateError(dateTime);
  transitsState.loading = !transitsState.error;
  drawTransitsDom(kundli);
  if (transitsState.error) return;

  const localMoment = new Date(dateTime);
  const asOfSec = Math.round(localMoment.getTime() / 1000);
  const payload = Object.assign({}, kundli.birth_input, {
    as_of: asOfSec, transit_tz_offset: -localMoment.getTimezoneOffset() / 60
  });
  try {
    const res = await fetch("/api/transit-snapshot", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload)
    });
    if (!res.ok) {
      const result = await res.json().catch(() => ({}));
      throw new Error(result.error || "Transit calculation failed");
    }
    const result = await res.json();
    if (!result.sky_chart?.vargas?.D1 || !result.transits?.transits)
      throw new Error("The transit calculation returned no chart.");
    if (request !== transitsState.request || kundli !== currentKundli) return;
    transitsState.data = result;
    transitsState.loading = false;
    drawTransitsDom(kundli);
  } catch (err) {
    if (request !== transitsState.request || kundli !== currentKundli) return;
    transitsState.loading = false;
    transitsState.error = err.message || "Transit calculation failed. Please try again.";
    drawTransitsDom(kundli);
  }
}

function shiftTransitsDays(days) {
  let cur = transitsState.dateTime ? new Date(transitsState.dateTime) : new Date();
  if (!Number.isFinite(cur.getTime())) cur = new Date();
  cur.setDate(cur.getDate() + days);
  transitsState.dateTime = localTransitDateTime(cur);
  loadAndRenderTransits(currentKundli);
}

function setTransitReference(kind) {
  if (!["moon", "ascendant", "sky"].includes(kind)) return;
  transitsState.reference = kind;
  if (transitsState.selectedPlanet === "Ascendant" && kind !== "sky") transitsState.selectedPlanet = null;
  drawTransitsDom(currentKundli);
  document.querySelector(`[data-transit-reference="${kind}"]`)?.focus({ preventScroll: true });
}

function selectTransitPlanet(name) {
  if (!CHART_BODIES.includes(name)) return;
  transitsState.selectedPlanet = transitsState.selectedPlanet === name ? null : name;
  drawTransitsDom(currentKundli);
  document.getElementById(`tr-row-${name}`)?.focus({ preventScroll: true });
}

function drawTransitsDom(kundli) {
  const container = document.getElementById("container-transits-view");
  const data = transitsState.data;
  if (!container || !kundli) return;
  const natalMoon = kundli.planets.Moon;
  const natalAsc = kundli.ascendant;
  const birth = kundli.birth_input || {};
  const birthAccuracy = Store.getProfile(currentProfileId)?.timeAccuracy || "exact";
  const unknownBirthTime = birthAccuracy === "unknown";
  if (unknownBirthTime && transitsState.reference === "ascendant") transitsState.reference = "moon";
  const moonDegree = natalMoon.degree_in_sign;
  const nearMoonBoundary = Number.isFinite(moonDegree) && Math.min(moonDegree, 30 - moonDegree) <= 1;
  const cuspCaveat = nearMoonBoundary ? "The calculated natal Moon is within 1° of a sign boundary; a different birth time could alter this reference." : "";
  const timeCaveat = unknownBirthTime
    ? "Birth time is unknown: the natal Moon sign and its houses use the noon estimate and may differ if the Moon changed signs that day. Rising houses cannot be established."
    : birthAccuracy === "approx" ? "Birth time is approximate: natal Moon and Rising houses may change if a sign boundary is crossed." : "";
  const differentConvention = (birth.ayanamsa || "lahiri") !== "lahiri" || (birth.node_type || "mean") !== "mean";
  const canInterpretTransit = !unknownBirthTime && !differentConvention && !(birthAccuracy === "approx" && nearMoonBoundary);
  const birthConvention = escapeHtml((birth.ayanamsa || "lahiri").replaceAll("_", " ")) + " · " + escapeHtml(birth.node_type || "mean") + " nodes";

  const controls = `
    <div class="card" style="margin-bottom:16px;">
      <div class="card-body" style="display:flex; flex-wrap:wrap; gap:12px; align-items:flex-end;">
        <div style="max-width:100%;">
          <label class="ios-eyebrow" for="tr-dt" style="display:block;">Transit moment · ${escapeHtml(Intl.DateTimeFormat().resolvedOptions().timeZone || "local time")}</label>
          <input id="tr-dt" type="datetime-local" class="ob-input" style="min-height:44px; padding:6px 10px; max-width:100%;" min="1850-01-01T00:00" max="2049-12-31T23:59" value="${escapeHtml(transitsState.dateTime)}">
        </div>
        <div style="display:flex; flex-wrap:wrap; gap:6px;">
          <button type="button" class="topbar-pill-btn" onclick="shiftTransitsDays(-7)" aria-label="Previous week">−7d</button>
          <button type="button" class="topbar-pill-btn" onclick="shiftTransitsDays(-1)" aria-label="Previous day">−1d</button>
          <button type="button" class="topbar-pill-btn" onclick="transitsState.dateTime=null; loadAndRenderTransits(currentKundli);">Now</button>
          <button type="button" class="topbar-pill-btn" onclick="shiftTransitsDays(1)" aria-label="Next day">+1d</button>
          <button type="button" class="topbar-pill-btn" onclick="shiftTransitsDays(7)" aria-label="Next week">+7d</button>
        </div>
        <div style="width:100%; font-size:.78rem;" class="muted">Sidereal Lahiri · mean nodes. Your birth chart stays unchanged.${differentConvention ? ` Natal reference signs use your saved settings (${birthConvention}); this is a cross-convention comparison.` : ""}${[timeCaveat, cuspCaveat].filter(Boolean).map(note => `<br>${escapeHtml(note)}`).join("")}</div>
      </div>
    </div>`;

  if (!data) {
    container.innerHTML = controls + (transitsState.error
      ? `<div class="card"><div class="card-body"><p role="alert">${escapeHtml(transitsState.error)}</p><button type="button" class="topbar-pill-btn" onclick="loadAndRenderTransits(currentKundli)">Try again</button></div></div>`
      : `<div class="card"><div class="card-body loading-line" role="status">Calculating the sky for this moment…</div></div>`);
  } else {
    const trMap = data.transits.transits;
    const insights = data.transits.insights || [];
    const sky = data.sky_chart;
    const isSky = transitsState.reference === "sky";
    const natalRef = transitsState.reference === "moon" ? natalMoon : natalAsc;
    const chart = transitReferenceChart(sky, transitsState.reference, natalRef.sign_index);
    const options = [["moon", "From Moon"], ["ascendant", "From Rising"], ["sky", "Actual sky"]];
    const timeLabel = new Date(data.transits.timestamp).toLocaleString(undefined, {
      dateStyle: "medium", timeStyle: "short"
    });
    const utcLabel = new Date(data.transits.timestamp).toISOString().slice(0, 16).replace("T", " ") + " UTC";
    container.innerHTML = controls + `
      <div class="ios-columns">
        <div class="ios-stack">
          <div class="card">
            <div class="card-body">
              <div class="ios-eyebrow">Count houses from</div>
              <div class="ios-segmented" role="group" aria-label="Transit chart reference">
                ${options.map(([kind, label]) => `<button type="button" class="seg-option ${transitsState.reference === kind ? "active" : ""}" data-transit-reference="${kind}" aria-pressed="${transitsState.reference === kind}" ${unknownBirthTime && kind === "ascendant" ? 'disabled title="Birth time is unknown"' : ""} style="padding:9px 5px;white-space:normal;" onclick="setTransitReference('${kind}')">${label}</button>`).join("")}
              </div>
              <p class="muted" style="font-size:.78rem;margin:10px 0 0;">${isSky ? `Moment at ${escapeHtml(birth.place || "birth location")} · ${escapeHtml(timeLabel)}` : `Natal ${transitsState.reference === "moon" ? "Moon (Chandra Rashi)" : "Ascendant"}: ${escapeHtml(natalRef.sign)} · ${escapeHtml(timeLabel)}`}<br>${escapeHtml(utcLabel)}</p>
            </div>
          </div>
          ${renderInteractiveChartBlock({
            containerId: "transits-sky-chart", varga: chart,
            rawPlanets: sky.planets, selectedPlanet: transitsState.selectedPlanet,
            headerRightHtml: chartStyleMiniToggleHtml("drawTransitsDom(currentKundli)")
          })}
          ${insights.length && canInterpretTransit ? `
            <div class="card">
              <div class="card-header"><h3>Traditional transit themes</h3></div>
              <div class="card-body" style="display:grid; gap:10px;">
                <p class="muted" style="font-size:.78rem;margin:0;">These are Jyotish traditions, not predictions or guarantees.</p>
                ${insights.map(line => `<div style="font-size:0.9rem; padding-left:11px; border-left:2px solid var(--matcha-pale);">${escapeHtml(line)}</div>`).join("")}
              </div>
            </div>` : ""}
        </div>
        <div class="ios-stack">
          <div class="card">
            <div class="card-header"><h3>Gochar positions</h3></div>
            <div class="card-body">
              <p class="muted" style="font-size:.82rem;margin:0 0 10px;">Natal Moon: <strong>${escapeHtml(natalMoon.sign)}</strong>${unknownBirthTime ? " (noon estimate) · Rising: unknown" : ` · Rising: <strong>${escapeHtml(natalAsc.sign)}</strong>`}</p>
              ${CHART_BODIES.filter(p => trMap[p]).map(name => {
                const t = trMap[name];
                const sp = sky.planets[name] || {};
                const supportive = canInterpretTransit && (SUPPORTIVE_GOCHAR_FROM_MOON[name] || []).includes(t.house_from_moon);
                const selected = transitsState.selectedPlanet === name;
                return `
                  <button type="button" id="tr-row-${name}" aria-pressed="${selected}" class="pos-list-row" style="width:100%; text-align:left; color:inherit; font-family:inherit; background:${selected ? "var(--bg-secondary)" : "transparent"}; border:none; border-top:1px solid var(--border-light); cursor:pointer;" onclick="selectTransitPlanet('${name}')">
                    ${planetGlyphHtml(name, 26)}
                    <div class="pos-list-main">
                      <div class="pos-list-top">
                        <strong>${escapeHtml(name)}${t.retrograde && name !== "Rahu" && name !== "Ketu" ? " ᴿ" : ""}</strong>
                        <span style="font-variant-numeric:tabular-nums;">${escapeHtml(t.sign)} ${escapeHtml(t.dms)}</span>
                      </div>
                      <div class="pos-list-sub" style="flex-wrap:wrap;">
                        <span><strong style="color:${supportive ? "var(--success)" : "var(--text-muted)"}">${ordinal(t.house_from_moon)} from Moon${supportive ? " ✓" : ""}</strong>${unknownBirthTime ? "" : ` · ${ordinal(t.house_from_asc)} from Rising`}</span>
                        <span>${escapeHtml(sp.nakshatra || "")}${sp.pada ? ` ${sp.pada}` : ""}</span>
                      </div>
                    </div>
                  </button>`;
              }).join("")}
              <div class="muted" style="font-size:0.75rem; margin-top:10px;">${unknownBirthTime ? "These Moon-relative houses are estimates at the assumed noon." : !canInterpretTransit ? "Traditional themes are withheld when the reference is uncertain or conventions differ." : "✓ denotes a traditionally supportive whole-sign Gochar house, counted from your natal Moon. No event is guaranteed."}</div>
            </div>
          </div>
        </div>
      </div>`;
  }

  const dtInput = document.getElementById("tr-dt");
  if (dtInput) dtInput.onchange = () => {
    if (dtInput.value) {
      transitsState.dateTime = dtInput.value;
      loadAndRenderTransits(currentKundli);
    }
  };
  if (data) bindInteractiveChartClicks(document.getElementById("transits-sky-chart"), () => transitsState.selectedPlanet, (p) => {
    transitsState.selectedPlanet = p;
    drawTransitsDom(kundli);
  });
}

/* ==========================================================================
   9. ANNUAL CHART · VARSHAPHAL (AstroSage Parity: Solar Return + Muntha)
   ========================================================================== */

const MUNTHA_NOTES = {
  1: "Self-direction, vitality and fresh personal initiative take center stage this year.",
  2: "Focus gathers around resources, savings, voice and family responsibilities.",
  3: "Effort, short travels, siblings, writing and practical courage stand out.",
  4: "Home, property, domestic peace and inner grounding shape the year.",
  5: "Creative work, study, children and discerning judgment carry momentum.",
  6: "Service, daily discipline, health routines and steady problem-solving ask for care.",
  7: "Partnerships, agreements and public dealings carry weight.",
  8: "Shared finances, research, transitions and letting go of outworn obligations.",
  9: "Longer horizons, teachers, travel and principled direction open up.",
  10: "Career visibility, leadership, reputation and concrete execution lead the year.",
  11: "Gains, alliances, community networks and realized aims come forward.",
  12: "Quiet preparation, rest, distant places and clearing space before a new cycle."
};

async function loadAndRenderVarshaphal(kundli) {
  const container = document.getElementById("container-varshaphal");
  if (!container || !kundli) return;
  const b = kundli.birth_input;
  if (varshaState.year < b.year) varshaState.year = Math.max(b.year, new Date().getFullYear());
  if (varshaState.year > 2049) varshaState.year = 2049;

  const payload = Object.assign({}, b, { return_year: varshaState.year });
  if (!varshaState.city && b.time_zone) payload.return_time_zone = b.time_zone;
  if (varshaState.city) {
    payload.return_lat = varshaState.city.lat;
    payload.return_lon = varshaState.city.lon;
    payload.return_place = varshaState.city.place;
    if (varshaState.city.time_zone) payload.return_time_zone = varshaState.city.time_zone;
    else if (varshaState.city.tz_offset != null) payload.return_tz_offset = varshaState.city.tz_offset;
  }

  const request = varshaState.request = Symbol();
  try {
    const res = await Store.post("/api/solar-return", payload, currentProfileId, b);
    if (!res.ok) throw new Error((await res.json()).error || "Solar return calculation failed");
    const result = await res.json();
    if (request !== varshaState.request || kundli !== currentKundli) return;
    varshaState.data = result;
    drawVarshaphalDom(kundli);
  } catch (err) {
    if (request !== varshaState.request || kundli !== currentKundli) return;
    container.innerHTML = `<div class="card"><div class="card-body">${escapeHtml(err.message)}</div></div>`;
  }
}

function drawVarshaphalDom(kundli) {
  const container = document.getElementById("container-varshaphal");
  const data = varshaState.data;
  if (!container || !data || !kundli) return;
  const vc = data.chart;
  const bi = vc.birth_input;
  const pad = n => String(n).padStart(2, "0");
  const returnStamp = `${bi.day} ${MONTHS_SHORT[(bi.month || 1) - 1]} ${bi.year} · ${pad(bi.hour)}:${pad(bi.minute)}:${pad(bi.second || 0)}`;
  const activeVarga = vc.vargas[varshaState.varga] || vc.vargas.D1;

  const years = [];
  for (let y = kundli.birth_input.year; y <= 2049; y++) years.push(y);

  container.innerHTML = `
    <div class="card" style="margin-bottom:16px;">
      <div class="card-body" style="display:flex; flex-wrap:wrap; gap:12px; align-items:flex-end;">
        <div>
          <label class="ios-eyebrow" for="vp-year" style="display:block;">Solar return year</label>
          <select id="vp-year" class="ob-input" style="min-height:38px; padding:6px 12px;">
            ${years.map(y => `<option value="${y}" ${y === data.return_year ? "selected" : ""}>${y} (Age ${y - kundli.birth_input.year})</option>`).join("")}
          </select>
        </div>
        <div style="display:flex; gap:6px;">
          <button type="button" class="topbar-pill-btn" onclick="varshaState.year = Math.max(${kundli.birth_input.year}, varshaState.year - 1); loadAndRenderVarshaphal(currentKundli);">−1 yr</button>
          <button type="button" class="topbar-pill-btn" onclick="varshaState.year = new Date().getFullYear(); loadAndRenderVarshaphal(currentKundli);">This year</button>
          <button type="button" class="topbar-pill-btn" onclick="varshaState.year = Math.min(2049, varshaState.year + 1); loadAndRenderVarshaphal(currentKundli);">+1 yr</button>
        </div>
        <div class="autocomplete-container" style="flex:1 1 220px; position:relative;">
          <label class="ios-eyebrow" for="vp-city" style="display:block;">Return location (optional relocation)</label>
          <input id="vp-city" type="text" class="ob-input" style="min-height:38px; padding:6px 10px;" placeholder="Birthplace (${escapeHtml((kundli.birth_input.place || "").split(",")[0])})" value="${escapeHtml((varshaState.city && varshaState.city.place) || "")}">
          <div id="vp-city-dd" class="autocomplete-dropdown"></div>
        </div>
      </div>
    </div>

    <div class="ios-columns">
      <div class="ios-stack">
        <div class="night" style="padding:18px 20px;">
          <div class="ios-eyebrow" style="color:var(--gold);">Varshaphal · ${data.return_year}–${data.return_year + 1}</div>
          <div style="font-family:var(--font-serif); font-size:1.5rem; font-weight:600; color:var(--night-ink);">${escapeHtml(vc.ascendant.sign)} annual rising</div>
          <div style="font-size:0.84rem; color:rgba(239,235,223,0.8); margin-top:3px;">Exact Sun return: ${escapeHtml(returnStamp)} · ${escapeHtml(bi.place || kundli.birth_input.place || "")}</div>
          <div style="margin-top:12px; padding-top:10px; border-top:1px solid rgba(239,235,223,0.14);">
            <strong style="color:var(--gold);">Muntha in ${escapeHtml(data.muntha_sign)} · ${ordinal(data.muntha_house)} house</strong>
            <div style="font-size:0.84rem; color:rgba(239,235,223,0.86); margin-top:3px;">${escapeHtml(MUNTHA_NOTES[data.muntha_house] || "")}</div>
          </div>
        </div>

        ${renderInteractiveChartBlock({
          containerId: "varsha-chart-card",
          varga: Object.assign({}, activeVarga, { title: `Annual ${activeVarga.title}` }),
          rawPlanets: vc.planets,
          selectedPlanet: varshaState.selectedPlanet,
          headerRightHtml: `
            <div class="ios-segmented">
              <button type="button" class="seg-option ${varshaState.varga === "D1" ? "active" : ""}" onclick="varshaState.varga='D1'; drawVarshaphalDom(currentKundli);">D1</button>
              <button type="button" class="seg-option ${varshaState.varga === "D9" ? "active" : ""}" onclick="varshaState.varga='D9'; drawVarshaphalDom(currentKundli);">D9</button>
            </div>
            ${chartStyleMiniToggleHtml("drawVarshaphalDom(currentKundli)")}`
        })}
      </div>

      <div class="ios-stack">
        ${renderIosPositionsCard(vc, "D1")}
      </div>
    </div>`;

  const yrSel = document.getElementById("vp-year");
  if (yrSel) yrSel.onchange = () => {
    varshaState.year = Number(yrSel.value);
    loadAndRenderVarshaphal(currentKundli);
  };
  setupCityAutocomplete("vp-city", "vp-city-dd", (picked) => {
    if (picked) {
      varshaState.city = {
        place: [picked.name, picked.state, picked.country].filter(Boolean).join(", "),
        lat: picked.lat,
        lon: picked.lon,
        time_zone: picked.time_zone
      };
      loadAndRenderVarshaphal(currentKundli);
    }
  });
  bindInteractiveChartClicks(document.getElementById("varsha-chart-card"), () => varshaState.selectedPlanet, (p) => {
    varshaState.selectedPlanet = p;
    drawVarshaphalDom(kundli);
  });
}

/* ==========================================================================
   10. PEOPLE & SETTINGS POPOVER + PEOPLE SCREEN + FULL-SCREEN CANVAS
   ========================================================================== */

function renderPeopleView() {
  const el = document.getElementById("container-people");
  if (!el) return;
  const list = Store.profiles();
  const pad = n => String(n).padStart(2, "0");

  el.innerHTML = `
    <div class="ios-columns">
      <div class="ios-stack">
        <div class="card">
          <div class="card-header">
            <h3>Library</h3>
            <button type="button" class="topbar-pill-btn" onclick="openOnboarding('add')">+ Add a person</button>
          </div>
          <div class="card-body">
            ${list.length ? list.map(p => {
              const b = p.birth || {};
              const isAct = p.id === currentProfileId;
              return `
                <div class="pos-list-row saved-row">
                  <span class="person-avatar" style="width:36px;height:36px;border-radius:50%;background:var(--matcha-pale);color:var(--matcha-dark);display:grid;place-items:center;font-weight:700;">
                    ${escapeHtml((p.name || "?").charAt(0).toUpperCase())}
                  </span>
                  <div style="flex:1; min-width:0;">
                    <div style="display:flex; align-items:center; gap:8px;">
                      <strong style="font-size:0.98rem;">${escapeHtml(p.name)}</strong>
                      ${isAct ? '<span class="chip-btn active" style="padding:2px 8px; font-size:0.68rem;">Active</span>' : ""}
                    </div>
                    <div class="muted" style="font-size:0.8rem;">${b.day} ${MONTHS_SHORT[(b.month || 1) - 1]} ${b.year} · ${pad(b.hour)}:${pad(b.minute)} · ${escapeHtml((b.place || "").split(",")[0])}</div>
                    <small class="muted">${Store.readChart(p.id, profileToPayload(p), REQUIRED_ENGINE_VERSION) ? "Chart saved" : "Birth details saved"}</small>
                  </div>
                  <div style="display:flex; gap:6px;">
                    <button type="button" class="topbar-pill-btn" onclick="openSavedChart('${p.id}')">Open</button>
                    <button type="button" class="topbar-pill-btn" onclick="openOnboarding('edit', '${p.id}')">Edit</button>
                    <button type="button" class="topbar-pill-btn" style="color:var(--danger);" onclick="confirmRemoveProfile('${p.id}')">Remove</button>
                  </div>
                </div>`;
            }).join("") : `<p class="muted">No saved charts yet. Add your birth details to save them locally in this browser.</p>`}
          </div>
        </div>
      </div>

      <div class="ios-stack">
        <div class="card">
          <div class="card-header"><h3>On this browser</h3></div>
          <div class="card-body ios-stack">
            <p>Opening a saved chart refreshes its current periods. A saved copy is available if the calculation server is temporarily offline.</p>
            <p>Clearing site data removes saved charts. Other browsers and devices have separate libraries.</p>
            <button type="button" class="topbar-pill-btn" onclick="document.getElementById('btn-settings').click()">Chart settings</button>
          </div>
        </div>
      </div>
    </div>`;
}

async function openSavedChart(id) {
  if (await activateProfile(id)) location.hash = "chart";
}

function confirmRemoveProfile(id) {
  const p = Store.getProfile(id);
  if (!p) return;
  if (!confirm(`Remove ${p.name} from saved charts on this device?`)) return;
  Store.deleteProfile(id);
  const next = Store.activeProfile();
  if (next) activateProfile(next.id);
  else {
    currentKundli = null;
    currentProfileId = null;
    Store.setPref("lastView", DEFAULT_VIEW);
    location.hash = "chart";
    openOnboarding("first");
  }
  renderPeopleView();
}

function renderPersonPopover() {
  const pop = document.getElementById("person-popover");
  if (!pop) return;
  const people = Store.profiles();


  pop.innerHTML = `
    <div class="popover-section">
      <div class="popover-label">People</div>
      ${people.map(p => `
        <button type="button" class="popover-person-btn ${p.id === currentProfileId ? "active" : ""}" onclick="closePersonPopover(); activateProfile('${p.id}');">
          <span class="person-avatar" style="width:24px;height:24px;border-radius:50%;background:var(--matcha-pale);color:var(--matcha-dark);display:grid;place-items:center;font-size:0.75rem;font-weight:700;">
            ${escapeHtml((p.name || "?").charAt(0).toUpperCase())}
          </span>
          <span style="flex:1; overflow:hidden; text-overflow:ellipsis; white-space:nowrap;">${escapeHtml(p.name)}</span>
          ${p.id === currentProfileId ? '<span style="color:var(--matcha-dark);">✓</span>' : ""}
        </button>`).join("")}
      <div class="popover-actions">
        <button type="button" onclick="closePersonPopover(); openOnboarding(currentProfileId ? 'edit' : 'add', currentProfileId);">
          ${currentProfileId ? "Edit birth details" : "Save chart"}
        </button>
        <button type="button" onclick="closePersonPopover(); openOnboarding('add');">+ Add person</button>
      </div>
    </div>

    <div class="popover-section"><a href="#people" onclick="closePersonPopover()">Saved charts →</a></div>`;
}

function openPersonPopover(anchorEl) {
  const pop = document.getElementById("person-popover");
  if (!pop || !anchorEl) return;
  if (pop.classList.contains("open")) {
    closePersonPopover();
    return;
  }
  renderPersonPopover();
  const rect = anchorEl.getBoundingClientRect();
  pop.style.top = `${Math.min(window.innerHeight - 360, rect.bottom + 8)}px`;
  pop.style.left = `${Math.max(12, Math.min(window.innerWidth - 324, rect.left))}px`;
  pop.classList.add("open");
  anchorEl.setAttribute("aria-expanded", "true");
}

function closePersonPopover() {
  const pop = document.getElementById("person-popover");
  if (pop) pop.classList.remove("open");
  ["rail-person-btn", "topbar-person-btn"].forEach(id => {
    const b = document.getElementById(id);
    if (b) b.setAttribute("aria-expanded", "false");
  });
}

function applyDepthAndThemeClasses() {
  const simple = isSimpleDepth();
  document.body.classList.toggle("depth-simple", simple);

  const theme = Store.pref("theme", "auto");
  if (theme === "dark" || theme === "light") document.documentElement.setAttribute("data-theme", theme);
  else document.documentElement.removeAttribute("data-theme");
}

function setReadingDepth(depth) {
  Store.setPref("depth", depth);
  applyDepthAndThemeClasses();
  if (depth === "simple" && currentViewId() === "gooddays") {
    location.hash = "#today";
  }
  rerenderActiveMobileViews();
  if (document.getElementById("person-popover")?.classList.contains("open")) renderPersonPopover();
}

function setThemeAppearance(mode) {
  Store.setPref("theme", mode);
  applyDepthAndThemeClasses();
  if (document.getElementById("person-popover")?.classList.contains("open")) renderPersonPopover();
  if (currentViewId() === "people") renderPeopleView();
}

function setGlobalChartStyle(style) {
  currentChartStyle = style;
  Store.setPref("chartStyle", style);
  rerenderActiveMobileViews();
  if (document.getElementById("person-popover")?.classList.contains("open")) renderPersonPopover();
  const dlg = document.getElementById("chart-canvas-dialog");
  if (dlg && dlg.open) renderChartCanvasInner();
}

function rerenderActiveMobileViews() {
  // Inactive tools may still contain the previous layout and depth.
  for (const key of Object.keys(lazyRenderedFor)) delete lazyRenderedFor[key];
  if (!currentKundli) return;
  renderChartHomeView(currentKundli);
  const v = currentViewId();
  lazyRenderedFor[v] = dataVersion;
  if (v === "explained") renderExplainedView(currentKundli);
  else if (v === "strength") renderStrengthMobileView(currentKundli);
  else if (v === "charts") renderAllChartsView(currentKundli);
  else if (v === "birthtime" && btState.data) btPreview(btState.offset);
  else if (v === "panchang") renderBirthPanchangView(currentKundli);
  else if (v === "dashas") renderMobileDashasView(currentKundli);
  else if (v === "almanac" && almanacState.data) drawAlmanacDom(currentKundli);
  else if (v === "transits" && transitsState.data) drawTransitsDom(currentKundli);
  else if (v === "varshaphal" && varshaState.data) drawVarshaphalDom(currentKundli);
  else if (v === "people") renderPeopleView();
  else if (v === "drishti") renderAspectIndex(document.getElementById("container-drishti"), currentKundli,
    document.querySelector('.aspect-list button[aria-pressed=true]')?.value);
}

/* Full-screen ChartCanvas (ChartCanvas.swift) */
let canvasVargaCode = "D1";
let canvasSelectedPlanet = null;
let canvasExpanded = false;
let canvasOrigin = null;
function restoreCanvasOrigin() {
  if (!canvasOrigin) return;
  const {id, scroll} = canvasOrigin;
  canvasOrigin = null;
  document.getElementById(id)?.querySelector('[aria-label="Open full screen chart"]')?.focus({preventScroll:true});
  window.scrollTo({top:scroll, behavior:"instant"});
}

function openChartCanvas(code = "D1", opener = document.activeElement) {
  if (!currentKundli) return;
  canvasVargaCode = code;
  canvasSelectedPlanet = null;
  canvasExpanded = false;
  canvasOrigin = {id: opener?.closest(".chart-diagram-card")?.id, scroll: window.scrollY};
  const dlg = document.getElementById("chart-canvas-dialog");
  if (!dlg) return;
  renderChartCanvasInner();
  document.body.classList.add("chart-canvas-open");
  dlg.showModal();
  dlg.scrollTop = 0;
}

function renderChartCanvasInner() {
  const body = document.getElementById("chart-canvas-body");
  if (!body || !currentKundli) return;
  const varga = canvasVargaCode === "CHANDRA" ? makeMoonRashiChart(currentKundli.vargas.D1) : (currentKundli.vargas[canvasVargaCode] || currentKundli.vargas.D1);
  const fn = currentChartStyle === "south" ? renderSouthIndianChart : renderNorthIndianChart;

  const expanded = canvasExpanded || !["D1","D9","CHANDRA"].includes(canvasVargaCode);
  body.innerHTML = `
    <div style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:10px; margin-bottom:12px;">
      <div>
        <strong style="font-family:var(--font-serif); font-size:1.35rem;">${escapeHtml(varga.code)} · ${escapeHtml(varga.title)}</strong>
        <span class="muted" style="font-size:0.86rem; margin-left:8px;">${escapeHtml(varga.description || "")}</span>
      </div>
      <div style="display:flex; align-items:center; gap:8px;">
        ${chartStyleMiniToggleHtml("")}

      </div>
    </div>
    ${chartTimeWarningHtml()}
    <div class="varga-strip" role="group" aria-label="Full screen divisional charts" style="margin-bottom:14px;">
      ${(expanded ? [...VARGA_CODES, "CHANDRA"] : ["D1", "D9", "CHANDRA"]).filter(c => c === "CHANDRA" ? makeMoonRashiChart(currentKundli.vargas.D1) : currentKundli.vargas[c]).map(c => `
        <button type="button" class="chip-btn ${canvasVargaCode === c ? "active" : ""}" aria-pressed="${canvasVargaCode === c}" onclick="canvasVargaCode='${c}'; canvasSelectedPlanet=null; renderChartCanvasInner(); focusChartChoice('chart-canvas-body', '[aria-pressed=true].chip-btn');">${c === "CHANDRA" ? "Chandra Rashi" : c}</button>
      `).join("")}
      <button type="button" class="chip-btn" aria-expanded="${expanded}" onclick="canvasExpanded=${!expanded}; if(!canvasExpanded && !['D1','D9','CHANDRA'].includes(canvasVargaCode)){canvasVargaCode='D1'; canvasSelectedPlanet=null;} renderChartCanvasInner(); focusChartChoice('chart-canvas-body', '.chip-btn[aria-expanded]');">${expanded ? "Fewer charts" : "More charts"}</button>
    </div>
    <div class="canvas-columns">
      <div id="canvas-svg-wrap">
        <div class="chart-svg-stage" style="max-width:520px;" data-interactive-svg="true">
          ${fn(varga, currentKundli.planets, { size: 500, selectedPlanet: canvasSelectedPlanet })}
        </div>
        <div class="chart-focus-caption" style="text-align:center;">${formatDrishtiFocusHtml(varga, canvasSelectedPlanet, currentKundli.planets)}</div>
      </div>
      <div>${renderIosPositionsCard(currentKundli, canvasVargaCode)}</div>
    </div>`;

  bindInteractiveChartClicks(document.getElementById("canvas-svg-wrap"), () => canvasSelectedPlanet, (p) => {
    canvasSelectedPlanet = p;
    renderChartCanvasInner();
  });
}
