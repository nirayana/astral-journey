"""
Lifetime transit scanner.
Walks the ephemeris forward from birth to find the slow-planet milestones
that structure a life:
- Jupiter, Saturn and Nodal (Rahu) returns to their natal degree
- Sade Sati windows (Saturn in the 12th, 1st and 2nd from the natal Moon)
- Jupiter and Saturn crossing the Bhrigu Bindu (destiny point)
Also provides heliocentric longitudes at birth to seed orbital visualisations.
"""

from tools.nirayana_vectors import reference_sky as sky

from .ephemeris import AYANAMSA_MAP, ZODIAC_SIGNS

STEP_DAYS = 3.0
DAYS_PER_YEAR = 365.2425
RETURN_CLUSTER_DAYS = 500.0   # retrograde triple-passes stay within this span
SADE_SATI_MERGE_DAYS = 400.0  # brief retrograde exits don't end a Sade Sati

SLOW_BODIES = {
    "Jupiter": sky.JUPITER,
    "Saturn": sky.SATURN,
}

HELIO_BODIES = {
    "Mercury": sky.MERCURY,
    "Venus": sky.VENUS,
    "Mars": sky.MARS,
    "Jupiter": sky.JUPITER,
    "Saturn": sky.SATURN,
}

# A return needs at least half an orbit first; this ignores retrograde loops around birth.
ORBIT_YEARS = {"Jupiter": 11.86, "Saturn": 29.46, "Rahu": 18.6}

RETURN_NOTES = {
    "Jupiter": "Jupiter returns to its natal place. This roughly 12-year rhythm may invite a wider perspective.",
    "Saturn": "Saturn returns to its natal place. This roughly 29-year rhythm may invite reflection on responsibility.",
    "Rahu": "The nodes return to their birth alignment. This 18.6-year rhythm may invite reflection on changing interests.",
}

BHRIGU_NOTES = {
    "Jupiter": "Jupiter crosses Bhrigu Bindu, the Rahu–Moon midpoint. This reading may open a window onto broader possibilities.",
    "Saturn": "Saturn crosses Bhrigu Bindu, the Rahu–Moon midpoint. This reading may favour a measured pace around commitments.",
}


def _ordinal(n: int) -> str:
    return f"{n}{'th' if 11 <= n % 100 <= 13 else {1: 'st', 2: 'nd', 3: 'rd'}.get(n % 10, 'th')}"


def _wrap(deg: float) -> float:
    """Wrap an angle to [-180, 180)."""
    return (deg + 180.0) % 360.0 - 180.0


def _jd_to_iso(jd: float, tz_offset: float) -> str:
    y, m, d, _ = sky.revjul(jd + tz_offset / 24.0)
    return f"{y:04d}-{m:02d}-{d:02d}"


def _flags(ayanamsa_name: str) -> int:
    code = AYANAMSA_MAP.get(ayanamsa_name.lower(), sky.SIDM_LAHIRI)
    if code == -1:
        return 0
    sky.set_sid_mode(code)
    return sky.FLG_SIDEREAL


def _sample(birth_jd: float, years: float, flags: int, node_type: str) -> tuple:
    count = int(years * DAYS_PER_YEAR / STEP_DAYS) + 1
    jds = [birth_jd + i * STEP_DAYS for i in range(count)]
    bodies = dict(SLOW_BODIES, Rahu=sky.TRUE_NODE if node_type == "true" else sky.MEAN_NODE)
    series = {}
    for name, body in bodies.items():
        series[name] = [sky.calc_ut(jd, body, flags)[0][0] % 360.0 for jd in jds]
    return jds, series


def _crossings(jds: list, lons: list, target: float, skip_until: float) -> list:
    """Exact moments a longitude series crosses a target degree (linear refinement)."""
    hits = []
    prev = _wrap(lons[0] - target)
    for i in range(1, len(jds)):
        cur = _wrap(lons[i] - target)
        if jds[i] > skip_until and prev * cur <= 0 and prev != cur and abs(prev - cur) < 90.0:
            frac = prev / (prev - cur)
            hits.append(jds[i - 1] + frac * (jds[i] - jds[i - 1]))
        prev = cur
    return hits


