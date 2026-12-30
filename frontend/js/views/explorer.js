// Keep specialist tables together, one click from the birth chart.
const referenceTools = {
  drishti: ["Drishti", "Select a planet to trace its whole-sign aspects. Count its occupied house as one, forward in zodiac order. In this display Rahu has 5th, 7th and 9th aspects; Ketu aspects are not drawn. Traditions differ.", renderAspectIndex],
  divisions: ["Divisional table", "Compare signs or houses across all 16 divisions. Choose a division to open its chart.", renderDivisions],
  kp: ["KP star and sub-lords", "Krishnamurti ayanamsa for this table. Your saved birth chart keeps its own settings.", renderKp],
  patterns: ["Yogas and doshas", "Mangal dosha, Sade Sati, Kaal Sarp and the yogas in this chart.", (el, k) => {
    el.innerHTML = renderDoshasAndYogas(k.mangal_dosha, k.sade_sati, k.kaal_sarp, k.yogas, k.life_events?.windows);
  }],
  signatures: ["Birth star and signatures", "Name syllables, lunar phase, karakas and vargottama placements.", (_,k) => renderSignaturesView(k)],
  glossary: ["Glossary", "Terms used in your Astral Journey reading.", renderGlossary],
  lifeweeks: ["Life in weeks", "A 90-year view of planetary periods and returns.", (_,k) => renderLifeWeeksView(k)],
  dance: ["Planetary dance", "Explore the geometry of the planets over time.", (_,k) => {renderDanceView(k); startDance(k);}]
};

function registerReferenceTools() {
  const options = Object.entries(referenceTools);
  for (const [id,[title, note, render]] of options) {
    const section = document.createElement("section");
    section.className = "view";
    section.id = "view-" + id;
    section.dataset.title = title;
    section.dataset.chartTool = "true";
    section.innerHTML = `<header class="view-head">
      <select class="tool-select" aria-label="Reference tools">${options.map(([key,[label]]) =>
        `<option value="${key}">${label}</option>`).join("")}</select>
      <h1>${title}</h1><p class="lede">${note}</p></header>
      <div id="container-${id}"></div>`;
    const picker = section.querySelector("select");
    picker.value = id;
    picker.onchange = () => { location.hash = picker.value; picker.value = id; };
    document.querySelector(".colophon").before(section);
    registerLazyView(id, () => render(section.lastElementChild, currentKundli));
  }
}

function referenceTable(head, rows) {
  return `<div class="card table-responsive"><table class="vedic-table reference-table">
    <thead><tr>${head.map(h=>`<th scope="col">${h}</th>`).join("")}</tr></thead>
    <tbody>${rows.map(([label,...cells])=>`<tr><th scope="row">${label}</th>
      ${cells.map(c=>`<td>${c}</td>`).join("")}</tr>`).join("")}</tbody>
  </table></div>`;
}

function renderAspectIndex(el, k, selected = "Jupiter") {
  const v = k.vargas.D1;
  const targets = Object.fromEntries(CHART_BODIES.map(name=>[name,drishtiTargets(v,name)]));
  el.innerHTML = `<div class="ios-columns"><div>
    ${renderInteractiveChartBlock({containerId:"aspect-map",varga:v,rawPlanets:k.planets,selectedPlanet:selected})}
    <button type="button" class="topbar-pill-btn gap-top" id="save-map">Save chart image ↓</button>
    </div><div class="card aspect-list">
    ${CHART_BODIES.map(name=>{
      const received = CHART_BODIES.filter(p=>targets[p].some(t=>t.planets.includes(name)));
      return `<button type="button" value="${name}" aria-pressed="${name===selected}">
        ${planetGlyphHtml(name,30)}<span><strong>${name} · H${v.placements[name].house}</strong>
        <span>${targets[name].map(t=>`${chartOrd(t.aspect)} → H${t.house} ${t.sign}`).join(" · ") || "No aspects shown"}</span>
        <small>Receives from ${received.join(", ") || "no planet"}</small></span></button>`;
    }).join("")}</div></div>`;
  const select = name => renderAspectIndex(el,k,name);
  bindInteractiveChartClicks(el,()=>selected,select);
  el.querySelectorAll(".aspect-list button").forEach(b=>b.onclick=()=>{
    select(b.value);
    el.querySelector('button[aria-pressed="true"]')?.focus({preventScroll:true});
    if (innerWidth < 768) el.scrollIntoView({block:"start"});
  });
  el.querySelector("#save-map").onclick = () => saveChartImage(el.querySelector(".chart-svg-stage svg"));
}

