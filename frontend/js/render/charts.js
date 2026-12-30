/**
 * Vedic Chart SVG Renderers (ported from iOS ChartDiagram.swift):
 * - North Indian (Diamond Style: fixed houses, sign numbers 1..12, subtle gold House 1)
 * - South Indian (4x4 Perimeter Style: fixed signs Pisces..Aquarius, gold corner mark on Ascendant)
 * - Per-planet contrast-verified colors (Theme.planetInks)
 * - Tap/click any planet to draw its whole-sign Drishti arcs in the planet's own color,
 *   bowed away from center with radial target glow and aspect-number pill badges.
 */

const PLANET_SHORT = {
  Sun: "Su",
  Moon: "Mo",
  Mars: "Ma",
  Mercury: "Me",
  Jupiter: "Ju",
  Venus: "Ve",
  Saturn: "Sa",
  Rahu: "Ra",
  Ketu: "Ke",
  Uranus: "Ur",
  Neptune: "Ne",
  Pluto: "Pl",
  Ascendant: "As"
};

const CHART_BODIES = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"];

const PLANET_INK_VARS = {
  Sun: "var(--p-ink-sun, #A9551A)",
  Moon: "var(--p-ink-moon, #326FA8)",
  Mars: "var(--p-ink-mars, #BF4035)",
  Mercury: "var(--p-ink-mercury, #127861)",
  Jupiter: "var(--p-ink-jupiter, #89660B)",
  Venus: "var(--p-ink-venus, #BF3577)",
  Saturn: "var(--p-ink-saturn, #3F4FA0)",
  Rahu: "var(--p-ink-rahu, #7B5BB5)",
  Ketu: "var(--p-ink-ketu, #A0522D)",
  Ascendant: "var(--p-ink-ascendant, #3F523B)"
};

const PLANET_FILL_HEX = {
  Sun: "#C8651F",
  Moon: "#4F8FCB",
  Mars: "#C9483D",
  Mercury: "#179C7D",
  Jupiter: "#B8890F",
  Venus: "#D4659A",
  Saturn: "#5B6CC6",
  Rahu: "#7B5BB5",
  Ketu: "#A0522D",
  Ascendant: "#687D61"
};

// North Indian house centers & sign-number positions on a 400x400 canvas (matching ChartDiagram.swift).
const NORTH_HOUSES = {
  1:  { cx: 200, cy: 104, numX: 200, numY: 70  },
  2:  { cx: 100, cy: 44,  numX: 100, numY: 20  },
  3:  { cx: 42,  cy: 104, numX: 20,  numY: 104 },
  4:  { cx: 104, cy: 200, numX: 70,  numY: 200 },
  5:  { cx: 42,  cy: 296, numX: 20,  numY: 296 },
  6:  { cx: 100, cy: 356, numX: 100, numY: 382 },
  7:  { cx: 200, cy: 296, numX: 200, numY: 330 },
  8:  { cx: 300, cy: 356, numX: 300, numY: 382 },
  9:  { cx: 358, cy: 296, numX: 380, numY: 296 },
  10: { cx: 296, cy: 200, numX: 330, numY: 200 },
  11: { cx: 358, cy: 104, numX: 380, numY: 104 },
  12: { cx: 300, cy: 44,  numX: 300, numY: 20  }
};

// South Indian fixed sign cells (col, row) on a 4x4 400x400 grid (Pisces=11 top-left).
const SOUTH_CELLS = {
  11: { c: 0, r: 0 }, 0:  { c: 1, r: 0 }, 1:  { c: 2, r: 0 }, 2:  { c: 3, r: 0 },
  3:  { c: 3, r: 1 }, 4:  { c: 3, r: 2 }, 5:  { c: 3, r: 3 }, 6:  { c: 2, r: 3 },
  7:  { c: 1, r: 3 }, 8:  { c: 0, r: 3 }, 9:  { c: 0, r: 2 }, 10: { c: 0, r: 1 }
};

let chartUidCounter = 0;

function layoutTokensInCell(count, maxRowWidth) {
  if (count <= 0) return [];
  const cols = count <= 2 ? count : count <= 4 ? 2 : 3;
  const rows = Math.ceil(count / cols);
  const colGap = count >= 5 ? 25 : 30;
  const rowGap = rows >= 3 ? 17 : 20;
  const out = [];
  for (let i = 0; i < count; i++) {
    const r = Math.floor(i / cols);
    const itemsInRow = r === rows - 1 ? (count - r * cols) : cols;
    const c = i % cols;
    const x = (c - (itemsInRow - 1) / 2) * Math.min(colGap, maxRowWidth / Math.max(1, itemsInRow));
    const y = (r - (rows - 1) / 2) * rowGap;
    out.push({ x, y, fontSize: count >= 5 ? 12.5 : 14 });
  }
  return out;
}

