"""
Personal daily timing engine.
- Day windows for a place: sunrise/sunset, the 24 planetary Horas,
  Rahu Kaal, Yamaganda, Gulika Kaal and Abhijit Muhurta.
- A personal calendar scoring each day by Tara Bala (Moon's nakshatra counted
  from the birth nakshatra) and Chandra Bala (Moon's sign counted from the
  birth Moon sign), both taken at local sunrise.
All instants are returned as Unix epoch milliseconds plus local "HH:MM" labels.
"""

from datetime import datetime, timedelta, timezone
import math

from tools.nirayana_vectors import reference_sky as sky

from .ephemeris import AYANAMSA_MAP, NAKSHATRAS, ZODIAC_SIGNS
from .panchang import TITHI_NAMES

NAK_SPAN = 360.0 / 27.0
UNIX_EPOCH_JD = 2440587.5

WEEKDAY_LORDS = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]  # Sunday = 0
WEEKDAY_NAMES = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
CHALDEAN_ORDER = ["Saturn", "Jupiter", "Mars", "Sun", "Venus", "Mercury", "Moon"]

# Which eighth of daylight each window occupies, by weekday (Sunday = 0)
RAHU_KAAL_PART = [8, 2, 7, 5, 6, 4, 3]
YAMAGANDA_PART = [5, 4, 3, 2, 1, 7, 6]
GULIKA_PART = [7, 6, 5, 4, 3, 2, 1]

TARAS = [
    ("Janma", "Birth", "neutral", "Traditionally a day for the body and self: rest and reflection come before big launches."),
    ("Sampat", "Wealth", "good", "Traditionally good for money matters, purchases and asking for what you want."),
    ("Vipat", "Danger", "bad", "Tradition advises postponing important starts and checking details twice."),
    ("Kshema", "Well-being", "good", "Traditionally good for health, home and steady progress."),
    ("Pratyari", "Obstruction", "bad", "Tradition advises against confrontation and signing commitments today."),
    ("Sadhaka", "Achievement", "good", "Traditionally good for goals, practice and starting ambitious work."),
    ("Vadha", "Setback", "bad", "Traditionally the most taxing of the nine; keep the day simple and protect your energy."),
    ("Mitra", "Friend", "good", "Traditionally good for meetings, friendship and working with others."),
    ("Parama Mitra", "Best Friend", "good", "Traditionally the kindest of the nine, and good for beginnings of every kind."),
]

CHANDRA_BALA_GOOD = {1, 3, 6, 7, 10, 11}

HORA_QUALITY = {
    "Sun": "authority, government, vitality",
    "Moon": "public, travel, nurturing",
    "Mars": "courage, sport, property",
    "Mercury": "study, trade, writing",
    "Jupiter": "wisdom, teaching, finance",
    "Venus": "love, art, luxury",
    "Saturn": "labour, discipline, closure",
}


def _jd_to_ms(jd: float) -> int:
    return int(round((jd - UNIX_EPOCH_JD) * 86400000.0))


def _label(jd: float, tz_offset: float) -> str:
    _, _, _, hours = sky.revjul(jd + tz_offset / 24.0)
    total_min = int(round(hours * 60.0)) % (24 * 60)
    return f"{total_min // 60:02d}:{total_min % 60:02d}"


def _span(start: float, end: float, tz_offset: float) -> dict:
    return {
        "start": _jd_to_ms(start), "end": _jd_to_ms(end),
        "start_label": _label(start, tz_offset), "end_label": _label(end, tz_offset),
    }


def _sidereal_flags(ayanamsa_name: str) -> int:
    code = AYANAMSA_MAP.get(ayanamsa_name.lower(), sky.SIDM_LAHIRI)
    if code == -1:
        return 0
    sky.set_sid_mode(code)
    return sky.FLG_SIDEREAL


def _local_midnight_jd(d, tz_offset: float) -> float:
    return sky.julday(d.year, d.month, d.day, 0.0) - tz_offset / 24.0


def _sun_event(jd_start: float, event: int, lat: float, lon: float, fallback: float) -> float:
    try:
        _, tret = sky.rise_trans(jd_start, sky.SUN, event, (lon, lat, 0.0))
        if tret[0] > 0:
            return tret[0]
    except Exception:
        pass
    return fallback


def _sunrise(d, lat: float, lon: float, tz_offset: float) -> float:
    midnight = _local_midnight_jd(d, tz_offset)
    return _sun_event(midnight, sky.CALC_RISE, lat, lon, midnight + 0.25)


def tara_for(transit_nak: int, natal_nak: int) -> dict:
    count = (transit_nak - natal_nak) % 27 + 1
    idx = (count - 1) % 9
    name, english, quality, meaning = TARAS[idx]
    return {"number": idx + 1, "count": count, "name": name, "english": english,
            "quality": quality, "meaning": meaning}


