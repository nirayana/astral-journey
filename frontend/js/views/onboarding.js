/**
 * Onboarding and people.
 * One form for first run. A three-step sheet (who, when, where) for adding and
 * editing one, plus the rail's person switcher. Profiles live in Store (local only).
 */

const RELATIONS = [
  { key: "me", label: "Me" }, { key: "partner", label: "Partner" }, { key: "family", label: "Family" },
  { key: "friend", label: "Friend" }, { key: "other", label: "Other" }
];

const TIME_ACCURACY = [
  { key: "exact", label: "Exact", note: "from a birth certificate or hospital record" },
  { key: "approx", label: "Roughly", note: "a family memory, give or take 15 minutes" },
  { key: "unknown", label: "Don't know", note: "we'll use noon and flag what depends on it" }
];

let onboarding = null;

function openOnboarding(mode = "first", profileId = null) {
  document.body.classList.remove("rail-open");
  const existing = profileId ? Store.getProfile(profileId) : null;
  const b = existing ? existing.birth : {};
  onboarding = {
    mode,
    id: existing ? existing.id : null,
    step: mode === "first" ? 0 : 1,
    draft: {
      name: existing ? existing.name : (mode === "first" ? "" : ""),
      relation: existing ? existing.relation : (mode === "first" || mode === "new" || !Store.profiles().length ? "me" : "partner"),
      date: existing ? `${b.year}-${String(b.month).padStart(2, "0")}-${String(b.day).padStart(2, "0")}` : "",
      time: existing ? `${String(b.hour).padStart(2, "0")}:${String(b.minute).padStart(2, "0")}` : "",
      accuracy: existing ? (existing.timeAccuracy || "exact") : "exact",
      place: b.place || "", lat: b.lat, lon: b.lon, tz_offset: b.tz_offset, time_zone: b.time_zone,
      ayanamsa: b.ayanamsa || "lahiri", node_type: b.node_type || "mean"
    }
  };
  const el = document.getElementById("onboarding");
  el.classList.toggle("first-run", mode === "first");
  el.classList.add("open");
  document.getElementById("mobile-tabbar").inert = true;
  el.setAttribute("aria-hidden", "false");
  document.body.classList.add("sheet-open");
  document.querySelector(".app").inert = true;
  renderOnboarding();
}

function closeOnboarding() {
  const el = document.getElementById("onboarding");
  el.classList.remove("open", "first-run");
  document.getElementById("mobile-tabbar").inert = false;
  el.setAttribute("aria-hidden", "true");
  document.body.classList.remove("sheet-open");
  document.querySelector(".app").inert = false;
  onboarding = null;
}

// The standalone birth chart uses these fields without a stored profile.
function birthTimeFields(draft, dateLabel = "Date") {
  return `
    <div class="ob-row">
      <div><label class="ob-label" for="ob-date">${dateLabel}</label><input id="ob-date" class="ob-input" type="date" min="1850-01-01" max="2049-12-31" value="${draft.date}"></div>
      <div><label class="ob-label" for="ob-time">Local time</label><input id="ob-time" class="ob-input" type="time" value="${draft.accuracy === "unknown" ? "12:00" : draft.time}" ${draft.accuracy === "unknown" ? "disabled" : ""}></div>
    </div>`;
}

function birthPlaceFields(draft, placeLabel = "City") {
  const hasPlace = draft.lat != null && draft.lon != null && (draft.tz_offset != null || draft.time_zone) && draft.place;
  const tz = draft.tz_offset;
  const tzLabel = tz == null ? escapeHtml(draft.time_zone || "") : `UTC${tz >= 0 ? "+" : "−"}${Math.floor(Math.abs(tz))}:${String(Math.round((Math.abs(tz) % 1) * 60)).padStart(2, "0")}`;
  return `
    <div class="autocomplete-container">
      <label class="ob-label" for="ob-place">${placeLabel}</label>
      <input id="ob-place" class="ob-input" type="text" autocomplete="off" placeholder="Start typing a city" value="${escapeHtml(draft.place || "")}">
      <div id="ob-city-dropdown" class="autocomplete-dropdown"></div>
    </div>
    <div class="ob-place-card ${hasPlace ? "" : "empty"}" id="ob-place-card">
      ${hasPlace ? `<strong>${escapeHtml(draft.place)}</strong><span>${Number(draft.lat).toFixed(2)}°, ${Number(draft.lon).toFixed(2)}° · ${tzLabel}</span>` : "Pick a city, or enter coordinates below."}
    </div>
    <details class="ob-more">
      <summary>Coordinates, time zone &amp; calculation settings</summary>
      <div class="ob-row three">
        <div><label class="ob-label" for="ob-lat">Latitude</label><input id="ob-lat" class="ob-input" type="number" step="0.0001" value="${draft.lat ?? ""}"></div>
        <div><label class="ob-label" for="ob-lon">Longitude</label><input id="ob-lon" class="ob-input" type="number" step="0.0001" value="${draft.lon ?? ""}"></div>
        <div><label class="ob-label" for="ob-tz">UTC offset</label><input id="ob-tz" class="ob-input" type="number" step="any" value="${draft.tz_offset ?? ""}"></div>
      </div>
      <p class="ob-hint">Use the offset that applied on the birth date, including daylight saving.</p>
      <div class="ob-row">
        <div><label class="ob-label" for="ob-ayanamsa">Ayanamsa</label>
          <select id="ob-ayanamsa" class="ob-input">
            ${[["lahiri", "Lahiri (Chitra Paksha)"], ["krishnamurti", "Krishnamurti (KP)"], ["raman", "B.V. Raman"], ["tropical", "Tropical (Sayana)"]]
              .map(([v, l]) => `<option value="${v}" ${draft.ayanamsa === v ? "selected" : ""}>${l}</option>`).join("")}
          </select></div>
        <div><label class="ob-label" for="ob-node">Nodes</label>
          <select id="ob-node" class="ob-input">
            <option value="mean" ${draft.node_type === "mean" ? "selected" : ""}>Mean node</option>
            <option value="true" ${draft.node_type === "true" ? "selected" : ""}>True node</option>
          </select></div>
      </div>
    </details>`;
}

