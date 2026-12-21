"""
Astral Journey MCP server.

Gives any MCP-capable assistant (Claude, ChatGPT, Perplexity, Cursor, LM Studio…)
accurate Vedic astrology computed by the Astral Journey engine powered by Nirayana, instead of the assistant guessing planetary positions.

Run locally over stdio (default) or as a streamable HTTP server:
    astral-mcp                     # stdio, for desktop assistants
    astral-mcp --http --port 8811  # http://127.0.0.1:8811/mcp
"""

import argparse
import json
from datetime import date as date_cls, datetime, timedelta, timezone
from functools import lru_cache
from typing import Literal, Optional

from mcp.server.mcpserver import MCPServer
from mcp.server.transport_security import TransportSecuritySettings
from mcp.types import ToolAnnotations
from pydantic import Field

from backend.engine import ENGINE_VERSION, calculate_full_kundli, compute_daily, compute_sensitivity, compute_alerts, search_cities
from backend.swift import calculate
from . import subjects
from .subjects import (Subject, SubjectError, resolve_subject, build_birth, load_people,
                       save_people, find_person, data_dir)

INSTRUCTIONS = """\
Astral Journey computes Vedic (sidereal) astrology with AstralEngine powered by Nirayana: charts, divisional charts,
Vimshottari dashas, planetary strength, transits, daily timing (Tara Bala, Rahu Kaal, Hora),
compatibility and birth-time sensitivity. Always use these tools for positions and dates; never
estimate them yourself.

Subjects: pass `person` for someone saved with astral_save_person, or date + time + place.
Offer to save people so the user never repeats birth details.

When you interpret results:
- Be warm, specific and grounded in the returned data; quote the placements you rely on.
- Describe tendencies and timing, not fixed fate. Avoid fear-based language.
- Do not prescribe remedies, gemstones, rituals, donations or purchases. Instead, name the
  strongest and weakest planets and what they suggest, and offer practical reflection.
- If the birth time is approximate or unknown, say which conclusions depend on it
  (astral_get_birth_time_sensitivity shows exactly what changes).
"""

mcp = MCPServer(
    "astral_mcp",
    title="Astral Journey",
    description="Accurate Vedic astrology for assistants: charts, dashas, transits, timing and compatibility.",
    instructions=INSTRUCTIONS,
    version=f"3.0.0 (engine {ENGINE_VERSION})",
)

READ_ONLY = ToolAnnotations(read_only_hint=True, destructive_hint=False, idempotent_hint=True, open_world_hint=False)
Format = Literal["markdown", "json"]
FORMAT_FIELD = Field(default="markdown", description="'markdown' for reading, 'json' for structured data.")
WRITES = ToolAnnotations(read_only_hint=False, destructive_hint=False, idempotent_hint=True, open_world_hint=False)
DELETES = ToolAnnotations(read_only_hint=False, destructive_hint=True, idempotent_hint=True, open_world_hint=False)


def tool(name: str, title: str, annotations: ToolAnnotations = READ_ONLY):
    """Register a tool that returns one text block (markdown or a JSON string)."""
    return mcp.tool(name=name, title=title, annotations=annotations, structured_output=False)


PLANETS = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"]


# ---------------------------------------------------------------- helpers

@lru_cache(maxsize=32)
def _chart_cached(key: str) -> dict:
    return calculate_full_kundli(json.loads(key))


def _chart(subject: Subject) -> tuple:
    payload, notes, accuracy = resolve_subject(subject)
    return _chart_cached(json.dumps(payload, sort_keys=True)), payload, notes, accuracy


def _ord(n: int) -> str:
    return f"{n}{ {1: 'st', 2: 'nd', 3: 'rd'}.get(n if n < 20 else n % 10, 'th') }"


def _header(payload: dict, title: str) -> str:
    tz = payload["tz_offset"]
    return (f"## {title}: {payload['name']}\n"
            f"Born {payload['year']:04d}-{payload['month']:02d}-{payload['day']:02d} "
            f"{payload['hour']:02d}:{payload['minute']:02d} (UTC{tz:+g}), {payload['place']}\n")


def _notes(notes: list) -> str:
    return "".join(f"\n> {n}" for n in notes) + ("\n" if notes else "")


def _out(fmt: str, markdown: str, data: dict) -> str:
    return json.dumps(data, indent=2, default=str) if fmt == "json" else markdown


def _error(exc: Exception) -> str:
    if isinstance(exc, SubjectError):
        return f"Error: {exc}"
    return f"Error: the calculation failed ({type(exc).__name__}: {exc}). Check the birth details and try again."


# ---------------------------------------------------------------- people

