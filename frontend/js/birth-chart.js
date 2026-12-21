// This page has no profile store. Only the current chart lives in memory.
const byId = id => document.getElementById(id);
const dialog = document.querySelector("dialog");
const form = byId("form");
const sample = {
  year: 1995, month: 5, day: 12, hour: 7, minute: 35, place: "Pune, India",
  lat: 18.5196, lon: 73.8554, time_zone: "Asia/Kolkata", ayanamsa: "lahiri", node_type: "mean"
};
const bodies = ["Ascendant", ...PLANET_ORDER, "Uranus", "Neptune", "Pluto"];
const pad = n => String(n).padStart(2, "0");
let birth, chart, selectedCity, pending;
let layout = Store.pref("chartStyle","north");
let active = "Ascendant";

byId("fields").innerHTML = birthTimeFields({ date: "", time: "" }) + birthPlaceFields({});
const field = key => byId("ob-" + key);
Object.assign(field("date"), { min: "1850-01-01", max: "2049-12-31", required: true });
field("time").required = true;
for (const [key, max] of [["lat", 90], ["lon", 180], ["tz", 14]]) {
  Object.assign(field(key), { min: -max, max, step: "any" });
}
field("tz").placeholder = "Auto";
form.querySelector(".ob-hint").textContent =
  "Leave the offset blank for a selected city. To override it, enter hours from UTC at birth, including daylight saving.";
form.addEventListener("invalid", e => {
  const details = e.target.closest("details");
  if (details) details.open = true;
}, true);

function setLocation(place) {
  selectedCity = place?.time_zone;
  field("lat").value = place?.lat ?? "";
  field("lon").value = place?.lon ?? "";
  field("tz").value = place?.tz_offset ?? "";
  field("place-card").textContent = selectedCity
    ? "Time zone at birth · " + selectedCity.replaceAll("_", " ")
    : "Select a city or enter coordinates and a UTC offset below.";
}

setupCityAutocomplete("ob-place", "ob-city-dropdown", setLocation);
field("place").addEventListener("input", () => setLocation(null));
for (const key of ["lat", "lon"]) {
  field(key).addEventListener("input", () => {
    if (!selectedCity) return;
    selectedCity = null;
    field("place").value = "";
    field("place-card").textContent = "Custom coordinates. Enter the UTC offset at birth.";
  });
}

function openForm(b) {
  form.reset();
  byId("error").textContent = "";
  field("city-dropdown").style.display = "none";
  form.querySelector("details").open = Boolean(b && !b.time_zone);
  if (b) {
    field("date").value = [b.year, pad(b.month), pad(b.day)].join("-");
    field("time").value = pad(b.hour) + ":" + pad(b.minute);
    field("place").value = b.place;
    field("ayanamsa").value = b.ayanamsa;
    field("node").value = b.node_type;
  }
  setLocation(b);
  dialog.showModal();
  field("date").focus();
}

byId("new").onclick = () => openForm(null);
byId("edit").onclick = () => openForm(birth);
byId("close").onclick = () => { pending?.abort(); dialog.close(); };
dialog.addEventListener("cancel", () => pending?.abort());

form.onsubmit = e => {
  e.preventDefault();
  const [year, month, day] = field("date").value.split("-").map(Number);
  const [hour, minute] = field("time").value.split(":").map(Number);
  if (!field("lat").value || !field("lon").value || (!selectedCity && !field("tz").value)) {
    byId("error").textContent = "Choose a city or enter latitude, longitude and UTC offset.";
    return;
  }
  const data = {
    year, month, day, hour, minute, place: field("place").value.trim() || "Custom location",
    lat: field("lat").valueAsNumber, lon: field("lon").valueAsNumber, time_zone: selectedCity,
    ayanamsa: field("ayanamsa").value, node_type: field("node").value
  };
  if (field("tz").value) data.tz_offset = field("tz").valueAsNumber;
  calculate(data);
};