function renderOnboarding() {
  const body = document.getElementById("onboarding-body");
  if (!body || !onboarding) return;
  const { step, draft, mode } = onboarding;
  const they = draft.relation === "me" ? "you" : "they";
  const dots = [1, 2, 3];
  const progress = step > 0 ? `<div class="ob-dots">${dots.map(n => `<span class="${n === step ? "on" : n < step ? "done" : ""}"></span>`).join("")}</div>` : "";
  const closeBtn = mode === "first" ? "" :
    `<button class="icon-btn ob-close" onclick="closeOnboarding()" aria-label="Close"><svg viewBox="0 0 24 24"><path d="M6 6l12 12M18 6L6 18"/></svg></button>`;

  let html = "";
  if (step === 0) {
    html = `
      <div class="ob-welcome">
        <div class="ob-brand"><img src="/logo.png" alt="" width="36" height="36">Astral Journey</div>
        <h2 tabindex="-1">Create your birth chart</h2>
        <label class="ob-label" for="ob-name">Name <span>(optional)</span></label>
        <input id="ob-name" class="ob-input" autocomplete="off" placeholder="Name or nickname" value="${escapeHtml(draft.name)}">
        ${birthTimeFields(draft, "Birth date")}
        <label class="ob-unknown"><input type="checkbox" id="ob-unknown" ${draft.accuracy === "unknown" ? "checked" : ""}> I don’t know the time${draft.accuracy === "unknown" ? " · Using noon" : ""}</label>
        ${birthPlaceFields(draft, "Birthplace")}
        <p class="ob-error" id="ob-error" role="alert"></p>
        <button class="btn btn-lg" id="ob-next" onclick="obNext()">Create chart</button>
        <button class="ob-sample" id="ob-sample" onclick="loadSampleChart()">Load sample chart <span>· Princess Diana</span></button>
        <p class="ob-privacy">AstralEngine calculates your chart on our server. Your saved charts and last screen stay in this browser.</p>
      </div>`;
  } else if (step === 1) {
    html = `
      <div class="ob-step">
        <div class="eyebrow">${mode === "edit" ? "Edit person" : "Step 1 of 3"}</div>
        <h2>Whose sky is this?</h2>
        <p class="ob-hint">You can use a nickname. We send birth details to AstralEngine for calculation. This browser saves the chart.</p>
        <label class="ob-label" for="ob-name">Name</label>
        <input id="ob-name" class="ob-input" type="text" autocomplete="off" placeholder="${draft.relation === "me" ? "Your name" : "Their name"}" value="${escapeHtml(draft.name)}">
        <div class="ob-label">They are</div>
        <div class="ob-chips">${RELATIONS.map(r => `<button class="ob-chip ${draft.relation === r.key ? "on" : ""}" data-rel="${r.key}">${r.label}</button>`).join("")}</div>
        <p class="ob-error" id="ob-error"></p>
      </div>`;
  } else if (step === 2) {
    html = `
      <div class="ob-step">
        <div class="eyebrow">${mode === "edit" ? "Edit person" : "Step 2 of 3"}</div>
        <h2>When were ${they} born?</h2>
        ${birthTimeFields(draft)}
        <div class="ob-label">How sure is the time?</div>
        <div class="ob-accuracy">
          ${TIME_ACCURACY.map(a => `<button class="ob-acc ${draft.accuracy === a.key ? "on" : ""}" data-acc="${a.key}"><strong>${a.label}</strong><small>${a.note}</small></button>`).join("")}
        </div>
        <p class="ob-hint">The Ascendant moves a degree every four minutes. If the time is rough, the <b>Birth Time</b> view shows exactly what it changes.</p>
        <p class="ob-error" id="ob-error"></p>
      </div>`;
  } else {
    html = `
      <div class="ob-step">
        <div class="eyebrow">${mode === "edit" ? "Edit person" : "Step 3 of 3"}</div>
        <h2>Where were ${they} born?</h2>
        ${birthPlaceFields(draft)}
        <p class="ob-error" id="ob-error"></p>
      </div>`;
  }

  const footer = step === 0 ? "" : `
    <div class="ob-footer">
      ${step > 1 ? `<button class="btn btn-night" onclick="obBack()">Back</button>` : "<span></span>"}
      <button class="btn btn-night primary" id="ob-next" onclick="obNext()">${step < 3 ? "Next" : mode === "edit" ? "Save changes" : "Create chart"}</button>
    </div>`;

  body.innerHTML = `${closeBtn}${progress}${html}${footer}`;
  wireOnboardingStep();
}