@tool("astral_find_place", "Find a birth place")
def astral_find_place(query: str = Field(description="City, state or country text, e.g. 'Pune' or 'Canada'."),
                      limit: int = Field(default=8, ge=1, le=25, description="Maximum matches to return.")) -> str:
    """Search the built-in city list for coordinates and standard UTC offsets.

    Returns matching cities with latitude, longitude and UTC offset. Use it when a place is
    ambiguous, then pass the city name as `place` (or lat/lon/tz_offset) to other tools.
    """
    matches = search_cities(query, limit=limit)
    if not matches:
        return f"No cities match '{query}'. Pass lat, lon and tz_offset directly for places not in the list."
    rows = [f"| {c['name']} | {c['state']} | {c['country']} | {c['lat']:.4f} | {c['lon']:.4f} | {c['tz']:+g} |"
            for c in matches]
    return "| City | State | Country | Lat | Lon | UTC offset |\n|---|---|---|---|---|---|\n" + "\n".join(rows)


@tool("astral_save_person", "Save a person", WRITES)
def astral_save_person(
    name: str = Field(min_length=1, max_length=60, description="How the person should be referred to, e.g. 'Asha'."),
    date: str = Field(description="Birth date YYYY-MM-DD."),
    time: str = Field(description="Local birth time HH:MM (24-hour). Use '12:00' and time_accuracy='unknown' if unknown."),
    place: Optional[str] = Field(default=None, description="Birth city, e.g. 'Agra'."),
    lat: Optional[float] = Field(default=None, ge=-90, le=90, description="Latitude if the city isn't listed."),
    lon: Optional[float] = Field(default=None, ge=-180, le=180, description="Longitude if the city isn't listed."),
    tz_offset: Optional[float] = Field(default=None, ge=-14, le=14, description="UTC offset at birth, incl. daylight saving."),
    relation: Literal["me", "partner", "family", "friend", "other"] = Field(default="me", description="Relationship to the user."),
    time_accuracy: Literal["exact", "approx", "unknown", "rectified"] = Field(
        default="exact", description="How reliable the birth time is."),
    ayanamsa: Literal["lahiri", "krishnamurti", "raman", "tropical"] = Field(default="lahiri", description="Zodiac."),
    node_type: Literal["mean", "true"] = Field(default="mean", description="Lunar node calculation."),
) -> str:
    """Save (or update) a person's birth details on this machine so later calls can use `person`.

    Stored locally in ~/.astral/people.json (or $ASTRAL_DATA_DIR). Saving the same name again
    overwrites it.
    """
    try:
        payload, notes = build_birth(name, date, time, place, lat, lon, tz_offset, ayanamsa, node_type)
    except SubjectError as e:
        return f"Error: {e}"
    people = load_people()
    people[name.strip().lower()] = {"name": name.strip(), "relation": relation, "time_accuracy": time_accuracy,
                                    "birth": payload, "saved_at": datetime.now(timezone.utc).isoformat()}
    save_people(people)
    chart = _chart_cached(json.dumps(payload, sort_keys=True))
    return (f"Saved **{name.strip()}** ({relation}). Ascendant {chart['ascendant']['sign']}, "
            f"Moon {chart['planets']['Moon']['sign']} in {chart['planets']['Moon']['nakshatra']}, "
            f"Sun {chart['planets']['Sun']['sign']}. Use person='{name.strip()}' with any tool."
            + _notes(notes))


@tool("astral_list_people", "List saved people")
def astral_list_people() -> str:
    """List people saved on this machine, with their birth details and time accuracy."""
    people = load_people()
    if not people:
        return "Nobody is saved yet. Use astral_save_person to add someone."
    rows = []
    for p in sorted(people.values(), key=lambda x: x["name"].lower()):
        b = p["birth"]
        rows.append(f"| {p['name']} | {p['relation']} | {b['year']:04d}-{b['month']:02d}-{b['day']:02d} "
                    f"{b['hour']:02d}:{b['minute']:02d} | {b['place']} | {p.get('time_accuracy', 'exact')} |")
    return ("| Name | Relation | Born | Place | Time accuracy |\n|---|---|---|---|---|\n" + "\n".join(rows)
            + f"\n\nStored in {data_dir() / 'people.json'}.")


@tool("astral_remove_person", "Remove a saved person", DELETES)
def astral_remove_person(name: str = Field(description="Saved name to remove.")) -> str:
    """Delete a saved person from this machine."""
    people = load_people()
    if people.pop(name.strip().lower(), None) is None:
        return f"No saved person named '{name}'."
    save_people(people)
    return f"Removed {name}."


# ---------------------------------------------------------------- chart

