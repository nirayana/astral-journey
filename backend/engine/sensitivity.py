"""
Birth-time sensitivity.
Recorded birth times are often rounded. This module re-evaluates every
time-sensitive factor across a window around the recorded time and finds,
to the second, where each one changes:
- Ascendant sign and nakshatra (D1)
- Navamsha (D9), Dashamsha (D10) and Shashtiamsha (D60) ascendants
- Moon nakshatra pada (birth star, name syllable, Tara Bala)
- The Vimshottari period running today (dates shift with the Moon's longitude)
"""

from datetime import datetime, timedelta

from tools.nirayana_vectors import reference_sky as sky

from .ephemeris import AYANAMSA_MAP, ZODIAC_SIGNS, NAKSHATRAS
from .vargas import calc_varga_sign
from .dashas import DASHA_ORDER, DASHA_YEARS, DAYS_PER_YEAR

NAK_SPAN = 360.0 / 27.0
SCAN_STEP_SECONDS = 30

FACTORS = [
    ("lagna", "Ascendant", "the rising sign that frames every house and lordship"),
    ("lagna_nakshatra", "Ascendant nakshatra", "the star of your rising degree"),
    ("d9", "Navamsha ascendant (D9)", "marriage, dharma and the chart's inner strength"),
    ("d10", "Dashamsha ascendant (D10)", "career and public life"),
    ("moon_pada", "Moon nakshatra · pada", "birth star, name syllable and Tara Bala"),
    ("dasha", "Period running today", "the Mahadasha and Antardasha running today"),
    ("d60", "Shashtiamsha ascendant (D60)", "the finest chart, used to rectify birth times"),
]

STABILITY_BANDS = [
    (30.0, "solid", "holds for half an hour or more either way"),
    (10.0, "steady", "safe unless your time is off by more than ten minutes"),
    (3.0, "sensitive", "a rounded birth time could change it"),
    (0.0, "knife-edge", "changes within a few minutes of your recorded time"),
]


def _flags(ayanamsa_name: str) -> int:
    code = AYANAMSA_MAP.get(ayanamsa_name.lower(), sky.SIDM_LAHIRI)
    if code == -1:
        return 0
    sky.set_sid_mode(code)
    return sky.FLG_SIDEREAL


def running_period(birth_dt: datetime, moon_lon: float, when: datetime) -> str:
    """Mahadasha–Antardasha at `when`, matching the engine's dasha tree construction."""
    moon_lon %= 360.0
    nak = int(moon_lon / NAK_SPAN)
    fraction_left = (NAK_SPAN - moon_lon % NAK_SPAN) / NAK_SPAN
    start = nak % 9
    md_start = birth_dt
    for i in range(18):
        md_lord = DASHA_ORDER[(start + i) % 9]
        scale = fraction_left if i == 0 else 1.0
        md_end = md_start + timedelta(days=DASHA_YEARS[md_lord] * scale * DAYS_PER_YEAR)
        if when < md_end:
            ad_start = md_start
            lord_idx = DASHA_ORDER.index(md_lord)
            for j in range(9):
                ad_lord = DASHA_ORDER[(lord_idx + j) % 9]
                ad_years = DASHA_YEARS[md_lord] * DASHA_YEARS[ad_lord] / 120.0 * scale
                ad_end = ad_start + timedelta(days=ad_years * DAYS_PER_YEAR)
                if when < ad_end or j == 8:
                    return f"{md_lord}–{ad_lord}"
                ad_start = ad_end
        md_start = md_end
    return "—"


def _birth_balance_days(moon_lon: float) -> float:
    moon_lon %= 360.0
    nak = int(moon_lon / NAK_SPAN)
    lord = DASHA_ORDER[nak % 9]
    return (NAK_SPAN - moon_lon % NAK_SPAN) / NAK_SPAN * DASHA_YEARS[lord] * DAYS_PER_YEAR


