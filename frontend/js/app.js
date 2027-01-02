/**
 * Application coordinator: holds the current chart, talks to the local Swift/Nirayana API
 * and drives the iOS/iPadOS 3.4 mobile-matched views.
 */

let currentKundli = null;
let dailyData = null;
let currentChartStyle = "north";
let activeVargaCode = "D1";
let dailyRequestId = 0;
let currentProfileId = null;

const REQUIRED_ENGINE_VERSION = 3;

function engineIsCurrent(data) {
  return !!data && (data.engine_version || 0) >= REQUIRED_ENGINE_VERSION;
}

// Astro-Databank, Diana, Princess of Wales. 19:45 BST, as reported by her mother.
// https://www.astro.com/astro-databank/Diana,_Princess_of_Wales
const SAMPLE_PROFILE = {
  name: "Princess Diana (Sample)", relation: "other", timeAccuracy: "approx",
  birth: {year:1961, month:7, day:1, hour:19, minute:45, second:0,
    place:"Sandringham, England", lat:52 + 50/60, lon:0.5, tz_offset:1,
    time_zone:"Europe/London", ayanamsa:"lahiri", node_type:"mean"}
};

// A separate fictional partner for comparisons, including with the sample.
const COMPARISON_SAMPLE = {
  name: "Maya (Sample)", year: 1995, month: 5, day: 12, hour: 7, minute: 35, second: 0,
  place: "Pune, India", lat: 18.5196, lon: 73.8554, tz_offset: 5.5, time_zone: "Asia/Kolkata",
  ayanamsa: "lahiri", node_type: "mean"
};

document.addEventListener("DOMContentLoaded", async () => {
  currentChartStyle = Store.pref("chartStyle", "north");
  applyDepthAndThemeClasses();
  setupEventListeners();

  registerLazyView("explained", () => renderExplainedView(currentKundli));
  registerLazyView("strength", () => renderStrengthMobileView(currentKundli));
  registerLazyView("charts", () => renderAllChartsView(currentKundli));
  registerLazyView("panchang", () => renderBirthPanchangView(currentKundli));
  registerLazyView("dashas", () => renderMobileDashasView(currentKundli));
  registerLazyView("birthtime", () => renderBirthTimeView(currentKundli));
  registerLazyView("almanac", () => loadAndRenderAlmanac(currentKundli));
  registerLazyView("transits", () => loadAndRenderTransits(currentKundli));
  registerLazyView("varshaphal", () => loadAndRenderVarshaphal(currentKundli));
  registerLazyView("people", () => renderPeopleView());

  registerReferenceTools();
  const active = Store.activeProfile();
  if (active && !location.hash) {
    const last = Store.pref("lastView", DEFAULT_VIEW);
    if (last !== DEFAULT_VIEW && document.getElementById("view-" + last)?.classList.contains("view"))
      history.replaceState(null, "", "#" + last);
  }
  setupShell();

  populateSynastryPeople();

  if (!active) openOnboarding("first");
  else if (!await activateProfile(active.id) && !currentKundli) {
    location.hash = "people";
    renderPeopleView();
  }
});

function setupEventListeners() {
  const matchForm = document.getElementById("matchmaking-form");
  if (matchForm) {
    matchForm.addEventListener("submit", async (e) => {
      e.preventDefault();
      await performMatchmaking();
    });
  }

  const btnCopy = document.getElementById("btn-copy-ai");
  if (btnCopy) btnCopy.addEventListener("click", () => askAssistant(null, btnCopy));

  setupChartTooltip();
}