@tool("astral_get_chart", "Birth chart")
def astral_get_chart(subject: Subject, response_format: Format = FORMAT_FIELD) -> str:
    """The birth chart: Ascendant, all planets (sign, degree, house, nakshatra, dignity, retrograde,
    combust), the period running now, strongest/weakest planet, yogas, doshas and birth panchang.

    Start here for any reading.
    """
    try:
        c, p, notes, accuracy = _chart(subject)
    except Exception as e:
        return _error(e)
    asc = c["ascendant"]
    rows = []
    for name in PLANETS:
        pl = c["planets"][name]
        flags = ", ".join(x for x in (("retrograde" if pl["is_retrograde"] and name not in ("Rahu", "Ketu") else ""),
                                       ("combust" if pl["is_combust"] else "")) if x)
        rows.append(f"| {name} | {pl['sign']} {pl['dms']} | {pl['house']} | {pl['nakshatra']} {pl['pada']} "
                    f"| {pl['dignity']} | {flags} |")
    run = c["dashas"]["current_running"]
    s = c["strength"]
    yogas = "; ".join(f"{y['name']} ({y['planet']})" for y in c["yogas"]) or "none of the major classical yogas"
    md = c["mangal_dosha"]
    pan = c["panchang"]
    md_text = ("present, cancelled" if md["is_cancelled"] else "present") if md["has_dosha"] else "none"
    text = (_header(p, "Birth chart") + _notes(notes)
            + f"\nAyanamsa {c['ayanamsa_name'].title()} {c['ayanamsa_dms']}. "
              f"**Ascendant {asc['sign']} {asc['dms']}** ({asc['nakshatra']} {asc['pada']}), lord {asc['sign_lord']}.\n\n"
            + "| Planet | Sign & degree | House | Nakshatra · pada | Dignity | Motion |\n|---|---|---|---|---|---|\n"
            + "\n".join(rows)
            + f"\n\n**Running now:** {run['mahadasha']} Mahadasha → {run['antardasha']} Antardasha → "
              f"{run['pratyantardasha']} (Mahadasha ends {run['md_end']}).\n"
            + f"**Strongest planet:** {s['strongest']['planet']} ({s['strongest']['score']:.0f}/100). "
              f"**Weakest:** {s['weakest']['planet']} ({s['weakest']['score']:.0f}/100).\n"
            + f"**Yogas:** {yogas}.\n"
            + f"**Doshas:** Mangal {md_text}; Kaal Sarp {c['kaal_sarp']['type'].lower()}; "
              f"Sade Sati {c['sade_sati']['status'].lower()} ({c['sade_sati']['phase']}).\n"
            + f"**Birth panchang:** {pan['vaar']['name']}, {pan['tithi']['full_name']}, "
              f"Moon nakshatra {c['planets']['Moon']['nakshatra']}, yoga {pan['yoga']['name']}, karana {pan['karana']['name']}.\n")
    data = {
        "subject": p, "notes": notes, "time_accuracy": accuracy,
        "ayanamsa": {"name": c["ayanamsa_name"], "value": c["ayanamsa_value"]},
        "ascendant": {k: asc[k] for k in ("sign", "dms", "longitude", "nakshatra", "pada", "sign_lord")},
        "planets": {n: {k: c["planets"][n][k] for k in ("sign", "dms", "longitude", "house", "nakshatra", "pada",
                                                        "dignity", "is_retrograde", "is_combust", "avastha")}
                    for n in PLANETS},
        "running_period": run, "strongest": s["strongest"], "weakest": s["weakest"],
        "yogas": c["yogas"], "mangal_dosha": md, "kaal_sarp": c["kaal_sarp"], "sade_sati": c["sade_sati"],
        "panchang": {k: pan[k] for k in ("tithi", "yoga", "karana", "vaar", "sunrise", "sunset")},
    }
    return _out(response_format, text, data)


@tool("astral_get_divisional_chart", "Divisional chart")
def astral_get_divisional_chart(
    subject: Subject,
    chart: Literal["D1", "D2", "D3", "D4", "D7", "D9", "D10", "D12", "D16", "D20", "D24", "D27",
                   "D30", "D40", "D45", "D60"] = Field(default="D9", description="Divisional chart, e.g. 'D9' (Navamsha, marriage and dharma) or 'D10' (career)."),
    response_format: Format = FORMAT_FIELD,
) -> str:
    """Placements in one of the 16 divisional charts (Shodashvarga), house by house."""
    try:
        c, p, notes, _ = _chart(subject)
    except Exception as e:
        return _error(e)
    v = c["vargas"][chart]
    rows = [f"| {h} | {v['houses'][str(h)]['sign'] if str(h) in v['houses'] else v['houses'][h]['sign']} | "
            f"{', '.join(v['houses'][str(h)]['planets'] if str(h) in v['houses'] else v['houses'][h]['planets']) or '—'} |"
            for h in range(1, 13)]
    title, meaning = v["title"], v["description"]
    text = (_header(p, f"{chart} {title}") + _notes(notes)
            + f"\n*{meaning}.* Ascendant: **{v['ascendant_sign']}**.\n\n| House | Sign | Planets |\n|---|---|---|\n"
            + "\n".join(rows) + "\n")
    return _out(response_format, text, {"chart": chart, "title": title, "meaning": meaning,
                                        "ascendant_sign": v["ascendant_sign"], "houses": v["houses"]})


