/**
 * Sky alerts: the year ahead's events that touch this chart (from /api/alerts),
 * as a calm, filterable timeline with countdowns and calendar export with
 * reminders. A "Coming up" card on Today shows the next few.
 */

const ALERT_KINDS = [
  { key: "transit", label: "Transits", note: "slow planets crossing your natal points" },
  { key: "station", label: "Stations", note: "planets turning retrograde or direct" },
  { key: "eclipse", label: "Eclipses", note: "solar and lunar eclipses" },
  { key: "ingress", label: "Sign changes", note: "Jupiter, Saturn and Rahu moving sign" },
  { key: "dasha", label: "Dasha", note: "new planetary periods" },
  { key: "sade_sati", label: "Sade Sati", note: "Saturn over your Moon" }
];

let alertsData = null;
let alertsRequestId = 0;

async function fetchAlerts(payload) {
  const id = ++alertsRequestId;
  try {
    const res = await fetch("/api/alerts", {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify(Object.assign({}, payload, { days: 365 }))
    });
    if (!res.ok) throw new Error(res.status);
    const data = await res.json();
    if (id !== alertsRequestId) return;
    alertsData = data;
  } catch (e) {
    if (id !== alertsRequestId) return;
    alertsData = { alerts: [], error: true };
  }
  renderAlertsView();
  renderUpcomingCard();
  updateAlertsBadge();
}

function alertPrefs() {
  return {
    majorOnly: Store.pref("alerts.majorOnly", false),
    kinds: Store.pref("alerts.kinds", ALERT_KINDS.map(k => k.key))
  };
}

function visibleAlerts(list) {
  const prefs = alertPrefs();
  const now = Date.now() - DAY_MS;
  return (list || []).filter(a => a.at >= now && prefs.kinds.includes(a.kind) && (!prefs.majorOnly || a.intensity >= 3));
}

function relativeDays(at) {
  const days = Math.round((new Date(at).setHours(0, 0, 0, 0) - new Date().setHours(0, 0, 0, 0)) / DAY_MS);
  if (days <= 0) return "today";
  if (days === 1) return "tomorrow";
  if (days < 14) return `in ${days} days`;
  if (days < 60) return `in ${Math.round(days / 7)} weeks`;
  return `in ${Math.round(days / 30.4)} months`;
}

function intensityDots(n) {
  return `<span class="intensity" title="${["", "Gentle", "Notable", "Major"][n]}">${[1, 2, 3].map(i => `<i class="${i <= n ? "on" : ""}"></i>`).join("")}<em>${["", "gentle", "notable", "major"][n]}</em></span>`;
}

function alertMedallion(a) {
  const color = PLANET_COLORS[a.planet] || "#687D61";
  const glyph = a.kind === "eclipse" ? (a.planet === "Sun" ? "◐" : "◑") : (PLANET_GLYPHS[a.planet] || "✧");
  return `<span class="alert-medal glyph" style="--pc:${color}">${glyph}</span>`;
}

function renderAlertsView() {
  const el = document.getElementById("container-alerts");
  if (!el) return;
  if (!alertsData) { el.innerHTML = `<div class="loading-line">Scanning the year ahead…</div>`; return; }
  if (alertsData.error) {
    el.innerHTML = `<div class="card"><div class="view-notice">Alerts need the updated server. Restart it with <code>python3 run.py</code>.</div></div>`;
    return;
  }
  const prefs = alertPrefs();
  const list = visibleAlerts(alertsData.alerts);
  const next = list.find(a => a.intensity >= 2) || list[0];
  const majors = visibleAlerts(alertsData.alerts).filter(a => a.intensity >= 3).slice(0, 3);

  let months = "";
  let lastMonth = "";
  list.forEach(a => {
    const d = parseISODate(a.date);
    const m = d.toLocaleDateString(undefined, { month: "long", year: "numeric" });
    if (m !== lastMonth) { months += `<div class="alert-month">${m}</div>`; lastMonth = m; }
    months += alertCard(a);
  });

  el.innerHTML = `
    ${next ? `<div class="night alerts-hero">
      <div>
        <div class="eyebrow">Next up · ${escapeHtml(relativeDays(next.at))}</div>
        <h2>${escapeHtml(next.title)}</h2>
        <p>${escapeHtml(next.detail)}</p>
        <div class="alerts-hero-date">${fmtDate(parseISODate(next.date), { weekday: "long", day: "numeric", month: "long" })} ${intensityDots(next.intensity)}</div>
      </div>
      <div class="alerts-countdown">
        <span class="cd-num">${Math.max(0, Math.round((new Date(next.at).setHours(0, 0, 0, 0) - new Date().setHours(0, 0, 0, 0)) / DAY_MS))}</span>
        <span class="cd-label">days</span>
      </div>
    </div>` : ""}

    ${majors.length > 1 ? `<div class="alerts-majors">${majors.map(a => `
      <div class="major-card">${alertMedallion(a)}<div><strong>${escapeHtml(a.title)}</strong><small>${fmtDate(parseISODate(a.date), { day: "numeric", month: "short", year: "numeric" })} · ${escapeHtml(relativeDays(a.at))}</small></div></div>`).join("")}</div>` : ""}

    <div class="alerts-toolbar">
      <div class="seg-group" role="group" aria-label="Alert level">
        <button class="seg-btn ${!prefs.majorOnly ? "on" : ""}" data-major="0">Everything</button>
        <button class="seg-btn ${prefs.majorOnly ? "on" : ""}" data-major="1">Major only</button>
      </div>
      <div class="alert-kinds">${ALERT_KINDS.map(k => `<button class="kind-chip ${prefs.kinds.includes(k.key) ? "on" : ""}" data-kind="${k.key}" title="${k.note}">${k.label}</button>`).join("")}</div>
      <button class="btn btn-outline btn-sm" onclick="downloadAlertsCalendar()">Add all to calendar</button>
    </div>

    <div class="alert-timeline">${months || `<div class="view-notice">Nothing matches these filters in the next year.</div>`}</div>
    <p class="muted" style="font-size:0.82rem; margin-top:1rem;">Calendar files include reminders: a day before every event, and a week before the major ones. Your calendar app then does the notifying.</p>`;

  el.querySelectorAll("[data-major]").forEach(b => b.onclick = () => { Store.setPref("alerts.majorOnly", b.dataset.major === "1"); renderAlertsView(); renderUpcomingCard(); updateAlertsBadge(); });
  el.querySelectorAll("[data-kind]").forEach(b => b.onclick = () => {
    const kinds = new Set(alertPrefs().kinds);
    kinds.has(b.dataset.kind) ? kinds.delete(b.dataset.kind) : kinds.add(b.dataset.kind);
    Store.setPref("alerts.kinds", [...kinds]);
    renderAlertsView(); renderUpcomingCard(); updateAlertsBadge();
  });
}