async function calculate(data) {
  pending?.abort();
  const request = pending = new AbortController();
  const submit = form.querySelector("[type=submit]");
  const message = byId(data === sample ? "status" : "error");
  submit.disabled = true;
  submit.textContent = "Calculating…";
  message.textContent = "";
  try {
    const { place, ...payload } = data;
    const response = await fetch("/api/birth-chart", {
      method: "POST", signal: request.signal, headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload)
    });
    const result = await response.json();
    if (!response.ok) {
      message.textContent = result.error || "Check your birth details.";
      return;
    }
    birth = data;
    chart = result;
    active = "Ascendant";
    render();
    if (data !== sample) dialog.close();
    byId("status").textContent = "";
  } catch (error) {
    if (!request.signal.aborted) message.textContent = "Could not load the chart. Check your connection and try again.";
  } finally {
    if (pending === request) {
      pending = null;
      submit.disabled = false;
      submit.textContent = "Calculate chart";
    }
  }
}

function offset(hours) {
  const seconds = Math.round(Math.abs(hours) * 3600);
  const parts = [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60];
  if (seconds % 60) parts.push(seconds % 60);
  return "UTC" + (hours < 0 ? "−" : "+") + parts.map(pad).join(":");
}

const position = name => name === "Ascendant" ? chart.ascendant : chart.planets[name];
const degrees = p => p.dms.replace("'", "′").replace('"', "″").replaceAll(" ", "");

function selectBody(name) {
  active = name;
  const p = position(name);
  const renderChart = layout === "north" ? renderNorthIndianChart : renderSouthIndianChart;
  byId("diagram").innerHTML = renderChart(chart.vargas.D1, chart.planets, {
    markAscendant: true,
    selectedPlanet: name === "Ascendant" ? null : name
  });
  document.querySelectorAll("[data-body]").forEach(el => {
    const selected = el.dataset.body === name;
    el.classList.toggle("active", selected);
    if (el.tagName === "BUTTON") el.setAttribute("aria-pressed", selected);
  });
  byId("focus-name").textContent = name + " in " + p.sign;
  const aspectText = describeDrishti(chart.vargas.D1, name);
  byId("focus-details").textContent = [
    degrees(p),
    "House " + (p.house || 1),
    p.nakshatra + " · Pada " + p.pada,
    aspectText
  ].filter(Boolean).join("  ·  ");
}

function draw() {
  for (const style of ["north", "south"]) byId(style).setAttribute("aria-pressed", layout === style);
  if (!chart) return;
  selectBody(active);
}

function render() {
  const b = birth;
  byId("kind").textContent = b === sample ? "Sample · Rashi D1" : "Rashi D1";
  byId("birth").textContent = [b.day + " " + MONTHS_SHORT[b.month - 1] + " " + b.year,
    pad(b.hour) + ":" + pad(b.minute) + " " + offset(chart.tz_offset), b.place].join(" · ");
  byId("settings").textContent = field("ayanamsa").querySelector('[value="' + b.ayanamsa + '"]').textContent
    + " · " + (b.node_type === "mean" ? "Mean" : "True") + " nodes";
  byId("bodies").replaceChildren(...bodies.map(name => {
    const p = position(name);
    const tr = document.createElement("tr");
    const button = document.createElement("button");
    button.dataset.body = name;
    button.textContent = name + (p.is_retrograde ? " [R]" : "") + (p.is_combust ? "*" : "");
    tr.insertCell().append(button);
    const sign = tr.insertCell();
    const degree = document.createElement("small");
    degree.textContent = degrees(p);
    sign.append(p.sign, " ", degree);
    tr.insertCell().textContent = p.house || 1;
    tr.insertCell().textContent = p.nakshatra + " " + p.pada;
    tr.onclick = () => selectBody(name);
    return tr;
  }));
  draw();
  byId("edit").hidden = false;
  byId("results").hidden = false;
}

byId("diagram").onclick = e => {
  const name = e.target.dataset.body;
  if (name) selectBody(name);
};
for (const style of ["north", "south"]) {
  byId(style).onclick = () => { layout = style; Store.setPref("chartStyle",style); draw(); };
}
calculate(sample);