def chandra_bala_for(transit_sign: int, natal_sign: int) -> dict:
    house = (transit_sign - natal_sign) % 12 + 1
    return {"house": house, "good": house in CHANDRA_BALA_GOOD}


def day_level(tara: dict, chandra: dict) -> int:
    """0 (avoid) .. 3 (golden): Tara contributes 0/1/2, Chandra Bala adds 1."""
    tara_score = {"good": 2, "neutral": 1, "bad": 0}[tara["quality"]]
    return min(3, tara_score + (1 if chandra["good"] else 0))


def compute_day_windows(now_utc: datetime, lat: float, lon: float, tz_offset: float) -> dict:
    """Windows for the Vedic day (sunrise to next sunrise) containing now_utc."""
    local_now = now_utc + timedelta(hours=tz_offset)
    jd_now = sky.julday(now_utc.year, now_utc.month, now_utc.day,
                        now_utc.hour + now_utc.minute / 60.0 + now_utc.second / 3600.0)

    day = local_now.date()
    sunrise = _sunrise(day, lat, lon, tz_offset)
    if jd_now < sunrise:
        day = day - timedelta(days=1)
        sunrise = _sunrise(day, lat, lon, tz_offset)
    sunset = _sun_event(sunrise, sky.CALC_SET, lat, lon, sunrise + 0.5)
    next_sunrise = _sunrise(day + timedelta(days=1), lat, lon, tz_offset)

    weekday = (day.weekday() + 1) % 7  # Sunday = 0
    day_len = sunset - sunrise
    night_len = next_sunrise - sunset
    eighth = day_len / 8.0

    def part(n):
        return _span(sunrise + (n - 1) * eighth, sunrise + n * eighth, tz_offset)

    horas = []
    ruler_idx = CHALDEAN_ORDER.index(WEEKDAY_LORDS[weekday])
    for i in range(24):
        if i < 12:
            start = sunrise + i * day_len / 12.0
            end = start + day_len / 12.0
        else:
            start = sunset + (i - 12) * night_len / 12.0
            end = start + night_len / 12.0
        ruler = CHALDEAN_ORDER[(ruler_idx + i) % 7]
        horas.append(dict(_span(start, end, tz_offset), ruler=ruler, is_day=i < 12,
                          quality=HORA_QUALITY[ruler]))

    return {
        "date": day.isoformat(),
        "weekday": WEEKDAY_NAMES[weekday],
        "day_lord": WEEKDAY_LORDS[weekday],
        "now": _jd_to_ms(jd_now),
        "sunrise": _span(sunrise, sunrise, tz_offset),
        "sunset": _span(sunset, sunset, tz_offset),
        "next_sunrise": _span(next_sunrise, next_sunrise, tz_offset),
        "rahu_kaal": part(RAHU_KAAL_PART[weekday]),
        "yamaganda": part(YAMAGANDA_PART[weekday]),
        "gulika": part(GULIKA_PART[weekday]),
        "abhijit": dict(_span(sunrise + 7 * day_len / 15.0, sunrise + 8 * day_len / 15.0, tz_offset),
                        observed=weekday != 3),
        "horas": horas,
    }


def compute_calendar(start_day, days: int, lat: float, lon: float, tz_offset: float,
                     natal_nak: int, natal_moon_sign: int, ayanamsa_name: str = "lahiri") -> list:
    flags = _sidereal_flags(ayanamsa_name)
    result = []
    for i in range(days):
        d = start_day + timedelta(days=i)
        jd = _sunrise(d, lat, lon, tz_offset)
        moon = sky.calc_ut(jd, sky.MOON, flags)[0][0] % 360.0
        sun = sky.calc_ut(jd, sky.SUN, flags)[0][0] % 360.0
        nak = int(moon / NAK_SPAN)
        sign = int(moon / 30.0)
        tithi = int(((moon - sun) % 360.0) / 12.0) + 1
        tara = tara_for(nak, natal_nak)
        chandra = chandra_bala_for(sign, natal_moon_sign)
        result.append({
            "date": d.isoformat(),
            "weekday": (d.weekday() + 1) % 7,
            "nakshatra": NAKSHATRAS[nak],
            "nakshatra_index": nak,
            "moon_sign": ZODIAC_SIGNS[sign],
            "tithi": tithi,
            "tithi_name": _tithi_name(tithi),
            "tara": tara["number"],
            "tara_count": tara["count"],
            "chandra_house": chandra["house"],
            "chandra_good": chandra["good"],
            "level": day_level(tara, chandra),
        })
    return result