function saveChartImage(svg) {
  const copy = svg.cloneNode(true);
  const original = svg.querySelectorAll("*");
  copy.querySelectorAll("*").forEach((element,i)=>{
    const style = getComputedStyle(original[i]);
    for (const property of ["fill","stroke","font-size","font-weight","font-family","stop-color"]) {
      const value = style.getPropertyValue(property);
      if (!value.includes("url(")) element.style.setProperty(property,value);
    }
    element.removeAttribute("data-tooltip");
  });
  copy.setAttribute("width", "1600");
  copy.setAttribute("height", "1600");
  const img = new Image();
  const bg = getComputedStyle(document.documentElement).getPropertyValue("--bg-card");
  img.onload = () => {
    const canvas = document.createElement("canvas");
    canvas.width = canvas.height = 1600;
    const ctx = canvas.getContext("2d");
    ctx.fillStyle = bg;
    ctx.fillRect(0,0,1600,1600);
    ctx.drawImage(img,0,0);
    const a = document.createElement("a");
    a.download = "astral-journey.png";
    a.href = canvas.toDataURL();
    a.click();
  };
  img.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(new XMLSerializer().serializeToString(copy));
}

function renderDivisions(el,k) {
  const bodies = ["Ascendant", ...CHART_BODIES];
  el.innerHTML = '<select class="tool-select" aria-label="Compare placements"><option>Signs</option><option>Houses</option></select><div></div>';
  const select = el.firstElementChild;
  select.onchange = () => {
    el.lastElementChild.innerHTML = referenceTable(["Chart",...bodies.map(n=>PLANET_SHORT[n] || "Asc")],
      VARGA_CODES.map(code=>[`<a href="#charts" data-code="${code}">${code}</a>`,...bodies.map(n=>{
        const p = k.vargas[code].placements[n];
        return select.value === "Signs" ? p.sign : p.house;
      })]));
  };
  el.onclick = e => {
    if (e.target.dataset.code) {
      activeVargaCode = e.target.dataset.code;
      allChartsCompareGrid = false;
      delete lazyRenderedFor.charts;
    }
  };
  select.onchange();
}

async function renderKp(el,k) {
  el.textContent = "Calculating sub-lords…";
  try {
    const response = await fetch("/api/birth-chart", {method:"POST",headers:{"Content-Type":"application/json"},
      body:JSON.stringify({...k.birth_input,ayanamsa:"krishnamurti"})});
    if (!response.ok) throw Error();
    const kp = await response.json();
    if (k !== currentKundli) return;
    el.innerHTML = referenceTable(["Body","Sign","Degree","Sign lord","Nakshatra","Star lord","Sub-lord"],
      ["Ascendant",...CHART_BODIES].map(name=>{
        const p = name === "Ascendant" ? kp.ascendant : kp.planets[name];
        return [name,p.sign,p.dms,p.sign_lord,p.nakshatra,p.nakshatra_lord,p.sub_lord];
      }));
  } catch {
    if (k === currentKundli) el.textContent = "Could not calculate KP positions. Reopen this report to retry.";
    delete lazyRenderedFor.kp;
  }
}

async function renderGlossary(el,k) {
  el.textContent = "Loading terms…";
  const reading = await ensureReadingData(k);
  if (k !== currentKundli) return;
  if (!reading) {
    delete lazyRenderedFor.glossary;
    el.textContent = "Could not load terms. Reopen the glossary to retry.";
    return;
  }
  el.innerHTML = `<input type="search" class="tool-select" aria-label="Search terms" placeholder="Search terms">
    <dl class="card term-list">${reading.glossary.map(t=>`<div><dt>${escapeHtml(t.term)}</dt>
    <dd>${escapeHtml(t.term === "Aspect (drishti)" && t.meaning.includes("Rahu and Ketu cast none here.")
      ? t.meaning + " This describes the current reading engine; the chart diagrams and Drishti reference tool separately show Rahu’s 5th, 7th and 9th sign aspects, counted forward. Ketu is not shown. Traditions differ."
      : t.meaning)}</dd></div>`).join("")}</dl><p hidden>No matching terms.</p>`;
  el.firstElementChild.oninput = e => {
    const q = e.target.value.trim().toLowerCase();
    for (const row of el.querySelectorAll("dl div")) row.hidden = !row.textContent.toLowerCase().includes(q);
    el.lastElementChild.hidden = !!el.querySelector("dl div:not([hidden])");
  };
}