function wireOnboardingStep() {
  const { step, draft } = onboarding;
  const focusFirst = sel => { const el = document.querySelector(sel); if (el && !el.disabled) setTimeout(() => el.focus(), 60); };

  if (step === 0) {
    document.getElementById("ob-name").oninput = e => { draft.name = e.target.value; };
    document.getElementById("ob-unknown").onchange = e => {
      draft.accuracy = e.target.checked ? "unknown" : "exact";
      if (draft.time_zone) draft.tz_offset = null;
      renderOnboarding();
      document.getElementById("ob-unknown").focus();
    };
    document.querySelector(".ob-welcome h2").focus({preventScroll:true});
  }
  if (step === 1) {
    document.querySelectorAll(".ob-chip").forEach(c => c.onclick = () => {
      draft.relation = c.getAttribute("data-rel");
      document.querySelectorAll(".ob-chip").forEach(x => x.classList.toggle("on", x === c));
    });
    document.getElementById("ob-name").oninput = e => { draft.name = e.target.value; };
    focusFirst("#ob-name");
  }
  if (step === 0 || step === 2) {
    document.getElementById("ob-date").oninput = e => { draft.date = e.target.value; if (draft.time_zone) draft.tz_offset = null; };
    document.getElementById("ob-time").oninput = e => { draft.time = e.target.value; if (draft.time_zone) draft.tz_offset = null; };
    document.querySelectorAll(".ob-acc").forEach(c => c.onclick = () => {
      draft.accuracy = c.getAttribute("data-acc");
      if (draft.accuracy === "unknown") {
        draft.time = "12:00";
        if (draft.time_zone) draft.tz_offset = null;
      }
      renderOnboarding();
    });
    if (step) focusFirst("#ob-date");
  }
  if (step === 0 || step === 3) {
    setupCityAutocomplete("ob-place", "ob-city-dropdown", city => {
      draft.place = `${city.name}, ${city.country}`;
      draft.lat = city.lat; draft.lon = city.lon; draft.time_zone = city.time_zone; draft.tz_offset = null;
      renderOnboarding();
      if (!step) document.getElementById("ob-next").focus();
    });
    ["lat", "lon", "tz"].forEach(k => {
      document.getElementById(`ob-${k}`).oninput = e => {
        const v = e.target.value === "" ? null : parseFloat(e.target.value);
        if (k === "tz") draft.tz_offset = v;
        else { draft[k] = v; draft.time_zone = null; }
        if (!draft.place && k !== "tz") draft.place = "Custom location";
      };
    });
    document.getElementById("ob-place").addEventListener("input", e => {
      draft.place = e.target.value;
      draft.lat = draft.lon = draft.time_zone = draft.tz_offset = null;
      for (const key of ["lat", "lon", "tz"]) document.getElementById("ob-" + key).value = "";
      document.getElementById("ob-place-card").textContent = "Select a city below.";
    });
    document.getElementById("ob-ayanamsa").onchange = e => { draft.ayanamsa = e.target.value; };
    document.getElementById("ob-node").onchange = e => { draft.node_type = e.target.value; };
    if (step) focusFirst("#ob-place");
  }

  const body = document.getElementById("onboarding-body");
  body.oninput = () => obError("");
  body.onkeydown = e => {
    if (e.key === "Enter" && e.target.matches("input:not([type=checkbox])") && !document.querySelector("#ob-city-dropdown[style*='block']")) {
      e.preventDefault();
      obNext();
    }
  };
}

function obError(msg) {
  const el = document.getElementById("ob-error");
  if (el) el.textContent = msg;
}