/** Re-anchor the same D1 signs to the natal Moon (Chandra Lagna); no planet is recalculated. */
function makeMoonRashiChart(d1) {
  const moon = d1?.placements?.Moon;
  if (!moon || !Number.isInteger(moon.sign_index) || moon.sign_index < 0 || moon.sign_index > 11) return null;
  const houses = {}, placements = {};
  for (let h = 1; h <= 12; h++) {
    const i = (moon.sign_index + h - 1) % 12;
    houses[h] = { sign_index: i, sign: SIGN_NAMES[i], planets: [] };
  }
  for (const name of CHART_BODIES) {
    const p = d1.placements[name];
    if (!p) continue;
    const house = ((p.sign_index - moon.sign_index + 12) % 12) + 1;
    placements[name] = { ...p, house };
    houses[house].planets.push(name);
  }
  return {
    code: "D1", title: "Chandra Rashi",
    description: "The same natal planets, with your Moon sign as house 1.",
    reference_kind: "moon", ascendant_sign_index: moon.sign_index, ascendant_sign: moon.sign,
    houses, placements
  };
}

/** A chart reference is not always its actual rising sign. */
function chartReferenceLabel(vargaData) {
  const sign = vargaData?.ascendant_sign || "";
  if (vargaData?.reference_kind === "moon") return `${sign} · natal Moon as house 1`;
  if (vargaData?.reference_kind === "natal_ascendant") return `${sign} · natal Ascendant as house 1`;
  return sign ? `${sign} rising` : "";
}

function getHouseRecord(vargaData, h) {
  const houses = vargaData.houses || {};
  return houses[h] || houses[String(h)] || { sign_index: (h - 1) % 12, sign: "Aries", planets: [] };
}

/**
 * Whole-sign Drishti offsets (occupied house is 1, counted forward in zodiac order).
 * Seven classical planets: 7th; Mars also 4th & 8th, Jupiter 5th & 9th, Saturn 3rd & 10th.
 * Selected node convention: Rahu 5th, 7th & 9th; Ketu not shown. Traditions differ.
 */
function drishtiOffsets(planet) {
  if (!planet || planet === "Ascendant" || planet === "Ketu") return [];
  if (planet === "Mars") return [4, 7, 8];
  if (planet === "Jupiter" || planet === "Rahu") return [5, 7, 9];
  if (planet === "Saturn") return [3, 7, 10];
  return [7];
}

function drishtiTargets(vargaData, planet) {
  const placements = (vargaData && vargaData.placements) || {};
  const p = placements[planet];
  if (!p) return [];
  const offsets = drishtiOffsets(planet);
  return offsets.map(aspect => {
    const house = ((p.house + aspect - 2) % 12) + 1;
    const hInfo = getHouseRecord(vargaData, house);
    return {
      aspect,
      house,
      sign: hInfo.sign,
      sign_index: hInfo.sign_index,
      planets: (hInfo.planets || []).filter(n => CHART_BODIES.includes(n))
    };
  });
}

function formatOrdinalList(items) {
  if (!items.length) return "";
  if (items.length === 1) return items[0];
  if (items.length === 2) return `${items[0]} and ${items[1]}`;
  return `${items.slice(0, -1).join(", ")}, and ${items[items.length - 1]}`;
}

function chartOrd(n) {
  const s = ["th", "st", "nd", "rd"], v = n % 100;
  return n + (s[(v - 20) % 10] || s[v] || s[0]);
}

/**
 * Rich HTML focus line matching ChartDiagram.focusLine(planet, in: varga).
 */