def _cluster(hits: list) -> list:
    groups = []
    for jd in hits:
        if groups and jd - groups[-1][-1] < RETURN_CLUSTER_DAYS:
            groups[-1].append(jd)
        else:
            groups.append([jd])
    return groups


def _age(jd: float, birth_jd: float) -> float:
    return round((jd - birth_jd) / DAYS_PER_YEAR, 2)


def compute_life_events(birth_jd: float, planets: dict, moon_sign_idx: int,
                        bhrigu_bindu_lon: float, tz_offset: float,
                        ayanamsa_name: str = "lahiri", node_type: str = "mean",
                        years: float = 100.0) -> dict:
    flags = _flags(ayanamsa_name)
    jds, series = _sample(birth_jd, years, flags, node_type.lower())
    events = []

    def add_passes(kind, planet, target, title_fn, note, skip_days):
        hits = _crossings(jds, series[planet], target, birth_jd + skip_days)
        for n, group in enumerate(_cluster(hits), start=1):
            events.append({
                "kind": kind,
                "planet": planet,
                "title": title_fn(n),
                "date": _jd_to_iso(group[0], tz_offset),
                "end_date": _jd_to_iso(group[-1], tz_offset),
                "age": _age(group[0], birth_jd),
                "passes": len(group),
                "note": note,
            })

    for planet, label in (("Jupiter", "Jupiter Return"), ("Saturn", "Saturn Return"), ("Rahu", "Nodal Return")):
        add_passes("return", planet, planets[planet]["longitude"],
                   lambda n, label=label: f"{_ordinal(n)} {label}", RETURN_NOTES[planet],
                   ORBIT_YEARS[planet] * DAYS_PER_YEAR / 2.0)

    for planet in ("Jupiter", "Saturn"):
        add_passes("destiny", planet, bhrigu_bindu_lon,
                   lambda n, planet=planet: f"{planet} at Bhrigu Bindu", BHRIGU_NOTES[planet], 60.0)

    events.sort(key=lambda e: e["age"])

    return {
        "events": events,
        "windows": _sade_sati_windows(jds, series["Saturn"], moon_sign_idx, birth_jd, tz_offset),
        "span_years": years,
    }


def _sade_sati_windows(jds: list, saturn: list, moon_sign_idx: int,
                       birth_jd: float, tz_offset: float) -> list:
    raw = []
    peak = []
    for jd, lon in zip(jds, saturn):
        rel = (int(lon / 30.0) - moon_sign_idx) % 12
        if rel in (11, 0, 1):
            if raw and jd - raw[-1][1] <= SADE_SATI_MERGE_DAYS:
                raw[-1][1] = jd
            else:
                raw.append([jd, jd])
        if rel == 0:
            if peak and jd - peak[-1][1] <= SADE_SATI_MERGE_DAYS:
                peak[-1][1] = jd
            else:
                peak.append([jd, jd])

    windows = []
    for n, (start, end) in enumerate(raw, start=1):
        pk = next((p for p in peak if start <= p[0] <= end), None)
        windows.append({
            "kind": "sade_sati",
            "title": f"{_ordinal(n)} Sade Sati",
            "start": _jd_to_iso(start, tz_offset),
            "end": _jd_to_iso(end, tz_offset),
            "age_start": _age(start, birth_jd),
            "age_end": _age(end, birth_jd),
            "peak_start": _jd_to_iso(pk[0], tz_offset) if pk else None,
            "peak_end": _jd_to_iso(pk[1], tz_offset) if pk else None,
            "moon_sign": ZODIAC_SIGNS[moon_sign_idx],
        })
    return windows


def compute_heliocentric(jd_ut: float) -> dict:
    """Tropical heliocentric longitudes at a moment (Earth derived from the Sun)."""
    result = {name: round(sky.calc_ut(jd_ut, body, sky.FLG_HELCTR)[0][0] % 360.0, 4)
              for name, body in HELIO_BODIES.items()}
    result["Earth"] = round((sky.calc_ut(jd_ut, sky.SUN, 0)[0][0] + 180.0) % 360.0, 4)
    return result