@tool("astral_get_planet_strength", "Strongest and weakest planets")
def astral_get_planet_strength(subject: Subject, response_format: Format = FORMAT_FIELD) -> str:
    """Strongest and weakest planets: a 0-100 index for the seven classical planets with the reasons
    (dignity, house, directional strength, Ashtakavarga bindus, Navamsha, motion, age state, combustion).
    """
    try:
        c, p, notes, _ = _chart(subject)
    except Exception as e:
        return _error(e)
    s = c["strength"]
    rows = [f"| {r['rank']} | {r['planet']} | {r['score']:.0f} | {r['sign']}, house {r['house']} | "
            f"{'; '.join(r['best'])} | {'; '.join(r['worst'])} |" for r in s["ranking"]]
    text = (_header(p, "Planet strength") + _notes(notes)
            + f"\n**Strongest: {s['strongest']['planet']}** — carries {s['strongest']['themes']}.\n"
            + f"**Weakest: {s['weakest']['planet']}** — asks for care around {s['weakest']['themes']}.\n\n"
            + "| Rank | Planet | Score | Placement | Strengths | Weaknesses |\n|---|---|---|---|---|---|\n"
            + "\n".join(rows) + f"\n\n_{s['method']}_\n")
    return _out(response_format, text, s)


@tool("astral_get_dashas", "Dasha timeline")
def astral_get_dashas(
    subject: Subject,
    depth: Literal["mahadasha", "antardasha"] = Field(
        default="antardasha", description="'mahadasha' for the life chapters only, 'antardasha' to include sub-periods."),
    from_year: Optional[int] = Field(default=None, ge=1800, le=2200, description="Only periods ending after this year."),
    to_year: Optional[int] = Field(default=None, ge=1800, le=2200, description="Only periods starting before this year."),
    response_format: Format = FORMAT_FIELD,
) -> str:
    """Vimshottari dasha timeline: Mahadashas (life chapters) and optionally Antardashas, with dates.
    The period running today is marked."""
    try:
        c, p, notes, _ = _chart(subject)
    except Exception as e:
        return _error(e)
    d = c["dashas"]

    def year(s):
        return int(s.split("/")[2])

    def in_range(start, end):
        return (from_year is None or year(end) >= from_year) and (to_year is None or year(start) <= to_year)

    lines, data = [], []
    for md in d["mahadashas"]:
        if not in_range(md["start_date"], md["end_date"]):
            continue
        mark = " ← now" if md["is_active"] else ""
        lines.append(f"- **{md['lord']} Mahadasha** {md['start_date']} → {md['end_date']} ({md['duration_years']:.1f} y){mark}")
        entry = {k: md[k] for k in ("lord", "start_date", "end_date", "duration_years", "is_active")}
        if depth == "antardasha":
            ads = [ad for ad in md["antardashas"] if in_range(ad["start_date"], ad["end_date"])]
            for ad in ads:
                lines.append(f"  - {md['lord']}–{ad['lord']} {ad['start_date']} → {ad['end_date']}"
                             + (" ← now" if ad["is_active"] else ""))
            entry["antardashas"] = [{k: ad[k] for k in ("lord", "start_date", "end_date", "is_active")} for ad in ads]
        data.append(entry)
    text = (_header(p, "Vimshottari dashas") + _notes(notes)
            + f"\nBalance at birth: {d['balance_at_birth']}. Running now: {d['current_running']['summary']}.\n\n"
            + "\n".join(lines) + "\n")
    return _out(response_format, text, {"balance_at_birth": d["balance_at_birth"],
                                        "current": d["current_running"], "periods": data})