let chartRequest = 0;
async function calculateKundli(payload, profileId = null, newProfile = null) {
  const request = ++chartRequest;
  if (typeof alertsRequestId !== "undefined") ++alertsRequestId;
  try {
    const cached = Store.readChart(profileId, payload, REQUIRED_ENGINE_VERSION);
    let data = cached?.data;
    let notice = "";
    // The snapshot marks the current periods, so it is good for one calendar day.
    if (!cached || civilDateAt(payload, cached.savedAt) !== civilDateAt(payload)) {
      const res = await fetch("/api/calculate", {
        method: "POST", headers: {"Content-Type":"application/json"}, body: JSON.stringify(payload)
      }).catch(() => null);
      if (request !== chartRequest) return null;
      if (res?.ok) {
        data = await res.json();
        if (request !== chartRequest) return null;
        // A refresh during a first calculation must not leave an unfinished profile.
        if (newProfile) profileId = Store.saveProfile(newProfile).id;
        if (profileId && !Store.writeChart(profileId, payload, data)) {
          notice = "This chart is open, but browser storage is full or unavailable.";
        }
      } else if (cached && (!res || res.status >= 500)) {
        notice = `Saved ${new Date(cached.savedAt).toLocaleString()}. Current periods may have changed.`;
      } else {
        throw new Error((await res?.json())?.error || "The chart server is unavailable.");
      }
    }
    const note = document.getElementById("chart-cache-note");
    note.textContent = notice;
    note.hidden = !notice;
    currentProfileId = profileId;
    if (profileId) {
      Store.setActive(profileId);
      Store.setPref("lastView", currentViewId());
    }
    ++dailyRequestId;
    clearInterval(todayTimer);
    currentKundli = data;
    currentKundli.name = payload.name || currentKundli.name || "Chart";
    data.birth_input.time_zone = payload.time_zone;
    data.birth_input.place = payload.place || data.birth_input.place;

    // Reset per-chart caches
    readingCache = null;
    readingForChart = null;
    chartHomeSelectedPlanet = null;
    allChartsSelectedPlanet = null;
    referenceSelectedPlanet = null;
    referenceHighlightPlanets = [];
    almanacState.date = null;
    almanacState.city = null;
    almanacState.data = null;
    transitsState.data = null;
    varshaState.city = null;
    varshaState.data = null;

    const todayEl = document.getElementById("container-today");
    if (todayEl) todayEl.innerHTML = '<div class="loading-line">Reading today’s sky…</div>';
    const matchEl = document.getElementById("container-matching-results");
    if (matchEl) matchEl.replaceChildren();

    dailyData = null;
    if (typeof alertsData !== "undefined") alertsData = null;
    if (typeof renderAlertsView === "function") renderAlertsView();

    const banner = document.getElementById("engine-banner");
    if (banner) banner.hidden = engineIsCurrent(data);

    renderKundliView(data);
    if (!["explained", "strength", "glossary"].includes(currentViewId())) ensureReadingData(data);
    fetchDaily();
    if (typeof fetchAlerts === "function") fetchAlerts(payload);
    return data;
  } catch (err) {
    if (request === chartRequest) {
      if (onboarding) obError(err.message);
      else alert("Could not calculate the birth chart. " + err.message);
    }
    return null;
  }
}

async function activateProfile(id, newProfile = null) {
  const profile = newProfile || Store.getProfile(id);
  if (!profile) return null;
  const data = await calculateKundli(profileToPayload(profile), id, newProfile);
  if (data) {
    Store.saveProfile({
      id: currentProfileId,
      summary: {
        asc: data.ascendant.sign_index,
        moon: data.planets.Moon.sign_index,
        sun: data.planets.Sun.sign_index
      }
    });
    updateRailNative(data);
  }
  populateSynastryPeople();
  if (currentViewId() === "people") renderPeopleView();
  return data;
}

async function loadSampleChart() {
  if (onboarding?.mode !== "first" || onboarding.busy) return;
  await openFirstChart(SAMPLE_PROFILE, "ob-sample");
}

function renderKundliView(data) {
  updateRailNative(data);
  renderChartHomeView(data);
  markDataChanged();
}

function populateSynastryPeople() {
  const a = document.getElementById("syn-a"), b = document.getElementById("syn-b");
  if (!a || !b) return;
  const people = Store.profiles();
  const opts = people.map(p => `<option value="${p.id}">${escapeHtml(p.name)}${p.relation === "me" ? " (you)" : ""}</option>`).join("")
    + `<option value="sample">Maya (Sample chart)</option>`;
  const keepA = a.value, keepB = b.value;
  a.innerHTML = opts;
  b.innerHTML = opts;
  a.value = keepA && [...a.options].some(o => o.value === keepA) ? keepA : (currentProfileId || (people[0] && people[0].id) || "sample");
  const other = people.find(p => p.id !== a.value);
  const keepValid = keepB && keepB !== a.value && [...b.options].some(o => o.value === keepB);
  b.value = keepValid && !(keepB === "sample" && other) ? keepB : (other ? other.id : "sample");
  const note = document.getElementById("syn-note");
  if (note) {
    note.innerHTML = people.length < 2
      ? `Comparing against Maya (Sample chart), or <button class="btn-link" type="button" onclick="openOnboarding('add')">+ Add a second person</button>`
      : "Saved charts are stored in this browser.";
  }
}

function synastryPayload(id) {
  if (id === "sample") return Object.assign({}, COMPARISON_SAMPLE, { name: "Maya" });
  const p = Store.getProfile(id);
  return p ? profileToPayload(p) : null;
}

