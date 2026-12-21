/**
 * Shared helpers for the sky visualisations: planet identity (colour + glyph),
 * date parsing, formatting, and a single floating tooltip.
 */

const PLANET_ORDER = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"];

// Validated categorical set (see styles.css --p-*); night variant lifts Saturn for dark surfaces.
const PLANET_COLORS = {
  Sun: "#C8651F", Moon: "#4F8FCB", Mars: "#C9483D", Mercury: "#179C7D", Jupiter: "#B8890F",
  Venus: "#D4659A", Saturn: "#3F4FA0", Rahu: "#7B5BB5", Ketu: "#A0522D"
};
const PLANET_COLORS_NIGHT = Object.assign({}, PLANET_COLORS, { Saturn: "#5B6CC6" });

// U+FE0E forces text (not emoji) presentation for ♀ ♂ etc.
const PLANET_GLYPHS = {
  Sun: "☉︎", Moon: "☽︎", Mars: "♂︎", Mercury: "☿︎", Jupiter: "♃︎",
  Venus: "♀︎", Saturn: "♄︎", Rahu: "☊︎", Ketu: "☋︎", Earth: "⊕︎"
};

const SIGN_NAMES = ["Aries", "Taurus", "Gemini", "Cancer", "Leo", "Virgo",
                    "Libra", "Scorpio", "Sagittarius", "Capricorn", "Aquarius", "Pisces"];
const SIGN_GLYPHS = ["♈︎", "♉︎", "♊︎", "♋︎", "♌︎", "♍︎",
                     "♎︎", "♏︎", "♐︎", "♑︎", "♒︎", "♓︎"];

const MONTHS_SHORT = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
const WEEKDAYS_SHORT = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];

const LEVEL_META = [
  { name: "Challenging", color: "var(--lvl-0)", hex: "#E7E3D9", note: "Tara is adverse and the Moon is off your sign's supportive houses." },
  { name: "Mixed", color: "var(--lvl-1)", hex: "#C6D2BC", note: "One factor supports you; keep important starts light." },
  { name: "Supportive", color: "var(--lvl-2)", hex: "#87A17D", note: "Your birth star favours the day." },
  { name: "Golden", color: "var(--lvl-3)", hex: "#3F5E39", note: "Tara Bala and Chandra Bala both align. Use it for beginnings." }
];

const DAY_MS = 86400000;

function escapeHtml(str) {
  return String(str == null ? "" : str)
    .replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;").replace(/'/g, "&#39;");
}

/** Parse the engine's DD/MM/YYYY dates as local midnight. */
function parseDMY(s) {
  if (!s) return null;
  const [d, m, y] = s.split("/").map(Number);
  return new Date(y, m - 1, d);
}

/** Parse YYYY-MM-DD as local midnight (avoids the UTC shift of Date("YYYY-MM-DD")). */
function parseISODate(s) {
  if (!s) return null;
  const [y, m, d] = s.split("-").map(Number);
  return new Date(y, m - 1, d);
}

function fmtDate(date, opts) {
  if (!date) return "—";
  return date.toLocaleDateString(undefined, opts || { day: "numeric", month: "short", year: "numeric" });
}

function fmtNumber(n, digits = 0) {
  return Number(n).toLocaleString(undefined, { maximumFractionDigits: digits, minimumFractionDigits: digits });
}

function ordinal(n) {
  const s = ["th", "st", "nd", "rd"], v = n % 100;
  return n + (s[(v - 20) % 10] || s[v] || s[0]);
}

function birthDateOf(data) {
  const b = (data && data.birth_input) || {};
  return new Date(b.year, (b.month || 1) - 1, b.day || 1, b.hour || 0, b.minute || 0);
}

/** The Mahadasha / Antardasha running on a given date. */
function dashaAt(dashas, date) {
  const mds = (dashas && dashas.mahadashas) || [];
  for (const md of mds) {
    const s = parseDMY(md.start_date), e = parseDMY(md.end_date);
    if (date >= s && date < e) {
      const ad = (md.antardashas || []).find(a => date >= parseDMY(a.start_date) && date < parseDMY(a.end_date));
      return { md: md.lord, ad: ad ? ad.lord : null, mdStart: s, mdEnd: e };
    }
  }
  return null;
}

/* ---------- single floating tooltip ---------- */

function showTooltip(html, evt) {
  const tt = document.getElementById("viz-tooltip");
  if (!tt) return;
  tt.innerHTML = html;
  tt.style.display = "block";
  moveTooltip(evt);
}

function moveTooltip(evt) {
  const tt = document.getElementById("viz-tooltip");
  if (!tt || tt.style.display !== "block" || !evt) return;
  const pad = 14;
  const w = tt.offsetWidth, h = tt.offsetHeight;
  let x = evt.clientX + pad, y = evt.clientY + pad;
  if (x + w > window.innerWidth - 8) x = evt.clientX - w - pad;
  if (y + h > window.innerHeight - 8) y = evt.clientY - h - pad;
  tt.style.left = Math.max(8, x) + "px";
  tt.style.top = Math.max(8, y) + "px";
}

function hideTooltip() {
  const tt = document.getElementById("viz-tooltip");
  if (tt) tt.style.display = "none";
}

/**
 * Wire hover tooltips on a container: elements carrying data-tip get it shown.
 * `resolve(el)` may return custom HTML instead.
 */
function bindTooltips(container, resolve) {
  if (!container || container._tipsBound) return;
  container._tipsBound = true;
  container.addEventListener("mouseover", e => {
    const el = e.target.closest("[data-tip]");
    if (!el || !container.contains(el)) return;
    const html = resolve ? resolve(el) : el.getAttribute("data-tip");
    if (html) showTooltip(html, e);
  });
  container.addEventListener("mousemove", moveTooltip);
  container.addEventListener("mouseout", e => {
    const el = e.target.closest("[data-tip]");
    if (el && !el.contains(e.relatedTarget)) hideTooltip();
  });
}

/** Polar -> cartesian with 0° pointing right, angles in degrees, clockwise on screen. */
function polar(cx, cy, r, deg) {
  const a = deg * Math.PI / 180;
  return [cx + r * Math.cos(a), cy + r * Math.sin(a)];
}

/** SVG path for an annular sector between two angles (degrees, clockwise). */
function arcPath(cx, cy, r0, r1, a0, a1) {
  const large = (a1 - a0) % 360 > 180 ? 1 : 0;
  const [x0, y0] = polar(cx, cy, r1, a0);
  const [x1, y1] = polar(cx, cy, r1, a1);
  const [x2, y2] = polar(cx, cy, r0, a1);
  const [x3, y3] = polar(cx, cy, r0, a0);
  return `M${x0.toFixed(2)},${y0.toFixed(2)} A${r1},${r1} 0 ${large} 1 ${x1.toFixed(2)},${y1.toFixed(2)} ` +
         `L${x2.toFixed(2)},${y2.toFixed(2)} A${r0},${r0} 0 ${large} 0 ${x3.toFixed(2)},${y3.toFixed(2)} Z`;
}