@tool("astral_get_signatures", "Chart signatures")
def astral_get_signatures(subject: Subject, response_format: Format = FORMAT_FIELD) -> str:
    """Lesser-known chart signatures: birth star (deity, symbol, real stars, name syllable), Yogi and
    Avayogi planets, Arudha and Upapada Lagna, Bhrigu Bindu, Jaimini Chara Karakas (soul and spouse
    significators), Vargottama planets, Moon phase at birth, and the tropical-vs-sidereal sign shift."""
    try:
        c, p, notes, _ = _chart(subject)
    except Exception as e:
        return _error(e)
    s = c["signatures"]
    bs, y, zs = s["birth_star"], s["yogi"], s["zodiac_shift"]["bodies"]
    kar = ", ".join(f"{k['short']} {k['planet']} ({k['domain']})" for k in s["chara_karakas"])
    text = (_header(p, "Signatures") + _notes(notes)
            + f"\n- **Birth star:** {bs['nakshatra']} pada {bs['pada']} — {bs['stars']}; deity {bs['deity']}, "
              f"symbol {bs['symbol']}, shakti: {bs['shakti']}. Name syllable **{bs['name_syllable']}**.\n"
            + f"- **Yogi (luck) planet:** {y['yogi']['planet']} (in {y['yogi']['sign']}, house {y['yogi']['house']}); "
              f"duplicate Yogi {y['duplicate_yogi']['planet']}; **Avayogi (friction):** {y['avayogi']['planet']}.\n"
            + f"- **Arudha Lagna (public image):** {s['arudha_lagna']['sign']} vs Ascendant {s['arudha_lagna']['lagna_sign']}; "
              f"**Upapada (partnership):** {s['upapada_lagna']['sign']}.\n"
            + f"- **Bhrigu Bindu (destiny point):** {s['bhrigu_bindu']['sign']} {s['bhrigu_bindu']['dms']}, "
              f"house {s['bhrigu_bindu']['house']}.\n"
            + f"- **Chara Karakas:** {kar}.\n"
            + f"- **Vargottama:** {', '.join(s['vargottama']) or 'none'}.\n"
            + f"- **Moon phase at birth:** {s['lunar_phase']['phase']} ({round(s['lunar_phase']['illumination'] * 100)}% lit) — "
              f"{s['lunar_phase']['meaning']}\n"
            + f"- **Zodiac shift:** Sun {zs['Sun']['tropical_sign']} (Western) → {zs['Sun']['sidereal_sign']} (Vedic); "
              f"Moon {zs['Moon']['tropical_sign']} → {zs['Moon']['sidereal_sign']}; "
              f"Ascendant {zs['Ascendant']['tropical_sign']} → {zs['Ascendant']['sidereal_sign']}.\n")
    return _out(response_format, text, s)


@tool("astral_get_life_milestones", "Life milestones")
def astral_get_life_milestones(subject: Subject, response_format: Format = FORMAT_FIELD) -> str:
    """Lifetime milestones from a 100-year ephemeris scan: Jupiter, Saturn and nodal returns,
    Jupiter/Saturn crossing the destiny point (Bhrigu Bindu), and every Sade Sati window."""
    try:
        c, p, notes, _ = _chart(subject)
    except Exception as e:
        return _error(e)
    le = c["life_events"]
    ev = [f"- Age {e['age']:.1f} · {e['date']} · **{e['title']}**"
          + (f" ({e['passes']} passes until {e['end_date']})" if e["passes"] > 1 else "") for e in le["events"]]
    ss = [f"- {w['title']}: {w['start']} → {w['end']} (ages {w['age_start']:.0f}–{w['age_end']:.0f}), "
          f"peak {w['peak_start']} → {w['peak_end']}" for w in le["windows"]]
    text = (_header(p, "Life milestones") + _notes(notes) + "\n### Returns and destiny-point crossings\n"
            + "\n".join(ev) + "\n\n### Sade Sati\n" + ("\n".join(ss) or "None within 100 years.") + "\n")
    return _out(response_format, text, le)


@tool("astral_get_birth_time_sensitivity", "Birth-time sensitivity")
def astral_get_birth_time_sensitivity(
    subject: Subject,
    window_minutes: int = Field(default=30, ge=5, le=180, description="How far either side of the recorded time to test."),
    response_format: Format = FORMAT_FIELD,
) -> str:
    """How much the reading depends on the exact birth time: for the Ascendant, its nakshatra, the
    Navamsha (D9), Dashamsha (D10) and D60 ascendants, the Moon's pada and today's dasha period,
    reports how many minutes each holds and exactly when it would change."""
    try:
        payload, notes, _ = resolve_subject(subject)
        r = compute_sensitivity(payload, window_minutes)
    except Exception as e:
        return _error(e)
    lines = []
    for f in r["factors"]:
        before = "beyond the window" if f.get("stable_before_minutes") is None else f"{f['stable_before_minutes']:.1f} min earlier"
        after = "beyond the window" if f.get("stable_after_minutes") is None else f"{f['stable_after_minutes']:.1f} min later"
        changes = "; ".join(f"{s['value']} {s['from_label']}–{s['to_label']}" for s in f["segments"]
                            if s["from_label"] != s["to_label"]) if f["key"] != "d60" \
            else f"{f['changes']} changes in the window"
        lines.append(f"| {f['label']} | {f['value']} | {f['band']['name']} | {before} / {after} | {changes} |")
    text = (_header(payload, "Birth-time sensitivity") + _notes(notes)
            + f"\nRecorded time {r['recorded_time']}, window ±{r['window_minutes']} min. {r['headline']} "
              f"Dasha dates shift about {r['dasha_shift_days_per_minute']} days per minute of birth time.\n\n"
            + "| Factor | At recorded time | Stability | Changes at | Values across the window |\n|---|---|---|---|---|\n"
            + "\n".join(lines) + "\n")
    return _out(response_format, text, r)