def _tithi_name(tithi: int) -> str:
    if tithi == 15:
        return "Purnima"
    if tithi == 30:
        return "Amavasya"
    paksha = "Shukla" if tithi <= 15 else "Krishna"
    return f"{paksha} {TITHI_NAMES[(tithi - 1) % 15]}"


def _nakshatra_change(sunrise: float, next_sunrise: float, flags: int,
                      natal_nak: int, tz_offset: float) -> dict | None:
    """First Moon star change in this sunrise-to-sunrise day, to minute precision."""
    moon_start = sky.calc_ut(sunrise, sky.MOON, flags)[0][0] % 360.0
    nak = int(moon_start / NAK_SPAN)
    distance = (nak + 1) * NAK_SPAN - moon_start

    def advance(jd):
        moon = sky.calc_ut(jd, sky.MOON, flags)[0][0] % 360.0
        return (moon - moon_start) % 360.0

    if advance(next_sunrise) <= distance:
        return None
    low, high = sunrise, next_sunrise
    while (high - low) * 86400.0 > 1.0:
        middle = (low + high) / 2.0
        if advance(middle) < distance:
            low = middle
        else:
            high = middle

    # Round forward to a UTC minute, checking it is the first minute in the new star.
    at = math.ceil(_jd_to_ms(high) / 60000.0) * 60000
    previous_minute = UNIX_EPOCH_JD + (at - 60000) / 86400000.0
    if previous_minute >= sunrise and advance(previous_minute) >= distance:
        at -= 60000
    if at >= _jd_to_ms(next_sunrise):
        at = min(_jd_to_ms(high), _jd_to_ms(next_sunrise) - 1)
    next_nak = (nak + 1) % 27
    return {
        "at": at,
        "at_label": _label(UNIX_EPOCH_JD + at / 86400000.0, tz_offset),
        "nakshatra": NAKSHATRAS[next_nak],
        "tara": tara_for(next_nak, natal_nak),
    }


def compute_daily(params: dict, now_utc: datetime = None) -> dict:
    now_utc = now_utc or datetime.now(timezone.utc).replace(tzinfo=None)
    lat = float(params.get("lat", 28.6139))
    lon = float(params.get("lon", 77.2090))
    tz_offset = float(params.get("tz_offset", 5.5))
    natal_nak = int(params.get("moon_nakshatra_index", 0))
    natal_sign = int(params.get("moon_sign_index", 0))
    ayanamsa = params.get("ayanamsa", "lahiri")
    days = max(1, min(int(params.get("days", 365)), 730))
    # Optional "start" (YYYY-MM-DD) shifts the calendar, e.g. to score past journal days

    today = compute_day_windows(now_utc, lat, lon, tz_offset)
    start = params.get("start")
    start_day = (datetime.fromisoformat(start).date() if start
                 else datetime.fromisoformat(today["date"]).date())
    calendar = compute_calendar(start_day, days, lat, lon, tz_offset, natal_nak, natal_sign, ayanamsa)

    # The day's verdict is the calendar's sunrise sample, even with a custom calendar start.
    day = next((d for d in calendar if d["date"] == today["date"]), None)
    if day is None:
        today_date = datetime.fromisoformat(today["date"]).date()
        day = compute_calendar(today_date, 1, lat, lon, tz_offset, natal_nak, natal_sign, ayanamsa)[0]
    today["tara"] = tara_for(day["nakshatra_index"], natal_nak)
    today["chandra_bala"] = {"house": day["chandra_house"], "good": day["chandra_good"]}
    today["level"] = day["level"]

    # The Moon chip keeps the live position; a day's first star change is retained after it occurs.
    flags = _sidereal_flags(ayanamsa)
    jd_now = UNIX_EPOCH_JD + today["now"] / 86400000.0
    moon_now = sky.calc_ut(jd_now, sky.MOON, flags)[0][0] % 360.0
    nak_now = int(moon_now / NAK_SPAN)
    sign_now = int(moon_now / 30.0)

    today["moon"] = {
        "nakshatra": NAKSHATRAS[nak_now],
        "nakshatra_index": nak_now,
        "sign": ZODIAC_SIGNS[sign_now],
        "degree_in_nakshatra_pct": round((moon_now % NAK_SPAN) / NAK_SPAN * 100.0, 1),
    }
    today["nakshatra_change"] = _nakshatra_change(
        UNIX_EPOCH_JD + today["sunrise"]["start"] / 86400000.0,
        UNIX_EPOCH_JD + today["next_sunrise"]["start"] / 86400000.0,
        flags, natal_nak, tz_offset,
    )

    return {
        "location": {"lat": lat, "lon": lon, "tz_offset": tz_offset},
        "today": today,
        "taras": [{"number": i + 1, "name": t[0], "english": t[1], "quality": t[2], "meaning": t[3]}
                  for i, t in enumerate(TARAS)],
        "calendar": calendar,
    }