function obBack() {
  if (!onboarding) return;
  onboarding.step = Math.max(1, onboarding.step - 1);
  renderOnboarding();
}

async function obNext() {
  if (!onboarding || onboarding.busy) return;
  const { step, draft } = onboarding;
  if (step === 1 && !draft.name.trim()) return obError("Add a name so you can find this person later.");
  if (step === 0 || step === 2) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(draft.date)) return obError("Pick the date of birth.");
    if (draft.date < "1850-01-01" || draft.date > "2049-12-31") return obError("Choose a date between 1850 and 2049.");
    if (draft.accuracy !== "unknown" && !/^\d{2}:\d{2}/.test(draft.time)) return obError("Add the local time of birth, or choose “Don't know”.");
  }
  if (step === 0 || step === 3) {
    if (draft.lat != null && draft.lon != null && draft.time_zone && draft.tz_offset == null) {
      const [year, month, day] = draft.date.split("-").map(Number);
      const [hour, minute] = (draft.accuracy === "unknown" ? "12:00" : draft.time).split(":").map(Number);
      const sheet = onboarding;
      sheet.busy = true;
      const form = document.getElementById("onboarding-body");
      form.inert = true;
      try {
        const res = await fetch("/api/offset", {
          method: "POST", headers: {"Content-Type": "application/json"},
          body: JSON.stringify({year, month, day, hour, minute, time_zone: draft.time_zone})
        });
        const answer = await res.json();
        if (onboarding?.draft !== draft || onboarding.step !== step) return;
        if (!res.ok) return obError(answer.error);
        draft.tz_offset = answer.tz_offset;
      } catch { return obError("Check your connection or enter the UTC offset."); }
      finally { sheet.busy = false; form.inert = false; }
    }
    if (Math.abs(draft.lat) > 90 || Math.abs(draft.lon) > 180 || Math.abs(draft.tz_offset) > 14)
      return obError("Check latitude, longitude and UTC offset.");
    if (draft.lat == null || draft.lon == null || draft.tz_offset == null || isNaN(draft.lat) || isNaN(draft.lon) || isNaN(draft.tz_offset)) {
      return obError("Choose a city from the list, or enter latitude, longitude and UTC offset.");
    }
    return finishOnboarding();
  }
  onboarding.step += 1;
  renderOnboarding();
}

async function finishOnboarding() {
  const { draft, mode, id } = onboarding;
  const [year, month, day] = draft.date.split("-").map(Number);
  const [hour, minute] = (draft.accuracy === "unknown" ? "12:00" : draft.time).split(":").map(Number);
  const profile = {
    id: id || undefined,
    name: draft.name.trim() || "My chart",
    relation: draft.relation,
    timeAccuracy: draft.accuracy,
    birth: {
      year, month, day, hour, minute, second: 0,
      place: draft.place || "Custom location", lat: Number(draft.lat), lon: Number(draft.lon),
      tz_offset: Number(draft.tz_offset), time_zone: draft.time_zone, ayanamsa: draft.ayanamsa, node_type: draft.node_type
    }
  };
  if (mode === "first") return openFirstChart(profile, "ob-next");
  const saved = Store.saveProfile(profile);
  const makeActive = mode !== "edit" || saved.id === currentProfileId;

  const btn = document.getElementById("ob-next");
  if (btn) { btn.disabled = true; btn.textContent = "Mapping the sky…"; }
  document.getElementById("onboarding").classList.add("revealing");

  if (makeActive || saved.id === currentProfileId) {
    if (!await activateProfile(saved.id)) {
      document.getElementById("onboarding").classList.remove("revealing");
      if (btn) { btn.disabled = false; btn.textContent = "Try again"; }
      if (onboarding) onboarding.id = saved.id;
      return;
    }
    if (mode === "add" || mode === "new") location.hash = "chart";
  }
  setTimeout(() => {
    document.getElementById("onboarding").classList.remove("revealing");
    closeOnboarding();
    populateSynastryPeople();
    if (currentViewId() === "people") renderPeopleView();
    if (makeActive && saved.timeAccuracy !== "exact") location.hash = "birthtime";
  }, 700);
}

async function openFirstChart(profile, buttonId) {
  const sheet = onboarding;
  sheet.busy = true;
  const body = document.getElementById("onboarding-body");
  const button = document.getElementById(buttonId);
  const label = button.innerHTML;
  obError("");
  body.inert = true;
  button.textContent = "Calculating…";
  try {
    if (!await activateProfile(null, profile)) return;
    closeOnboarding();
    const heading = document.querySelector(".view.active h1");
    if (heading) {
      heading.tabIndex = -1;
      heading.focus({preventScroll:true});
    }
  } finally {
    sheet.busy = false;
    body.inert = false;
    button.innerHTML = label;
    if (onboarding === sheet) button.focus();
  }
}
