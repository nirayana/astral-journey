"""
Personal transit alerts for the days ahead.
Scans the ephemeris from a start date and returns only events that touch this
chart, each with a plain-language line and an intensity (1 gentle .. 3 major):
- Jupiter, Saturn, Rahu and Ketu crossing natal points (Mars for the big three)
- Jupiter, Saturn and Rahu changing sign, counted from the Moon and Ascendant
- Planets stationing retrograde or direct, flagged when on a natal point
- Solar and lunar eclipses, flagged when they fall on a natal point
- Mahadasha / Antardasha changes and Sade Sati phases
"""

from datetime import datetime, timedelta, timezone

from tools.nirayana_vectors import reference_sky as sky

from .ephemeris import AYANAMSA_MAP, ZODIAC_SIGNS

UNIX_EPOCH_JD = 2440587.5
CLUSTER_DAYS = 400.0
STATION_ORB = 2.0
ECLIPSE_ORB = 5.0

BODIES = {
    "Mercury": sky.MERCURY, "Venus": sky.VENUS, "Mars": sky.MARS,
    "Jupiter": sky.JUPITER, "Saturn": sky.SATURN,
}

NATAL_THEMES = {
    "Ascendant": "your body, self and direction",
    "Sun": "confidence, purpose and authority",
    "Moon": "your mind, moods and home",
    "Mars": "your drive and courage",
    "Mercury": "your thinking, speech and work",
    "Jupiter": "your faith, teachers and growth",
    "Venus": "love, pleasure and comfort",
    "Saturn": "your duties and long projects",
    "Bhrigu Bindu": "the Rahu–Moon midpoint",
}

TRANSIT_VOICE = {
    "Jupiter": ("supportive", "This may open room for growth and exploration around"),
    "Saturn": ("demanding", "This may favour a slower, steadier rhythm around"),
    "Rahu": ("intense", "This may stir an appetite for unfamiliar possibilities around"),
    "Ketu": ("intense", "This may suggest a looser grip and inward attention around"),
    "Mars": ("energising", "This may suggest a brief spark of initiative around"),
}

SIGN_STAY = {"Jupiter": "about a year", "Saturn": "about two and a half years", "Rahu": "about eighteen months"}

MAJOR_POINTS = ("Moon", "Ascendant", "Sun")


def _ord(n: int) -> str:
    return f"{n}{ {1: 'st', 2: 'nd', 3: 'rd'}.get(n if n < 20 else n % 10, 'th') }"


def _wrap(deg: float) -> float:
    return (deg + 180.0) % 360.0 - 180.0


def _flags(ayanamsa_name: str) -> int:
    code = AYANAMSA_MAP.get((ayanamsa_name or "lahiri").lower(), sky.SIDM_LAHIRI)
    if code == -1:
        return sky.FLG_SPEED
    sky.set_sid_mode(code)
    return sky.FLG_SIDEREAL | sky.FLG_SPEED


def _iso(jd: float, tz_offset: float) -> str:
    y, m, d, _ = sky.revjul(jd + tz_offset / 24.0)
    return f"{y:04d}-{m:02d}-{d:02d}"


def _ms(jd: float) -> int:
    return int(round((jd - UNIX_EPOCH_JD) * 86400000.0))