# ---------------------------------------------------------------- now and next

def _parse_day(value: Optional[str]) -> Optional[date_cls]:
    if not value:
        return None
    try:
        return date_cls.fromisoformat(value)
    except ValueError:
        raise SubjectError(f"Date '{value}' is not YYYY-MM-DD.")


@tool("astral_get_daily_guidance", "Daily guidance")
def astral_get_daily_guidance(
    subject: Subject,
    date: Optional[str] = Field(default=None, description="First day YYYY-MM-DD (default: today at the birthplace)."),
    days: int = Field(default=1, ge=1, le=62, description="Number of days to score."),
    response_format: Format = FORMAT_FIELD,
) -> str:
    """Personal day quality from Tara Bala (Moon's star counted from the birth star) and Chandra Bala
    (Moon's sign from the natal Moon), read at sunrise and scored 0 (challenging) to 3 (golden).
    A day runs from sunrise to sunrise. Also includes the live Moon and today's windows:
    sunrise, Rahu Kaal, Yamaganda, Gulika, Abhijit Muhurta and the current planetary hour (Hora).
    Timings are for the birthplace."""
    try:
        c, p, notes, _ = _chart(subject)
        start = _parse_day(date)
        b, moon = c["birth_input"], c["planets"]["Moon"]
        params = {"lat": b["lat"], "lon": b["lon"], "tz_offset": b["tz_offset"], "ayanamsa": b["ayanamsa"],
                  "moon_nakshatra_index": moon["nakshatra_index"], "moon_sign_index": moon["sign_index"], "days": days}
        if start:
            params["start"] = start.isoformat()
        r = compute_daily(params)
    except Exception as e:
        return _error(e)
    levels = ["Challenging", "Mixed", "Supportive", "Golden"]
    taras = {t["number"]: t for t in r["taras"]}
    rows = [f"| {d['date']} | {levels[d['level']]} | {taras[d['tara']]['name']} ({taras[d['tara']]['english']}) | "
            f"{'yes' if d['chandra_good'] else 'no'} ({_ord(d['chandra_house'])}) | {d['nakshatra']}, {d['moon_sign']} | {d['tithi_name']} |"
            for d in r["calendar"]]
    t = r["today"]
    now = t["now"]
    hora = next((h for h in t["horas"] if h["start"] <= now < h["end"]), t["horas"][0])
    today = (f"\n**Today ({t['weekday']}, {t['date']}):** sunrise {t['sunrise']['start_label']}, sunset {t['sunset']['start_label']}; "
             f"Rahu Kaal {t['rahu_kaal']['start_label']}–{t['rahu_kaal']['end_label']}; "
             f"Yamaganda {t['yamaganda']['start_label']}–{t['yamaganda']['end_label']}; "
             f"Gulika {t['gulika']['start_label']}–{t['gulika']['end_label']}; "
             + (f"Abhijit {t['abhijit']['start_label']}–{t['abhijit']['end_label']}; " if t["abhijit"]["observed"] else "")
             + f"current Hora {hora['ruler']} until {hora['end_label']} ({hora['quality']}). "
             f"\nDay at sunrise: {levels[t['level']]} · {t['tara']['name']} Tara — {t['tara']['meaning']} "
             f"Chandra Bala {'supports' if t['chandra_bala']['good'] else 'does not support'} the day "
             f"(Moon {_ord(t['chandra_bala']['house'])} from yours). "
             f"A day runs from sunrise to sunrise.\n"
             f"Right now the Moon is in {t['moon']['nakshatra']}, {t['moon']['sign']}.\n")
    change = t.get("nakshatra_change")
    if change:
        verb = "enters" if change["at"] > now else "entered"
        today += (f"Moon {verb} {change['nakshatra']} at {change['at_label']} · "
                  f"{change['tara']['name']} Tara.\n")
    text = (_header(p, "Daily guidance") + _notes(notes) + today
            + "\n| Date | Day | Tara Bala | Chandra Bala | Moon at sunrise | Tithi |\n|---|---|---|---|---|---|\n"
            + "\n".join(rows) + "\n")
    return _out(response_format, text, r)