function formatDrishtiFocusHtml(vargaData, planet, rawPlanets = {}) {
  if (!vargaData || !planet) {
    const reference = chartReferenceLabel(vargaData);
    const asc = reference ? `${escapeHtml(reference)} · ` : "";
    return `<span class="chart-focus-idle">${asc}tap a planet for its position and aspects</span>`;
  }
  const placements = vargaData.placements || {};
  const p = placements[planet];
  if (!p) return "";
  const ink = PLANET_INK_VARS[planet] || "var(--text-main)";
  const natal = rawPlanets && rawPlanets[planet];
  const dms = vargaData.code === "D1" && natal && natal.dms ? ` (${natal.dms})` : "";
  const from = vargaData.reference_kind === "moon" ? " from natal Moon" : vargaData.reference_kind === "natal_ascendant" ? " from natal Ascendant" : "";
  const place = `<strong style="color:${ink}">${planet}</strong> in ${p.sign}${dms}, ${chartOrd(p.house)} house${from}`;
  if (planet === "Ascendant") {
    return `${place} · rising sign`;
  }
  const targets = drishtiTargets(vargaData, planet);
  if (!targets.length) {
    return `${place} · <span class="muted">no aspect shown under this convention</span>`;
  }
  const housesText = formatOrdinalList(targets.map(t => {
    const occ = t.planets.length ? ` (${t.planets.map(n => PLANET_SHORT[n] || n).join(", ")})` : "";
    return `${chartOrd(t.house)}${occ}`;
  }));
  return `${place} · aspects the ${housesText} house${targets.length > 1 ? "s" : ""}${planet === "Rahu" ? " · Rahu: 5th, 7th, 9th from its sign (forward count)" : ""}`;
}

/**
 * Plain-text summary for standalone captions / aria-live regions.
 */
function describeDrishti(vargaData, planet) {
  if (!vargaData || !planet || planet === "Ascendant") return "";
  const targets = drishtiTargets(vargaData, planet);
  if (!targets.length) return `${planet} aspects are not shown under this convention.`;
  const list = formatOrdinalList(targets.map(t => `${chartOrd(t.house)} (${t.sign})`));
  return `Aspects the ${list} house${targets.length > 1 ? "s" : ""}${planet === "Rahu" ? " · Rahu: 5th, 7th, 9th from its sign (forward count)" : ""}`;
}

function buildDrishtiSvgLayer(vargaData, style, selectedPlanet, uid) {
  if (!selectedPlanet) return { defs: "", layer: "" };
  const placements = vargaData.placements || {};
  const p = placements[selectedPlanet];
  if (!p) return { defs: "", layer: "" };
  const targets = drishtiTargets(vargaData, selectedPlanet);
  if (!targets.length) return { defs: "", layer: "" };

  const color = PLANET_INK_VARS[selectedPlanet] || "#687D61";
  const side = 400;
  const centerOfHouse = (h) => {
    if (style === "north") {
      const pt = NORTH_HOUSES[h];
      return { x: pt.cx, y: pt.cy };
    }
    const hInfo = getHouseRecord(vargaData, h);
    const cell = SOUTH_CELLS[hInfo.sign_index] || { c: 0, r: 0 };
    return { x: (cell.c + 0.5) * 100, y: (cell.r + 0.5) * 100 + 6 };
  };

  const origin = centerOfHouse(p.house);
  const gradId = `drishti-glow-${uid}`;
  const defs = `
    <radialGradient id="${gradId}" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="${color}" stop-opacity="0.24"/>
      <stop offset="100%" stop-color="${color}" stop-opacity="0"/>
    </radialGradient>`;

  let layer = `<g class="drishti-layer" pointer-events="none" aria-hidden="true">`;
  layer += `<circle cx="${origin.x.toFixed(1)}" cy="${origin.y.toFixed(1)}" r="16" fill="none" stroke="${color}" stroke-opacity="0.48" stroke-width="1.2"/>`;

  targets.forEach(({ aspect, house }) => {
    const end = centerOfHouse(house);
    const dx = end.x - origin.x;
    const dy = end.y - origin.y;
    const len = Math.max(1, Math.hypot(dx, dy));
    const ux = dx / len;
    const uy = dy / len;
    const inset = side * 0.055; // 22px
    const ax = origin.x + ux * inset;
    const ay = origin.y + uy * inset;
    const bx = end.x - ux * inset;
    const by = end.y - uy * inset;

    // Bow perpendicular to the chord, pointing AWAY from chart center (200, 200) just like ChartDiagram.swift!
    let nx = -uy;
    let ny = ux;
    const midX = (origin.x + end.x) / 2;
    const midY = (origin.y + end.y) / 2;
    const dPlus = Math.hypot(midX + nx - 200, midY + ny - 200);
    const dMid = Math.hypot(midX - 200, midY - 200);
    if (dPlus < dMid) {
      nx = -nx;
      ny = -ny;
    }
    const bow = len * 0.18;
    const cx = midX + nx * bow;
    const cy = midY + ny * bow;
    // Keep aspect numbers clear of intervening planet labels.
    const positions = Object.values(placements).map(body => centerOfHouse(body.house));
    const [lx, ly] = [0.5, 0.64, 0.36, 0.74, 0.26].map(t => {
      const u = 1 - t;
      return [u*u*ax + 2*u*t*cx + t*t*bx, u*u*ay + 2*u*t*cy + t*t*by];
    }).find(([x,y]) => positions.every(pos => Math.hypot(x-pos.x, y-pos.y) > 31)) || [midX, midY];

    layer += `<circle cx="${end.x.toFixed(1)}" cy="${end.y.toFixed(1)}" r="36" fill="url(#${gradId})"/>`;
    layer += `<path class="drishti-arc" pathLength="100" d="M${ax.toFixed(1)} ${ay.toFixed(1)} Q${cx.toFixed(1)} ${cy.toFixed(1)} ${bx.toFixed(1)} ${by.toFixed(1)}" fill="none" stroke="${color}" stroke-opacity="0.72" stroke-width="1.65" stroke-linecap="round" stroke-dasharray="2 5"/>`;
    layer += `<circle cx="${bx.toFixed(1)}" cy="${by.toFixed(1)}" r="3.2" fill="${color}" fill-opacity="0.85"/>`;
    layer += `<g transform="translate(${lx.toFixed(1)}, ${ly.toFixed(1)})">
      <rect x="-10" y="-8.5" width="20" height="17" rx="8.5" fill="var(--bg-card, #1A231D)" fill-opacity="0.94" stroke="${color}" stroke-opacity="0.45" stroke-width="1"/>
      <text x="0" y="0.5" text-anchor="middle" dominant-baseline="central" font-size="10.5" font-weight="700" fill="${color}">${aspect}</text>
    </g>`;
  });

  layer += `</g>`;
  return { defs, layer };
}