def compute_alerts(chart: dict, start_utc: datetime = None, days: int = 365) -> dict:
    birth = chart.get("birth_input", {})
    tz = float(birth.get("tz_offset", 0.0))
    flags = _flags(birth.get("ayanamsa", "lahiri"))
    node = sky.TRUE_NODE if birth.get("node_type") == "true" else sky.MEAN_NODE
    days = max(7, min(int(days), 730))
    start_utc = start_utc or datetime.now(timezone.utc).replace(tzinfo=None)
    jd0 = sky.julday(start_utc.year, start_utc.month, start_utc.day, 0.0)
    jd_end = jd0 + days
    asc_sign = chart["ascendant"]["sign_index"]
    moon_sign = chart["planets"]["Moon"]["sign_index"]

    natal = {name: chart["planets"][name]["longitude"] for name in
             ("Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn")}
    natal["Ascendant"] = chart["ascendant"]["longitude"]
    bb = (chart.get("signatures") or {}).get("bhrigu_bindu")
    if bb:
        natal["Bhrigu Bindu"] = bb["longitude"]

    jds = [jd0 + i for i in range(days + 1)]
    series = {}
    for name, body in list(BODIES.items()) + [("Rahu", node)]:
        rows = [sky.calc_ut(jd, body, flags)[0] for jd in jds]
        series[name] = ([r[0] % 360.0 for r in rows], [r[3] for r in rows])
    series["Ketu"] = ([(l + 180.0) % 360.0 for l in series["Rahu"][0]], series["Rahu"][1])

    alerts = []

    def add(jd, kind, planet, title, detail, tone, intensity, **extra):
        alerts.append(dict({"date": _iso(jd, tz), "at": _ms(jd), "kind": kind, "planet": planet,
                            "title": title, "detail": detail, "tone": tone, "intensity": intensity}, **extra))

    # 1. Transits over natal points
    pairs = [(t, p) for t in ("Jupiter", "Saturn", "Rahu", "Ketu") for p in natal] + \
            [("Mars", p) for p in MAJOR_POINTS]
    for transit, point in pairs:
        lons = series[transit][0]
        target = natal[point]
        hits = []
        prev = _wrap(lons[0] - target)
        for i in range(1, len(jds)):
            cur = _wrap(lons[i] - target)
            if prev * cur <= 0 and prev != cur and abs(prev - cur) < 90.0:
                hits.append(jds[i - 1] + prev / (prev - cur))
            prev = cur
        groups = []
        for h in hits:
            if groups and h - groups[-1][-1] < CLUSTER_DAYS:
                groups[-1].append(h)
            else:
                groups.append([h])
        for g in groups:
            tone, what = TRANSIT_VOICE[transit]
            intensity = 3 if transit != "Mars" and point in MAJOR_POINTS else (1 if transit == "Mars" else 2)
            passes = f" It crosses {len(g)} times as it loops retrograde." if len(g) > 1 else ""
            add(g[0], "transit", transit, f"{transit} crosses your natal {point}",
                f"{what} {NATAL_THEMES[point]}.{passes}",
                tone, intensity, natal_point=point,
                passes=[_iso(x, tz) for x in g], end_date=_iso(g[-1], tz))

    # 2. Sign ingresses of the slow movers
    for planet in ("Jupiter", "Saturn", "Rahu"):
        lons, speeds = series[planet]
        for i in range(1, len(jds)):
            s0, s1 = int(lons[i - 1] / 30.0), int(lons[i] / 30.0)
            if s0 != s1:
                h_moon = (s1 - moon_sign) % 12 + 1
                h_asc = (s1 - asc_sign) % 12 + 1
                back = " (moving back, retrograde)" if speeds[i] < 0 and planet != "Rahu" else ""
                add(jds[i], "ingress", planet, f"{planet} enters {ZODIAC_SIGNS[s1]}{back}",
                    f"For {SIGN_STAY[planet]}, {planet} works through your {_ord(h_asc)} house from the Ascendant "
                    f"and {_ord(h_moon)} from the Moon.",
                    TRANSIT_VOICE[planet][0], 2, sign=ZODIAC_SIGNS[s1], house_from_asc=h_asc, house_from_moon=h_moon)

    # 3. Stations
    for planet, body in BODIES.items():
        lons, speeds = series[planet]
        for i in range(1, len(jds)):
            if (speeds[i - 1] < 0) != (speeds[i] < 0):
                lo, hi = jds[i - 1], jds[i]
                sign_lo = speeds[i - 1] < 0
                for _ in range(20):
                    mid = (lo + hi) / 2.0
                    if (sky.calc_ut(mid, body, flags)[0][3] < 0) == sign_lo:
                        lo = mid
                    else:
                        hi = mid
                lon = sky.calc_ut(hi, body, flags)[0][0] % 360.0
                direction = "retrograde" if speeds[i] < 0 else "direct"
                near = min(natal, key=lambda p: abs(_wrap(lon - natal[p])))
                on_point = abs(_wrap(lon - natal[near])) <= STATION_ORB
                sign = ZODIAC_SIGNS[int(lon / 30.0)]
                base = 1 if planet in ("Mercury", "Venus") else 2
                detail = (f"{planet} pauses in {sign} and turns {direction}. "
                          + (f"It stations near your natal {near}, a pause for considering {NATAL_THEMES[near]}."
                             if on_point else
                             ("Old threads may invite another look." if direction == "retrograde"
                              else "A forward rhythm is the theme of this reading.")))
                add(hi, "station", planet, f"{planet} stations {direction}" + (f" on your {near}" if on_point else ""),
                    detail, "reflective" if direction == "retrograde" else "forward",
                    min(3, base + (1 if on_point else 0)), sign=sign,
                    natal_point=near if on_point else None)

    # 4. Eclipses
    for kind, finder, luminary in (("solar", sky.sol_eclipse_when_glob, sky.SUN),
                                   ("lunar", sky.lun_eclipse_when, sky.MOON)):
        t = jd0
        while True:
            res = finder(t, 0, 0, False)
            tmax = res[1][0]
            if tmax > jd_end or tmax <= t:
                break
            lon = sky.calc_ut(tmax, luminary, flags)[0][0] % 360.0
            s = int(lon / 30.0)
            near = min(natal, key=lambda p: abs(_wrap(lon - natal[p])))
            on_point = abs(_wrap(lon - natal[near])) <= ECLIPSE_ORB
            eclipse_type = ("hybrid" if res[0] & sky.ECL_ANNULAR_TOTAL else "total" if res[0] & sky.ECL_TOTAL
                            else "annular" if res[0] & sky.ECL_ANNULAR
                            else "penumbral" if res[0] & sky.ECL_PENUMBRAL else "partial")
            h_asc = (s - asc_sign) % 12 + 1
            add(tmax, "eclipse", "Sun" if kind == "solar" else "Moon",
                f"{eclipse_type.capitalize()} {kind} eclipse in {ZODIAC_SIGNS[s]}" + (f" on your {near}" if on_point else ""),
                f"It falls in your {_ord(h_asc)} house"
                + (f", within {ECLIPSE_ORB:.0f}° of your natal {near}: this reading may turn a fresh page around {NATAL_THEMES[near]}." if on_point
                   else ". Eclipses suggest a change of perspective, with room for plans to breathe."),
                "intense", 3 if on_point else 2, sign=ZODIAC_SIGNS[s], house_from_asc=h_asc,
                natal_point=near if on_point else None)
            t = tmax + 10

    # 5. Dasha changes
    start_date = (datetime(start_utc.year, start_utc.month, start_utc.day))
    end_date = start_date + timedelta(days=days)

    def parse(d):
        dd, mm, yy = d.split("/")
        return datetime(int(yy), int(mm), int(dd))

    for md in chart.get("dashas", {}).get("mahadashas", []):
        md_start = parse(md["start_date"])
        if start_date < md_start <= end_date:
            add(sky.julday(md_start.year, md_start.month, md_start.day, 12.0) - tz / 24.0, "dasha", md["lord"],
                f"{md['lord']} Mahadasha begins",
                f"A new chapter of your life, ruled by {md['lord']}, runs until {md['end_date']}.",
                "milestone", 3, end_date=md["end_date"])
        for ad in md.get("antardashas", []):
            ad_start = parse(ad["start_date"])
            if ad_start == md_start:
                continue  # the first sub-period opens with the Mahadasha itself
            if start_date < ad_start <= end_date:
                add(sky.julday(ad_start.year, ad_start.month, ad_start.day, 12.0) - tz / 24.0, "dasha", ad["lord"],
                    f"{md['lord']}–{ad['lord']} period begins",
                    f"Within your {md['lord']} chapter, {ad['lord']} takes the lead until {ad['end_date']}.",
                    "milestone", 2, end_date=ad["end_date"])

    # 6. Sade Sati phases
    for w in (chart.get("life_events") or {}).get("windows", []):
        for key, label in (("start", "begins"), ("peak_start", "reaches its peak"), ("end", "ends")):
            iso = w.get(key)
            if not iso:
                continue
            y, m, d = map(int, iso.split("-"))
            when = datetime(y, m, d)
            if start_date <= when <= end_date:
                add(sky.julday(y, m, d, 12.0) - tz / 24.0, "sade_sati", "Saturn",
                    f"Sade Sati {label}",
                    "Saturn's seven-and-a-half-year passage around your Moon "
                    + {"begins": "begins: this reading favours a quieter pace.",
                       "reaches its peak": "reaches its middle phase: patience may set the rhythm.",
                       "ends": "ends: this reading turns towards what may be carried forward."}[label],
                    "demanding", 3)

    alerts.sort(key=lambda a: a["at"])
    for n, a in enumerate(alerts):
        a["id"] = f"{a['kind']}-{a['planet']}-{a['date']}-{n}"
    return {"start": _iso(jd0, 0.0), "days": days, "alerts": alerts}