async function performMatchmaking() {
  const idA = document.getElementById("syn-a").value, idB = document.getElementById("syn-b").value;
  if (idA === idB) {
    document.getElementById("container-matching-results").innerHTML = `<div class="card"><div class="card-body">Pick two different charts to compare.</div></div>`;
    return;
  }
  const payload = { boy: synastryPayload(idA), girl: synastryPayload(idB) };
  try {
    const res = await fetch("/api/matching", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload)
    });
    if (!res.ok) throw new Error("Comparison failed");
    const data = await res.json();
    data.names = [payload.boy.name, payload.girl.name];
    document.getElementById("container-matching-results").innerHTML = renderMatchingResults(data);
    bindTooltips(document.getElementById("container-matching-results"));
  } catch (err) {
    alert("Comparison error: " + err.message);
  }
}

async function downloadKundliPdf() {
  if (!currentKundli) return;
  if (location.protocol === "https:") {
    window.print();
    return;
  }
  try {
    const payload = Object.assign({}, currentKundli.birth_input, { name: currentKundli.name });
    const res = await fetch("/api/pdf", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload)
    });
    if (res.status === 503) {
      window.print();
      return;
    }
    if (!res.ok) throw new Error((await res.json()).error || "Failed to generate PDF");
    const blob = await res.blob();
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `Kundli_${(currentKundli.name || "Chart").replace(/\s+/g, "_")}.pdf`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    window.URL.revokeObjectURL(url);
  } catch (err) {
    window.print();
  }
}

function setupChartTooltip() {
  document.addEventListener("mouseover", (e) => {
    if (e.target && e.target.classList && e.target.classList.contains("chart-planet-label")) {
      const info = e.target.getAttribute("data-tooltip");
      if (info) showTooltip(escapeHtml(info).replace(/\n/g, "<br/>"), e);
    }
  });
  document.addEventListener("mousemove", (e) => {
    if (e.target && e.target.classList && e.target.classList.contains("chart-planet-label")) moveTooltip(e);
  });
  document.addEventListener("mouseout", (e) => {
    if (e.target && e.target.classList && e.target.classList.contains("chart-planet-label")) hideTooltip();
  });
}

async function fetchDaily() {
  clearInterval(todayTimer);
  if (!currentKundli) return;
  const requestId = ++dailyRequestId;
  const kundli = currentKundli;
  const isActive = () => requestId === dailyRequestId && kundli === currentKundli;
  const b = kundli.birth_input;
  const moon = kundli.planets.Moon;
  const profileId = currentProfileId;
  const path = "/api/daily";
  const year = {
    lat: b.lat,
    lon: b.lon,
    tz_offset: b.tz_offset,
    time_zone: b.time_zone,
    moon_nakshatra_index: moon.nakshatra_index,
    moon_sign_index: moon.sign_index,
    ayanamsa: b.ayanamsa,
    days: 365
  };
  const isFullYear = data => data?.calendar?.length === year.days;
  const isCurrentYear = data => isFullYear(data) && dailyIsCurrent(data);
  const calendar = document.getElementById("container-gooddays");
  let updateToday;
  try {
    let res = await Store.post(path, year, profileId, b, isCurrentYear, { cacheOnly: true });
    if (!isActive()) return;
    if (!res) {
      dailyData = null;
      if (calendar) calendar.innerHTML = '<div class="loading-line">Scoring 365 sunrises…</div>';
      try {
        const preview = await Store.post(path, { ...year, days: 8 }, null, b);
        if (preview.ok) {
          const data = await preview.json();
          if (isActive()) updateToday = renderTodayView(data, kundli);
        }
      } catch { /* The full year can still supply Today. */ }
      if (!isActive()) return;
      res = await Store.post(path, year, profileId, b, isCurrentYear, {
        canSave: data => isActive() && isCurrentYear(data)
      });
    }
    if (!res.ok) throw new Error("Daily request returned status " + res.status);
    const data = await res.json();
    if (!isActive()) return;
    if (!isFullYear(data)) throw new Error("Daily request did not return a full year");
    dailyData = data;
    if (updateToday) updateToday(data);
    else renderTodayView(data, kundli);
    renderGoodDaysView(dailyData);
  } catch (err) {
    if (!isActive()) return;
    const msg = "Today’s timings are unavailable right now.";
    const containers = updateToday ? ["container-gooddays"] : ["container-today", "container-gooddays"];
    containers.forEach(id => {
      const el = document.getElementById(id);
      if (el) el.innerHTML = `<div class="card"><div class="card-body">${msg}</div></div>`;
    });
  }
}