function renderPlanetToken(pName, px, py, fontSize, rawPlanets, vargaPlacement, options) {
  const shortName = PLANET_SHORT[pName] || pName.slice(0, 2);
  const pDetails = (rawPlanets && rawPlanets[pName]) || vargaPlacement || {};
  const isRetro = pDetails.is_retrograde && pName !== "Rahu" && pName !== "Ketu";
  const label = shortName + (isRetro ? "ᴿ" : "");
  const selected = options.selectedPlanet || null;
  const highlightSet = options.highlightPlanets || null;
  const isChosen = selected === pName;
  const isHighlighted = highlightSet && highlightSet.includes(pName);
  const dimmed = (selected && !isChosen) || (highlightSet?.length && !isHighlighted) ? 0.82 : 1;
  const ink = PLANET_INK_VARS[pName] || "var(--text-main)";
  const hex = PLANET_FILL_HEX[pName] || "#687D61";

  const signName = (vargaPlacement && vargaPlacement.sign) || pDetails.sign || "";
  const pDeg = pDetails.dms ? ` ${pDetails.dms}` : "";
  const pNak = pDetails.nakshatra ? `\n${pDetails.nakshatra} · Pada ${pDetails.pada || 1}` : "";
  const tooltip = pName === "Ascendant"
    ? `Ascendant in ${signName}${pDeg}`
    : `${pName} in ${signName}${pDeg}${pNak}`;

  let pill = "";
  const w = label.length > 2 ? 30 : 25;
  if (isChosen) {
    pill = `<rect x="${(px - w / 2).toFixed(1)}" y="${(py - 10).toFixed(1)}" width="${w}" height="20" rx="10" fill="${hex}" fill-opacity="0.18" stroke="${hex}" stroke-opacity="0.45" stroke-width="1" pointer-events="none"/>`;
  } else if (isHighlighted) {
    pill = `<rect x="${(px - w / 2).toFixed(1)}" y="${(py - 10).toFixed(1)}" width="${w}" height="20" rx="10" fill="var(--gold-soft, #E9D8A6)" fill-opacity="0.55" pointer-events="none"/>`;
  }

  return `<g class="chart-planet-group" opacity="${dimmed}">
    ${pill}
    <rect x="${(px - 17).toFixed(1)}" y="${(py - 13).toFixed(1)}" width="34" height="26" fill="transparent" data-body="${pName}" style="cursor:pointer"/>
    <text x="${px.toFixed(1)}" y="${py.toFixed(1)}" font-size="${fontSize}" font-weight="650" fill="${ink}" text-anchor="middle" dominant-baseline="central" class="chart-planet-label${isChosen ? " active inspected" : ""}" data-body="${pName}" data-tooltip="${tooltip.replace(/"/g, "&quot;")}" style="cursor:pointer; user-select:none;">${label}</text>
  </g>`;
}

