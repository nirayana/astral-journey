/**
 * App shell: hash routing matching iOS/iPadOS 3.4 SplitRoot + AppTabs,
 * sidebar Full Screen toggle, mobile tab bar + back breadcrumb, and Person Popover.
 */

const DEFAULT_VIEW = "chart";
const LAZY_VIEWS = {};
const lazyRenderedFor = {};
let dataVersion = 0;

// Map legacy hash names from older links so bookmarks continue working cleanly
const LEGACY_HASH_ALIASES = {
  blueprint: "strength",
  story: "patterns",
  deep: "panchang",
  reading: "explained"
};

function registerLazyView(viewId, renderFn) {
  LAZY_VIEWS[viewId] = renderFn;
}

function markDataChanged() {
  dataVersion++;
  const active = currentViewId();
  if (active) runLazy(active);
}

function currentViewId() {
  const raw = (location.hash || "").replace("#", "");
  const id = LEGACY_HASH_ALIASES[raw] || raw;
  return document.getElementById(`view-${id}`) ? id : DEFAULT_VIEW;
}

function runLazy(viewId) {
  const fn = LAZY_VIEWS[viewId];
  if (!fn || lazyRenderedFor[viewId] === dataVersion || !currentKundli) return false;
  lazyRenderedFor[viewId] = dataVersion;
  fn();
  return true;
}

function showView(viewId) {
  const target = document.getElementById(`view-${viewId}`);
  if (!target) return;
  if (currentProfileId && Store.pref('lastView') !== viewId) Store.setPref('lastView', viewId);

  document.querySelectorAll(".view").forEach(v => v.classList.toggle("active", v === target));
  document.querySelectorAll(".rail-link").forEach(a => {
    const on = a.dataset.view === (Object.hasOwn(referenceTools,viewId) ? "drishti" : viewId);
    a.classList.toggle("active", on);
    if (on) a.setAttribute("aria-current", "page");
    else a.removeAttribute("aria-current");
  });

  // Mobile bottom tab bar highlights its owning tab (Chart sub-tools keep Chart tab active)
  const isChartTool = target.hasAttribute("data-chart-tool");
  const tabOwner = ["dashas", "people"].includes(viewId) ? viewId :
    isChartTool ? "chart" : viewId === "alerts" ? "gooddays" : viewId;
  document.querySelectorAll(".tabbar-item").forEach(t => {
    const on = t.getAttribute("data-tab") === tabOwner;
    t.classList.toggle("active", on);
    if (on) t.setAttribute("aria-current", "page");
    else t.removeAttribute("aria-current");
  });

  // Show `← Chart` back pill whenever inside a Chart sub-tool (helpful in Full screen or mobile)
  const backBtn = document.getElementById("topbar-back-btn");
  if (backBtn) backBtn.hidden = !isChartTool;

  const title = target.getAttribute("data-title") || "Astral Journey";
  document.title = `${title} · Astral Journey`;

  hideTooltip();
  if (typeof closePersonPopover === "function") closePersonPopover();
  document.body.classList.remove("rail-open");
  window.scrollTo({ top: 0, behavior: "instant" });
  if (viewId !== "dance") stopDance();
  const rendered = runLazy(viewId);
  if (!rendered && viewId === "dance" && currentKundli) startDance(currentKundli);
}

function toggleWideFullScreen() {
  const full = document.body.classList.toggle("wide-fullscreen");
  Store.setPref("wideFullScreen", full);
  const lbl = document.getElementById("fullscreen-label");
  if (lbl) lbl.textContent = full ? "Show screens" : "Full screen";
  document.getElementById("topbar-fullscreen-btn")?.setAttribute("aria-label", full ? "Show screens" : "Full screen");
}

function setupShell() {
  if (Store.pref("wideFullScreen", false)) {
    document.body.classList.add("wide-fullscreen");
    const lbl = document.getElementById("fullscreen-label");
    if (lbl) lbl.textContent = "Show screens";
    document.getElementById("topbar-fullscreen-btn")?.setAttribute("aria-label", "Show screens");
  }

  window.addEventListener("hashchange", () => showView(currentViewId()));

  const banner = document.getElementById("claude-banner");
  if (banner) {
    banner.hidden = Store.pref("claudeBannerDismissed", false);
    document.getElementById("dismiss-claude-banner")?.addEventListener("click", () => {
      Store.setPref("claudeBannerDismissed", true);
      banner.hidden = true;
    });
  }
  const canvas = document.getElementById("chart-canvas-dialog");
  document.getElementById("canvas-done")?.addEventListener("click", () => canvas.close());
  canvas?.addEventListener("close", () => {
    document.body.classList.remove("chart-canvas-open");
    restoreCanvasOrigin();
  });
  const fsBtn = document.getElementById("topbar-fullscreen-btn");
  if (fsBtn) fsBtn.addEventListener("click", toggleWideFullScreen);

  const railPersonBtn = document.getElementById("rail-person-btn");
  if (railPersonBtn) railPersonBtn.addEventListener("click", (e) => {
    e.stopPropagation();
    openPersonPopover(railPersonBtn);
  });

  const topPersonBtn = document.getElementById("topbar-person-btn");
  if (topPersonBtn) topPersonBtn.addEventListener("click", (e) => {
    e.stopPropagation();
    openPersonPopover(topPersonBtn);
  });

  setupSettings();

  document.addEventListener("click", (e) => {
    if (!e.target.closest("#person-popover") && !e.target.closest("#rail-person-btn") && !e.target.closest("#topbar-person-btn")) {
      if (typeof closePersonPopover === "function") closePersonPopover();
    }
  });

  const scrim = document.getElementById("rail-scrim");
  if (scrim) scrim.addEventListener("click", () => document.body.classList.remove("rail-open"));

  document.addEventListener("keydown", e => {
    if (e.key === "Escape" && !e.defaultPrevented) {
      if (typeof closePersonPopover === "function") closePersonPopover();
      if (typeof onboarding !== "undefined" && onboarding && onboarding.mode !== "first" && !document.getElementById("onboarding").classList.contains("revealing")) {
        closeOnboarding();
      }
      document.body.classList.remove("rail-open");
    }
  });

  const topbar = document.querySelector(".topbar");
  window.addEventListener("scroll", () => {
    if (topbar) topbar.classList.toggle("scrolled", window.scrollY > 8);
  }, { passive: true });

  showView(currentViewId());
}

function updateRailNative(data) {
  const b = (data && data.birth_input) || {};
  const profile = currentProfileId ? Store.getProfile(currentProfileId) : null;
  const displayName = profile ? profile.name : (data && data.name) || "Sample chart";
  const initial = displayName.charAt(0).toUpperCase();

  const nameEl = document.getElementById("rail-name");
  const avatarEl = document.getElementById("rail-avatar");
  const metaEl = document.getElementById("rail-meta");
  const topName = document.getElementById("topbar-person-name");
  const topAvatar = document.getElementById("topbar-avatar");

  if (nameEl) nameEl.textContent = displayName;
  if (avatarEl) avatarEl.textContent = initial;
  if (topName) topName.textContent = displayName;
  if (topAvatar) topAvatar.textContent = initial;

  if (metaEl && data && data.ascendant && data.planets && data.planets.Moon) {
    metaEl.textContent = `${data.ascendant.sign} rising · ${data.planets.Moon.sign} Moon`;
  }
}