@tool("astral_get_transits", "Transits")
def astral_get_transits(
    subject: Subject,
    date: Optional[str] = Field(default=None, description="Date YYYY-MM-DD for the transit snapshot (default: now)."),
    response_format: Format = FORMAT_FIELD,
) -> str:
    """Where the planets are on a date (default now) relative to the natal chart: sign, degree,
    and house counted from the natal Ascendant and Moon, with Gochar notes such as Sade Sati."""
    try:
        c, p, notes, _ = _chart(subject)
        day = _parse_day(date)
        when = (datetime(day.year, day.month, day.day, 12) - timedelta(hours=c["birth_input"]["tz_offset"])
                if day else datetime.now(timezone.utc).replace(tzinfo=None))
        r = calculate("transits", dict(c["birth_input"], as_of=when.replace(tzinfo=timezone.utc).timestamp()))
    except Exception as e:
        return _error(e)
    rows = [f"| {n} | {t['sign']} {t['dms']}{' (R)' if t['retrograde'] and n not in ('Rahu', 'Ketu') else ''} | "
            f"{_ord(t['house_from_asc'])} | {_ord(t['house_from_moon'])} |"
            for n, t in r["transits"].items()]
    insight = "\n".join(f"- {i}" for i in r["insights"]) or "- No major Gochar pressure on the natal Moon."
    text = (_header(p, f"Transits {day.isoformat() if day else 'now'}") + _notes(notes)
            + "\n| Planet | Transiting | House from Ascendant | House from Moon |\n|---|---|---|---|\n"
            + "\n".join(rows) + "\n\n" + insight + "\n")
    return _out(response_format, text, r)


@tool("astral_get_upcoming_alerts", "Upcoming sky alerts")
def astral_get_upcoming_alerts(
    subject: Subject,
    days: int = Field(default=120, ge=7, le=730, description="How far ahead to look."),
    min_intensity: int = Field(default=2, ge=1, le=3, description="1 includes gentle events; 3 only major ones."),
    response_format: Format = FORMAT_FIELD,
) -> str:
    """Upcoming events that touch this chart: slow planets crossing natal points, stations,
    eclipses, Jupiter/Saturn/Rahu sign changes, new dasha periods and Sade Sati phases, each with
    a date, an intensity (1 gentle to 3 major) and what it relates to."""
    try:
        c, p, notes, _ = _chart(subject)
        r = compute_alerts(c, days=days)
    except Exception as e:
        return _error(e)
    alerts = [a for a in r["alerts"] if a["intensity"] >= min_intensity]
    label = {1: "gentle", 2: "notable", 3: "major"}
    lines = [f"- **{a['date']}** · {a['title']} ({label[a['intensity']]}) — {a['detail']}"
             + (f" Passes: {', '.join(a['passes'])}." if a.get("passes") and len(a["passes"]) > 1 else "")
             for a in alerts]
    text = (_header(p, f"Next {days} days") + _notes(notes) + "\n"
            + ("\n".join(lines) or "Nothing at this intensity in the window.") + "\n")
    return _out(response_format, text, {"start": r["start"], "days": days, "alerts": alerts})


@tool("astral_compare_charts", "Compare two charts")
def astral_compare_charts(person_a: Subject, person_b: Subject, response_format: Format = FORMAT_FIELD) -> str:
    """Compatibility between two people: the classical 36-point Ashtakoot Guna Milan with each koot,
    plus what the score misses — both 7th houses, Venus, the Navamsha, Mangal Dosha on each side,
    Ascendant and Moon harmony, cross-links between the charts and whether current periods align."""
    try:
        ca, pa, na, _ = _chart(person_a)
        cb, pb, nb, _ = _chart(person_b)
        pair = calculate("matching", {"boy": pa, "girl": pb})
        m, ins = pair["matching"], pair["insights"]
    except Exception as e:
        return _error(e)
    koots = "\n".join(f"| {k['name']} | {k['obtained']} / {k['max_points']} | {k['desc']} |" for k in m["koots"])
    finds = "\n".join(f"- [{f['tone']}] **{f['title']}**: {f['detail']}" for f in ins["findings"])
    text = (f"## Compatibility: {pa['name']} & {pb['name']}\n" + _notes(na + nb)
            + f"\n**Guna Milan {m['total_score']} / {m['max_score']}** ({m['percentage']}%), {m['verdict']}.\n\n"
            + "| Koot | Points | Reading |\n|---|---|---|\n" + koots
            + f"\n\n### Beyond the score ({ins['counts']['supportive']} supportive, {ins['counts']['mixed']} mixed, "
              f"{ins['counts']['caution']} worth watching)\n" + finds + "\n")
    return _out(response_format, text, {"guna_milan": m, "insights": ins})