/**
 * Render North Indian Diamond Chart SVG
 */
function renderNorthIndianChart(vargaData, rawPlanets = {}, options = {}) {
  const size = options.size || 420;
  const uid = ++chartUidCounter;
  const selected = options.selectedPlanet || null;
  const drishti = buildDrishtiSvgLayer(vargaData, "north", selected, uid);

  let svg = `<svg viewBox="0 0 400 400" width="${size}" height="${size}" class="vedic-chart-svg" data-chart-style="north" role="img" aria-label="${(vargaData.title || "Birth chart").replace(/"/g, "&quot;")}, ${escapeHtml(chartReferenceLabel(vargaData))}">`;
  if (drishti.defs) svg += `<defs>${drishti.defs}</defs>`;

  // Tint House 1 (top diamond) subtly in warm gold like ChartDiagram.swift
  svg += `<polygon points="200,4 300,102 200,200 100,102" fill="var(--chart-house1, rgba(233, 216, 166, 0.32))" stroke="none"/>`;

  // Clean 1px matcha geometric lines
  svg += `<g class="chart-grid-lines" fill="none" stroke="var(--chart-line, rgba(104, 125, 97, 0.55))" stroke-width="1.15">
    <rect x="4" y="4" width="392" height="392" rx="2"/>
    <line x1="4" y1="4" x2="396" y2="396"/>
    <line x1="396" y1="4" x2="4" y2="396"/>
    <polygon points="200,4 396,200 200,396 4,200"/>
  </g>`;

  // Drishti sits behind planet tokens so labels stay crisp
  svg += drishti.layer;

  const placements = vargaData.placements || {};
  for (let h = 1; h <= 12; h++) {
    const hInfo = getHouseRecord(vargaData, h);
    const signNum = (hInfo.sign_index ?? 0) + 1;
    const pos = NORTH_HOUSES[h];

    const bodies = (hInfo.planets || []).filter(n => CHART_BODIES.includes(n));
    const maxW = [2, 3, 5, 6, 8, 9, 11, 12].includes(h) ? 58 : 88;
    const slots = layoutTokensInCell(bodies.length, maxW);
    const minY = slots.length ? Math.min(...slots.map(s => s.y)) : 0;
    const numY = bodies.length ? (pos.cy + minY - 15) : pos.cy;

    svg += `<g data-cell="${h}" data-x="${pos.cx}" data-y="${pos.cy}">`;
    svg += `<text x="${pos.cx}" y="${numY.toFixed(1)}" font-size="11" font-weight="500" fill="var(--text-faint, #8A9386)" text-anchor="middle" dominant-baseline="central" pointer-events="none">${signNum}</text>`;

    bodies.forEach((pName, idx) => {
      const slot = slots[idx];
      svg += renderPlanetToken(pName, pos.cx + slot.x, pos.cy + slot.y + (bodies.length ? 4 : 0), slot.fontSize, rawPlanets, placements[pName], options);
    });
    svg += `</g>`;
  }

  svg += `</svg>`;
  return svg;
}

/**
 * Render South Indian 4x4 Perimeter Chart SVG
 */