class _Sampler:
    def __init__(self, params: dict, now: datetime):
        self.lat = float(params.get("lat", 28.6139))
        self.lon = float(params.get("lon", 77.2090))
        tz = float(params.get("tz_offset", 5.5))
        self.birth_local = datetime(int(params.get("year", 1990)), int(params.get("month", 1)),
                                    int(params.get("day", 1)), int(params.get("hour", 12)),
                                    int(params.get("minute", 0)), int(params.get("second", 0)))
        hours = self.birth_local.hour + self.birth_local.minute / 60.0 + self.birth_local.second / 3600.0
        self.jd0 = sky.julday(self.birth_local.year, self.birth_local.month, self.birth_local.day, hours) - tz / 24.0
        self.flags = _flags(params.get("ayanamsa", "lahiri"))
        self.now = now

    def positions(self, offset_s: float):
        jd = self.jd0 + offset_s / 86400.0
        asc = sky.houses_ex(jd, self.lat, self.lon, b"W", self.flags)[1][0] % 360.0
        moon = sky.calc_ut(jd, sky.MOON, self.flags)[0][0] % 360.0
        return asc, moon

    def values(self, offset_s: float) -> dict:
        asc, moon = self.positions(offset_s)
        nak = int(moon / NAK_SPAN)
        pada = int((moon % NAK_SPAN) / (NAK_SPAN / 4.0)) + 1
        birth = self.birth_local + timedelta(seconds=offset_s)
        return {
            "lagna": ZODIAC_SIGNS[int(asc / 30.0)],
            "lagna_nakshatra": NAKSHATRAS[int(asc / NAK_SPAN)],
            "d9": ZODIAC_SIGNS[calc_varga_sign(asc, "D9")],
            "d10": ZODIAC_SIGNS[calc_varga_sign(asc, "D10")],
            "moon_pada": f"{NAKSHATRAS[nak]} {pada}",
            "dasha": running_period(birth, moon, self.now),
            "d60": ZODIAC_SIGNS[calc_varga_sign(asc, "D60")],
        }

    def label(self, offset_s: float) -> str:
        t = self.birth_local + timedelta(seconds=offset_s)
        return t.strftime("%H:%M")


def _refine(sampler: _Sampler, key: str, lo: float, hi: float, lo_value: str) -> float:
    """Bisect the moment a factor stops equalling lo_value, to one second."""
    while hi - lo > 1.0:
        mid = (lo + hi) / 2.0
        if sampler.values(mid)[key] == lo_value:
            lo = mid
        else:
            hi = mid
    return hi


def _band(minutes: float) -> dict:
    for threshold, name, note in STABILITY_BANDS:
        if minutes >= threshold:
            return {"name": name, "note": note}
    return {"name": "knife-edge", "note": STABILITY_BANDS[-1][2]}


def compute_sensitivity(params: dict, window_minutes: int = 60, now: datetime = None) -> dict:
    window_minutes = max(5, min(int(window_minutes), 180))
    sampler = _Sampler(params, now or datetime.now())
    span = window_minutes * 60
    offsets = list(range(-span, span + 1, SCAN_STEP_SECONDS))
    samples = [sampler.values(o) for o in offsets]

    factors = []
    for key, label, meaning in FACTORS:
        segments = []
        seg_start = -span
        current = samples[0][key]
        for i in range(1, len(offsets)):
            if samples[i][key] != current:
                boundary = _refine(sampler, key, offsets[i - 1], offsets[i], current)
                segments.append({"from": seg_start / 60.0, "to": boundary / 60.0, "value": current})
                seg_start = boundary
                current = samples[i][key]
        segments.append({"from": seg_start / 60.0, "to": span / 60.0, "value": current})

        birth_value = sampler.values(0)[key]
        seg = next(s for s in segments if s["from"] <= 0.0 <= s["to"])
        before = 0.0 - seg["from"]
        after = seg["to"] - 0.0
        bounded_before = seg["from"] > -window_minutes
        bounded_after = seg["to"] < window_minutes
        stable = min(before if bounded_before else float(window_minutes),
                     after if bounded_after else float(window_minutes))
        factors.append({
            "key": key,
            "label": label,
            "meaning": meaning,
            "value": birth_value,
            "stable_before_minutes": round(before, 2) if bounded_before else None,
            "stable_after_minutes": round(after, 2) if bounded_after else None,
            "stable_minutes": round(stable, 2),
            "band": _band(stable),
            "changes": len(segments) - 1,
            "segments": [{"from": round(s["from"], 3), "to": round(s["to"], 3), "value": s["value"],
                          "from_label": sampler.label(s["from"] * 60), "to_label": sampler.label(s["to"] * 60)}
                         for s in segments],
        })

    _, moon0 = sampler.positions(0)
    _, moon1 = sampler.positions(60)
    shift_days_per_minute = abs(_birth_balance_days(moon1) - _birth_balance_days(moon0))

    by_key = {f["key"]: f for f in factors}
    headline_keys = ["lagna", "d9", "moon_pada", "dasha"]
    tightest = min((by_key[k] for k in headline_keys), key=lambda f: f["stable_minutes"])
    lagna = by_key["lagna"]
    if tightest["key"] == "lagna":
        headline = (f"Your Ascendant is {lagna['band']['name']}: it changes within "
                    f"{tightest['stable_minutes']:.0f} min of your recorded time.")
    else:
        headline = (f"Your Ascendant holds for {lagna['stable_minutes']:.0f} min either way. "
                    f"The {tightest['label'].split(' (')[0]} is the most delicate: it changes within "
                    f"{tightest['stable_minutes']:.0f} min.")

    return {
        "recorded_time": sampler.label(0),
        "window_minutes": window_minutes,
        "headline": headline,
        "dasha_shift_days_per_minute": round(shift_days_per_minute, 2),
        "factors": factors,
    }