function alertCard(a) {
  const passes = a.passes && a.passes.length > 1
    ? `<div class="alert-passes">${a.passes.map(p => `<span>${fmtDate(parseISODate(p), { day: "numeric", month: "short", year: "numeric" })}</span>`).join("<i>→</i>")}</div>` : "";
  return `<article class="alert-card int-${a.intensity}">
    ${alertMedallion(a)}
    <div class="alert-body">
      <div class="alert-top">
        <h3>${escapeHtml(a.title)}</h3>
        ${intensityDots(a.intensity)}
      </div>
      <div class="alert-when">${fmtDate(parseISODate(a.date), { weekday: "short", day: "numeric", month: "short" })} · ${escapeHtml(relativeDays(a.at))}</div>
      <p>${escapeHtml(a.detail)}</p>
      ${passes}
    </div>
    <button class="icon-btn alert-cal" title="Add to calendar" aria-label="Add ${escapeHtml(a.title)} to calendar" onclick="downloadAlertsCalendar('${a.id}')">
      <svg viewBox="0 0 24 24"><rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4M12 13v5M9.5 15.5h5"/></svg>
    </button>
  </article>`;
}

function renderUpcomingCard() {
  const el = document.getElementById("today-upcoming");
  if (!el || !alertsData || alertsData.error) return;
  const list = visibleAlerts(alertsData.alerts).slice(0, 4);
  el.innerHTML = list.length ? list.map(a => `
    <a class="upcoming-row" href="#alerts">
      ${alertMedallion(a)}
      <span class="upcoming-text"><strong>${escapeHtml(a.title)}</strong><small>${fmtDate(parseISODate(a.date), { day: "numeric", month: "short" })} · ${escapeHtml(relativeDays(a.at))}</small></span>
      ${intensityDots(a.intensity)}
    </a>`).join("") : `<p class="muted">A quiet stretch: no major events touch your chart soon.</p>`;
}

function updateAlertsBadge() {
  const badge = document.getElementById("alerts-badge");
  if (!badge || !alertsData || alertsData.error) return;
  const soon = visibleAlerts(alertsData.alerts).filter(a => a.at - Date.now() < 30 * DAY_MS).length;
  badge.textContent = soon;
  badge.hidden = soon === 0;
}

function downloadAlertsCalendar(onlyId) {
  if (!alertsData) return;
  const list = onlyId ? alertsData.alerts.filter(a => a.id === onlyId) : visibleAlerts(alertsData.alerts);
  const ymd = d => d.replace(/-/g, "");
  const nextDay = d => { const t = parseISODate(d); t.setDate(t.getDate() + 1); return `${t.getFullYear()}${String(t.getMonth() + 1).padStart(2, "0")}${String(t.getDate()).padStart(2, "0")}`; };
  const esc = t => String(t).replace(/([,;\\])/g, "\\$1");
  const stamp = new Date().toISOString().replace(/[-:]/g, "").replace(/\.\d+/, "");
  const lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Astral Journey//Sky Alerts//EN", "CALSCALE:GREGORIAN",
                 "X-WR-CALNAME:Astral Journey · Sky alerts"];
  list.forEach(a => {
    lines.push("BEGIN:VEVENT", `UID:${a.id}@astral-journey`, `DTSTAMP:${stamp}`,
      `DTSTART;VALUE=DATE:${ymd(a.date)}`, `DTEND;VALUE=DATE:${nextDay(a.date)}`,
      `SUMMARY:${esc("✧ " + a.title)}`, `DESCRIPTION:${esc(a.detail)}`, "TRANSP:TRANSPARENT",
      "BEGIN:VALARM", "ACTION:DISPLAY", `DESCRIPTION:${esc(a.title)}`, "TRIGGER:-PT15H", "END:VALARM");
    if (a.intensity >= 3) lines.push("BEGIN:VALARM", "ACTION:DISPLAY", `DESCRIPTION:${esc("Next week: " + a.title)}`, "TRIGGER:-P7D", "END:VALARM");
    lines.push("END:VEVENT");
  });
  lines.push("END:VCALENDAR");
  const blob = new Blob([lines.join("\r\n")], { type: "text/calendar;charset=utf-8" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = onlyId ? "astral-alert.ics" : "astral-journey-sky-alerts.ics";
  document.body.appendChild(link);
  link.click();
  link.remove();
  URL.revokeObjectURL(url);
}