function renderSouthIndianChart(vargaData, rawPlanets = {}, options = {}) {
  const size = options.size || 420;
  const uid = ++chartUidCounter;
  const selected = options.selectedPlanet || null;
  const drishti = buildDrishtiSvgLayer(vargaData, "south", selected, uid);
  const ascSignIdx = vargaData.ascendant_sign_index ?? 0;
  const placements = vargaData.placements || {};

  let svg = `<svg viewBox="0 0 400 400" width="${size}" height="${size}" class="vedic-chart-svg" data-chart-style="south" role="img" aria-label="${(vargaData.title || "Birth chart").replace(/"/g, "&quot;")}, ${escapeHtml(chartReferenceLabel(vargaData))}">`;
  if (drishti.defs) svg += `<defs>${drishti.defs}</defs>`;

  // Highlight ascendant sign cell subtly
  const ascCell = SOUTH_CELLS[ascSignIdx] || { c: 1, r: 0 };
  svg += `<rect x="${ascCell.c * 100 + 2}" y="${ascCell.r * 100 + 2}" width="96" height="96" fill="var(--chart-house1, rgba(233, 216, 166, 0.25))" stroke="none"/>`;

  // Perimeter cells
  svg += `<g class="chart-grid-lines" fill="none" stroke="var(--chart-line, rgba(104, 125, 97, 0.55))" stroke-width="1.15">`;
  for (let s = 0; s < 12; s++) {
    const cell = SOUTH_CELLS[s];
    const x = cell.c * 100 + (cell.c === 0 ? 2 : 0);
    const y = cell.r * 100 + (cell.r === 0 ? 2 : 0);
    const w = 100 - (cell.c === 0 || cell.c === 3 ? 2 : 0);
    const h = 100 - (cell.r === 0 || cell.r === 3 ? 2 : 0);
    svg += `<rect x="${x}" y="${y}" width="${w}" height="${h}"/>`;
  }
  svg += `</g>`;

  // Gold diagonal mark in Ascendant cell (matching ChartDiagram.swift line 241)
  const ax = ascCell.c * 100 + 2, ay = ascCell.r * 100 + 2;
  svg += `<line x1="${ax}" y1="${ay + 22}" x2="${ax + 22}" y2="${ay}" stroke="var(--gold, #B88A3E)" stroke-width="1.8" stroke-linecap="round"/>`;

  // Center label
  const code = vargaData.code || "D1";
  const title = vargaData.title || "Rashi";
  svg += `<text x="200" y="192" text-anchor="middle" font-family="var(--font-serif, Georgia, serif)" font-size="16" font-weight="600" fill="var(--text-muted, #A3AC9D)" pointer-events="none">${code}</text>`;
  svg += `<text x="200" y="213" text-anchor="middle" font-size="12" fill="var(--text-faint, #8A9386)" pointer-events="none">${title}</text>`;

  // Drishti behind tokens
  svg += drishti.layer;

  const signAbbreviations = ["Ar", "Ta", "Ge", "Cn", "Le", "Vi", "Li", "Sc", "Sg", "Cp", "Aq", "Pi"];
  for (let h = 1; h <= 12; h++) {
    const hInfo = getHouseRecord(vargaData, h);
    const sIdx = hInfo.sign_index ?? 0;
    const cell = SOUTH_CELLS[sIdx];
    const cx = (cell.c + 0.5) * 100;
    const cy = (cell.r + 0.5) * 100 + 6;
    const x0 = cell.c * 100, y0 = cell.r * 100;

    svg += `<g data-cell="${h}" data-x="${cx}" data-y="${cy}">`;
    svg += `<text x="${x0 + 86}" y="${y0 + 15}" font-size="10.5" fill="var(--text-faint, #8A9386)" text-anchor="end" pointer-events="none">${signAbbreviations[sIdx]}</text>`;
    if (h === 1) {
      const marker = vargaData.reference_kind === "moon" ? "Moon" : vargaData.reference_kind === "natal_ascendant" ? "Natal Asc" : "Asc";
      const action = vargaData.reference_kind ? "" : ' data-body="Ascendant" style="cursor:pointer"';
      svg += `<text x="${x0 + 14}" y="${y0 + 25}" font-size="10.5" font-weight="650" fill="var(--gold, #B88A3E)" class="lagna"${action}>${marker}</text>`;
    }

    const bodies = (hInfo.planets || []).filter(n => CHART_BODIES.includes(n));
    const slots = layoutTokensInCell(bodies.length, 82);
    bodies.forEach((pName, idx) => {
      const slot = slots[idx];
      svg += renderPlanetToken(pName, cx + slot.x, cy + slot.y, slot.fontSize, rawPlanets, placements[pName], options);
    });
    svg += `</g>`;
  }

  svg += `</svg>`;
  return svg;
}

/**
 * Imperative Drishti updater for standalone callers (e.g. /chart page) that inspect after render.
 */
function drawDrishti(svgEl, vargaData, planetName) {
  if (!svgEl || !vargaData) return;
  const container = svgEl.parentElement;
  if (!container) return;
  const style = svgEl.getAttribute("data-chart-style") || "north";
  const rawPlanets = (typeof currentKundli !== "undefined" && currentKundli && currentKundli.planets) || {};
  const fn = style === "south" ? renderSouthIndianChart : renderNorthIndianChart;
  container.innerHTML = fn(vargaData, rawPlanets, { selectedPlanet: planetName || null });
}