# ---------------------------------------------------------------- prompts and resources

@mcp.prompt(name="read_my_chart", title="Read a birth chart")
def read_my_chart(person: str) -> str:
    """A warm, grounded reading of a saved person's chart."""
    return (f"Give {person} a warm, specific reading of their Vedic birth chart. Use astral_get_chart, "
            f"astral_get_planet_strength, astral_get_signatures and astral_get_dashas with person='{person}'. "
            "Cover their Ascendant, Moon and Sun, the strongest and weakest planets and what they suggest, "
            "the chapter of life they are in now, and two or three standout signatures. Quote the placements "
            "you rely on, describe tendencies rather than fate, and do not suggest remedies.")


@mcp.prompt(name="compare_two_people", title="Compare two charts")
def compare_two_people(person_a: str, person_b: str) -> str:
    """A balanced compatibility reading of two saved people."""
    return (f"Compare {person_a} and {person_b} with astral_compare_charts. Explain the Guna Milan score, "
            "then what it misses using the 'beyond the score' findings. Be balanced: strengths first, then "
            "what to work on together. No fear, no remedies.")


@mcp.prompt(name="year_ahead", title="The year ahead")
def year_ahead(person: str) -> str:
    """What the next twelve months hold for a saved person."""
    return (f"Describe the year ahead for {person}. Use astral_get_upcoming_alerts (days=365, min_intensity=2) "
            f"and astral_get_dashas (from_year and to_year covering the year) with person='{person}'. Group "
            "events by season, highlight the two or three biggest, and suggest how to use supportive windows. "
            "No remedies.")


@mcp.resource("astral://methodology", name="methodology", title="How Astral Journey calculates",
              mime_type="text/markdown")
def methodology() -> str:
    """Calculation methods and conventions behind every tool."""
    return """# Astral Journey methodology
- Positions: Nirayana (JPL DE440s), sidereal zodiac, Lahiri ayanamsa by default; mean nodes by default.
- Houses: whole-sign from the Ascendant. Bhava Chalit (Sripati) is available in the app.
- Dashas: Vimshottari from the Moon's nakshatra; the first Mahadasha's sub-periods are scaled to its balance.
- Strength: a transparent 0-100 composite (dignity 30, house 15, Dig Bala 15, Ashtakavarga bindus 15,
  Navamsha 10, motion & light 10, avastha 5, combustion -10). Not full Shadbala.
- Day quality: Tara Bala and Chandra Bala at local sunrise at the birthplace. A day runs from sunrise to sunrise.
- Transits and daily timing use UTC and the chart's time zone.
- Birth-time sensitivity scans the window every 30 s and bisects each change to 1 s.
- The project includes fixture tests for the shared Swift engine.
"""


PEOPLE_TOOLS = ("astral_save_person", "astral_list_people", "astral_remove_person")
LOCAL_HOSTS = ["127.0.0.1:*", "localhost:*", "[::1]:*"]


def main() -> None:
    parser = argparse.ArgumentParser(description="Astral Journey MCP server")
    parser.add_argument("--http", action="store_true", help="Serve streamable HTTP instead of stdio.")
    parser.add_argument("--host", default="127.0.0.1", help="HTTP host (default 127.0.0.1).")
    parser.add_argument("--port", type=int, default=8811, help="HTTP port (default 8811).")
    parser.add_argument("--allowed-host", action="append", default=[], metavar="HOST",
                        help="Public hostname to accept, e.g. astral.example.com (repeatable). "
                             "Needed behind a tunnel or reverse proxy.")
    parser.add_argument("--public", action="store_true",
                        help="Shared deployment: turn off saved people so no one's birth data is stored.")
    args = parser.parse_args()
    if args.public:
        subjects.PEOPLE_ENABLED = False
        for name in PEOPLE_TOOLS:
            mcp.remove_tool(name)
    if not args.http:
        mcp.run()
        return
    security = None
    if args.allowed_host:
        security = TransportSecuritySettings(
            allowed_hosts=LOCAL_HOSTS + args.allowed_host,
            allowed_origins=[f"https://{h}" for h in args.allowed_host])
    mcp.run("streamable-http", host=args.host, port=args.port, stateless_http=True, json_response=True,
            transport_security=security)

if __name__ == "__main__":
    main()
