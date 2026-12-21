// One set of preferences, applied to every chart and reading.
function setupSettings() {
  const panel = document.getElementById("settings");
  const groups = [
    ["chartStyle", "Chart layout", [["north","North Indian"],["south","South Indian"]], setGlobalChartStyle],
    ["theme", "Appearance", [["auto","System"],["light","Light"],["dark","Dark"]], setThemeAppearance],
    ["depth", "Reading depth", [["detailed","Detailed"],["simple","Simple"]], setReadingDepth]
  ];
  for (const [key, title, choices, apply] of groups) {
    const group = document.createElement("fieldset");
    group.innerHTML = `<legend>${title}</legend><div class="ios-segmented">${choices.map(([value, label]) =>
      `<button type="button" class="seg-option" value="${value}">${label}</button>`).join("")}</div>`;
    const update = () => {
      const preference = Store.pref(key, choices[0][0]);
      for (const button of group.querySelectorAll("button")) {
        button.classList.toggle("active", button.value === preference);
        button.setAttribute("aria-pressed", button.value === preference);
      }
    };
    group.onclick = event => {
      const button = event.target.closest("button");
      if (button) {
        apply(button.value);
        update();
      }
    };
    panel.addEventListener("open-settings", update);
    panel.querySelector(".settings-fields").append(group);
  }
  document.getElementById("btn-settings").onclick = () => {
    closePersonPopover();
    panel.dispatchEvent(new Event("open-settings"));
    panel.showModal();
  };
  panel.addEventListener("click", e => {
    if (e.target === panel || e.target.closest("a")) panel.close();
  });
}

// Each level follows the parent selected on its left. Swift resolves the
// active interval to an instant, while the printed dates use the birth clock.
function renderPeriodTables(d, root) {
  const levels = ["Mahadasha", "Antardasha", "Pratyantardasha"];
  const active = list => list.find(p => p.is_active) || list[0];
  let maha = active(d.mahadashas);
  if (!maha) return;
  let antar = active(maha.antardashas);
  const running = d.current_running;
  root.innerHTML = `<div class="period-head">
    <div><div class="ios-eyebrow">Current period</div>
      <h2>${running ? [running.mahadasha, running.antardasha, running.pratyantardasha].map(escapeHtml).join(" · ") : "Outside the cycle"}</h2>
      <p>Balance at birth · ${escapeHtml(d.balance_at_birth)}</p></div>
    ${running ? '<button type="button" class="topbar-pill-btn">Show current</button>' : ""}
    </div><div class="period-columns"></div>`;
  const columns = root.querySelector(".period-columns");
  function draw(focus) {
    const lists = [d.mahadashas, maha.antardashas, antar?.pratyantardashas || []];
    columns.innerHTML = lists.map((list, i) =>
      `<section class="card">
        <div class="card-header"><h3>${levels[i]}</h3></div>
        ${list.map((p, j) => {
          const selected = p === maha || p === antar;
          const tag = i < 2 ? "button" : "div";
          const attrs = i < 2 ? `type="button" aria-pressed="${selected}" data-level="${i}" data-row="${j}"` : "";
          return `<${tag} class="period-row" ${attrs}>
            ${planetGlyphHtml(p.lord, 26)}
            <span><strong>${escapeHtml(p.lord)}</strong>${p.is_active ? '<small class="period-now">Now</small>' : ""}
            <span class="period-dates">${escapeHtml(prettyDMY(p.start_date))} – ${escapeHtml(prettyDMY(p.end_date))}</span></span>
            ${i < 2 ? '<span aria-hidden="true">›</span>' : ""}
          </${tag}>`;
        }).join("")}
      </section>`).join("");
    if (focus) {
      const target = columns.children[focus.level + 1];
      columns.children[focus.level].querySelector('[aria-pressed="true"]').focus({preventScroll:true});
      if (target.getBoundingClientRect().top >= innerHeight - 100) target.scrollIntoView({block:"start"});
    }
  }
  columns.onclick = event => {
    const button = event.target.closest("button");
    if (!button) return;
    const {level,row} = button.dataset;
    if (level === "0") {
      maha = d.mahadashas[row];
      antar = active(maha.antardashas);
    } else antar = maha.antardashas[row];
    draw({level:Number(level)});
  };
  const reset = root.querySelector("button");
  if (reset) reset.onclick = () => {
    maha = active(d.mahadashas);
    antar = active(maha.antardashas);
    draw();
  };
  draw();
}
