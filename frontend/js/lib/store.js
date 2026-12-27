/**
 * Local-only persistence: people (birth profiles), the active person,
 * computed charts and small preferences. Everything lives in this browser's
 * localStorage. The loopback server receives birth inputs for calculation. Falls back to memory when storage
 * is unavailable (private windows, blocked site data).
 */

const Store = (() => {
  const KEY = "astral.v1";
  const memory = {};
  let sessionOnly = false;

  function read() {
    if (sessionOnly) return memory.data || {};
    try {
      const raw = localStorage.getItem(KEY);
      return raw ? JSON.parse(raw) : {};
    } catch (e) {
      return memory.data || {};
    }
  }

  function write(data) {
    memory.data = data;
    const raw = JSON.stringify(data);
    try { localStorage.setItem(KEY, raw); } catch {
      // Saved results can be rebuilt; people cannot. Make room before giving up.
      clearResults();
      try { localStorage.setItem(KEY, raw); } catch { sessionOnly = true; }
    }
  }

  function state() {
    const s = read();
    s.profiles = s.profiles || [];
    s.prefs = s.prefs || {};
    return s;
  }

  // Keep computed results separate from the small profile and preference record.
  const chartKey = id => "astral.chart." + id;
  const RESULTS = "astral.result.";
  function clearResults(prefix = RESULTS) {
    try {
      Object.keys(localStorage).filter(k => k.startsWith(prefix)).forEach(k => localStorage.removeItem(k));
    } catch { /* Session only. */ }
  }
  function clearChart(id) {
    try { localStorage.removeItem(chartKey(id)); } catch { /* Session only. */ }
    clearResults(RESULTS + id + ".");
  }

  /**
   * POST for a saved person's chart, answered from this browser when the same
   * question was already asked today. One result is kept per person and path;
   * editing or deleting the person removes them. `current` can reject a result
   * that ran out before the day did. A cache-only miss returns null.
   */
  async function post(path, payload, id, place, current = () => true, { cacheOnly = false, canSave = () => true } = {}) {
    const body = JSON.stringify(payload);
    const key = RESULTS + id + "." + path, asked = civilDateAt(place) + body;
    if (id) {
      try {
        const entry = JSON.parse(localStorage.getItem(key));
        if (entry?.schema === 1 && entry.asked === asked && entry.data && current(entry.data)) return { ok: true, status: 200, json: async () => entry.data };
      } catch { /* An unreadable result can be rebuilt. */ }
    }
    if (cacheOnly) return null;
    const profile = id && JSON.stringify(profileToPayload(state().profiles.find(p => p.id === id) || {}));
    const res = await fetch(path, { method: "POST", headers: { "Content-Type": "application/json" }, body });
    if (!res.ok || !id) return res;
    const data = await res.json();
    const now = state().profiles.find(p => p.id === id);
    if (now && JSON.stringify(profileToPayload(now)) === profile && canSave(data)) {
      try { localStorage.setItem(key, JSON.stringify({ schema: 1, asked, data })); } catch { /* It will be calculated again. */ }
    }
    return { ok: true, status: res.status, json: async () => data };
  }

  function readChart(id, payload, engine) {
    if (!id) return null;
    try {
      const entry = JSON.parse(localStorage.getItem(chartKey(id)));
      if (entry?.schema === 1 && entry.birth === JSON.stringify(payload) &&
          entry.data?.engine_version === engine && entry.data.vargas?.D1 &&
          Number.isFinite(entry.savedAt) && entry.savedAt <= Date.now()) return entry;
    } catch { /* An unreadable cache can be rebuilt. */ }
    return null;
  }

  function writeChart(id, payload, data) {
    const profile = state().profiles.find(p => p.id === id);
    const birth = JSON.stringify(payload);
    if (!profile || JSON.stringify(profileToPayload(profile)) !== birth) return false;
    try {
      localStorage.setItem(chartKey(id), JSON.stringify({schema:1, birth, savedAt:Date.now(), data}));
      return true;
    } catch { return false; }
  }

  function uid() {
    return "p_" + Math.random().toString(36).slice(2, 9) + Date.now().toString(36).slice(-4);
  }

  return {
    profiles() { return state().profiles; },

    activeProfile() {
      const s = state();
      return s.profiles.find(p => p.id === s.activeId) || null;
    },

    getProfile(id) { return state().profiles.find(p => p.id === id) || null; },

    saveProfile(profile) {
      const s = state();
      const now = new Date().toISOString();
      const existing = profile.id && s.profiles.findIndex(p => p.id === profile.id);
      if (profile.id && existing >= 0) {
        const before = s.profiles[existing];
        const after = Object.assign({}, before, profile, { updatedAt: now });
        if (JSON.stringify(profileToPayload(before)) !== JSON.stringify(profileToPayload(after))) clearChart(profile.id);
        s.profiles[existing] = after;
      } else {
        profile = Object.assign({}, profile, { id: uid(), createdAt: now, updatedAt: now });
        s.profiles.push(profile);
      }
      write(s);
      return profile.id ? s.profiles.find(p => p.id === profile.id) : profile;
    },

    deleteProfile(id) {
      const s = state();
      s.profiles = s.profiles.filter(p => p.id !== id);
      if (s.journal) delete s.journal[id]; // Legacy data follows its profile.
      clearChart(id);
      if (s.activeId === id) s.activeId = s.profiles.length ? s.profiles[0].id : null;
      write(s);
    },

    setActive(id) {
      const s = state();
      s.activeId = id;
      write(s);
    },

    readChart, writeChart, post,

    pref(key, fallback) {
      const v = state().prefs[key];
      return v === undefined ? fallback : v;
    },

    setPref(key, value) {
      const s = state();
      s.prefs[key] = value;
      write(s);
    },

    exportAll() { return JSON.stringify(state(), null, 2); }
  };
})();

// Resolve the saved appearance before the first paint.
const savedAppearance = Store.pref("theme", "auto");
if (["dark", "light"].includes(savedAppearance)) document.documentElement.dataset.theme = savedAppearance;

/** Birth payload for the API from a stored profile. */
function profileToPayload(profile) {
  const b = profile.birth || {};
  return {
    name: profile.name,
    gender: b.gender || "Other",
    year: b.year, month: b.month, day: b.day,
    hour: b.hour, minute: b.minute, second: b.second || 0,
    place: b.place, lat: b.lat, lon: b.lon, tz_offset: b.tz_offset, time_zone: b.time_zone,
    ayanamsa: b.ayanamsa || "lahiri", node_type: b.node_type || "mean"
  };
}

/** The calendar date at a place, as YYYY-MM-DD. */
function civilDateAt(place, at = Date.now()) {
  if (!place.time_zone) return new Date(at + place.tz_offset * 3600000).toISOString().slice(0, 10);
  return new Intl.DateTimeFormat("sv-SE", {timeZone:place.time_zone}).format(at);
}
