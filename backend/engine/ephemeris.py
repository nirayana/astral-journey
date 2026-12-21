"""
Ephemeris and astronomical calculation engine for the offline Python reference on Nirayana.
Provides accurate sidereal planetary positions, ayanamsa, ascendant, house cusps,
speeds, retrograde status, combustion, avasthas, and dignities.
"""

import math
from datetime import datetime
from tools.nirayana_vectors import reference_sky as sky

# Constants
ZODIAC_SIGNS = [
    "Aries", "Taurus", "Gemini", "Cancer", "Leo", "Virgo",
    "Libra", "Scorpio", "Sagittarius", "Capricorn", "Aquarius", "Pisces"
]

ZODIAC_LORDS = [
    "Mars", "Venus", "Mercury", "Moon", "Sun", "Mercury",
    "Venus", "Mars", "Jupiter", "Saturn", "Saturn", "Jupiter"
]

NAKSHATRAS = [
    "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigashira", "Ardra",
    "Punarvasu", "Pushya", "Ashlesha", "Magha", "Purva Phalguni", "Uttara Phalguni",
    "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha", "Jyeshtha",
    "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana", "Dhanishta", "Shatabhisha",
    "Purva Bhadrapada", "Uttara Bhadrapada", "Revati"
]

NAKSHATRA_LORDS = [
    "Ketu", "Venus", "Sun", "Moon", "Mars", "Rahu", "Jupiter", "Saturn", "Mercury",
    "Ketu", "Venus", "Sun", "Moon", "Mars", "Rahu", "Jupiter", "Saturn", "Mercury",
    "Ketu", "Venus", "Sun", "Moon", "Mars", "Rahu", "Jupiter", "Saturn", "Mercury"
]

DASHA_PLANETS = ["Ketu", "Venus", "Sun", "Moon", "Mars", "Rahu", "Jupiter", "Saturn", "Mercury"]
DASHA_YEARS = {
    "Ketu": 7, "Venus": 20, "Sun": 6, "Moon": 10, "Mars": 7,
    "Rahu": 18, "Jupiter": 16, "Saturn": 19, "Mercury": 17
}

AYANAMSA_MAP = {
    "lahiri": sky.SIDM_LAHIRI,
    "krishnamurti": sky.SIDM_KRISHNAMURTI,
    "raman": sky.SIDM_RAMAN,
    "fagan_bradley": sky.SIDM_FAGAN_BRADLEY,
    "yukteshwar": sky.SIDM_YUKTESHWAR,
    "tropical": -1
}

# Combustion limit (distance from Sun in degrees)
COMBUSTION_LIMITS = {
    "Moon": 12.0,
    "Mars": 17.0,
    "Mercury": 14.0,  # 12.0 if retrograde
    "Jupiter": 11.0,
    "Venus": 10.0,    # 8.0 if retrograde
    "Saturn": 15.0
}

# Exaltation & Debilitation deep degrees (in absolute sidereal degrees 0..360)
# Sun: Aries 10°, Moon: Taurus 3°, Mars: Capricorn 28°, Mercury: Virgo 15°,
# Jupiter: Cancer 5°, Venus: Pisces 27°, Saturn: Libra 20°, Rahu: Taurus 20°, Ketu: Scorpio 20°
EXALTATION_DEGREES = {
    "Sun": 10.0,
    "Moon": 33.0,
    "Mars": 298.0,
    "Mercury": 165.0,
    "Jupiter": 95.0,
    "Venus": 357.0,
    "Saturn": 200.0,
    "Rahu": 50.0,     # Taurus 20° (some take Gemini 15°)
    "Ketu": 230.0     # Scorpio 20°
}

DEBILITATION_DEGREES = {
    "Sun": 190.0,    # Libra 10°
    "Moon": 213.0,   # Scorpio 3°
    "Mars": 118.0,   # Cancer 28°
    "Mercury": 345.0,# Pisces 15°
    "Jupiter": 275.0,# Capricorn 5°
    "Venus": 177.0,  # Virgo 27°
    "Saturn": 20.0,  # Aries 20°
    "Rahu": 230.0,   # Scorpio 20°
    "Ketu": 50.0     # Taurus 20°
}

# Own signs (0-indexed: 0=Aries .. 11=Pisces)
OWN_SIGNS = {
    "Sun": [4],
    "Moon": [3],
    "Mars": [0, 7],
    "Mercury": [2, 5],
    "Jupiter": [8, 11],
    "Venus": [1, 6],
    "Saturn": [9, 10],
    "Rahu": [10],    # Co-lord of Aquarius
    "Ketu": [7]      # Co-lord of Scorpio
}

# Moolatrikona zones: sign index and (start_deg, end_deg)
MOOLATRIKONA = {
    "Sun": (4, 0.0, 20.0),       # Leo 0-20°
    "Moon": (1, 3.0, 30.0),      # Taurus 3-30°
    "Mars": (0, 0.0, 12.0),      # Aries 0-12°
    "Mercury": (5, 15.0, 20.0),  # Virgo 15-20°
    "Jupiter": (8, 0.0, 10.0),   # Sagittarius 0-10°
    "Venus": (6, 0.0, 15.0),     # Libra 0-15°
    "Saturn": (10, 0.0, 20.0)    # Aquarius 0-20°
}

# Natural Friendship (Naisargika Maitri)
# 1 = Friend, 0 = Neutral, -1 = Enemy
NATURAL_FRIENDSHIP = {
    "Sun":     {"Moon": 1, "Mars": 1, "Jupiter": 1, "Mercury": 0, "Venus": -1, "Saturn": -1},
    "Moon":    {"Sun": 1, "Mercury": 1, "Mars": 0, "Jupiter": 0, "Venus": 0, "Saturn": 0},
    "Mars":    {"Sun": 1, "Moon": 1, "Jupiter": 1, "Venus": 0, "Saturn": 0, "Mercury": -1},
    "Mercury": {"Sun": 1, "Venus": 1, "Mars": 0, "Jupiter": 0, "Saturn": 0, "Moon": -1},
    "Jupiter": {"Sun": 1, "Moon": 1, "Mars": 1, "Saturn": 0, "Mercury": -1, "Venus": -1},
    "Venus":   {"Mercury": 1, "Saturn": 1, "Mars": 0, "Jupiter": 0, "Sun": -1, "Moon": -1},
    "Saturn":  {"Mercury": 1, "Venus": 1, "Jupiter": 0, "Sun": -1, "Moon": -1, "Mars": -1}
}


def to_dms(deg_float: float):
    """Convert floating degrees to degrees, minutes, seconds."""
    deg_float = deg_float % 360.0
    d = int(deg_float)
    m_float = (deg_float - d) * 60.0
    m = int(m_float)
    s = round((m_float - m) * 60.0)
    if s >= 60:
        s = 0
        m += 1
    if m >= 60:
        m = 0
        d = (d + 1) % 360
    return d, m, s


def format_dms(deg_float: float) -> str:
    """Format degrees into standard string: DD° MM' SS\"."""
    d, m, s = to_dms(deg_float)
    return f"{d:02d}° {m:02d}' {s:02d}\""


def get_sub_lord(nak_idx: int, nak_deg: float) -> str:
    """Calculate KP Sub-Lord from degree inside Nakshatra (0..13.333333°)."""
    start_planet = DASHA_PLANETS[nak_idx % 9]
    start_idx = DASHA_PLANETS.index(start_planet)
    nak_minutes = nak_deg * 60.0
    accum = 0.0
    for i in range(9):
        p = DASHA_PLANETS[(start_idx + i) % 9]
        span = (DASHA_YEARS[p] / 120.0) * 800.0  # 800 minutes in 13°20'
        accum += span
        if nak_minutes < accum:
            return p
    return DASHA_PLANETS[(start_idx + 8) % 9]


def get_avastha(sign_idx: int, sign_deg: float) -> str:
    """Determine Baladi Avastha (Infancy to Death)."""
    is_odd = (sign_idx % 2 == 0)  # 0=Aries (odd), 1=Taurus (even)
    if is_odd:
        if sign_deg < 6.0: return "Bala (Infant)"
        elif sign_deg < 12.0: return "Kumara (Youth)"
        elif sign_deg < 18.0: return "Yuva (Adult)"
        elif sign_deg < 24.0: return "Vriddha (Advanced)"
        else: return "Mrita (Dormant)"
    else:
        if sign_deg < 6.0: return "Mrita (Dormant)"
        elif sign_deg < 12.0: return "Vriddha (Advanced)"
        elif sign_deg < 18.0: return "Yuva (Adult)"
        elif sign_deg < 24.0: return "Kumara (Youth)"
        else: return "Bala (Infant)"


def calculate_dignity(planet: str, abs_deg: float, sign_idx: int, sign_deg: float,
                      planet_signs: dict) -> str:
    """
    Calculate planetary dignity using classical Parashari five-fold friendship (Panchadha Maitri).
    """
    if planet in ["Uranus", "Neptune", "Pluto"]:
        return "Neutral"

    # 1. Exalted / Debilitated
    if planet in EXALTATION_DEGREES:
        ex_sign = int(EXALTATION_DEGREES[planet] / 30)
        deb_sign = int(DEBILITATION_DEGREES[planet] / 30)
        if sign_idx == ex_sign:
            return "Exalted (Uccha)"
        if sign_idx == deb_sign:
            return "Debilitated (Neecha)"

    # 2. Moolatrikona
    if planet in MOOLATRIKONA:
        m_sign, m_start, m_end = MOOLATRIKONA[planet]
        if sign_idx == m_sign and m_start <= sign_deg < m_end:
            return "Moolatrikona"

    # 3. Own Sign (Swakshetra)
    if planet in OWN_SIGNS and sign_idx in OWN_SIGNS[planet]:
        return "Own Sign (Swakshetra)"

    # Rahu & Ketu simplified dignities
    if planet == "Rahu":
        if sign_idx in [1, 2]: return "Exalted"
        if sign_idx in [7, 8]: return "Debilitated"
        if sign_idx == 10: return "Own Sign"
        return "Neutral"
    if planet == "Ketu":
        if sign_idx in [7, 8]: return "Exalted"
        if sign_idx in [1, 2]: return "Debilitated"
        if sign_idx == 7: return "Own Sign"
        return "Neutral"

    # 4. Five-fold relationship (Panchadha Maitri) with sign lord
    sign_lord = ZODIAC_LORDS[sign_idx]
    if sign_lord == planet:
        return "Own Sign"

    # Natural relationship
    nat = NATURAL_FRIENDSHIP.get(planet, {}).get(sign_lord, 0)

    # Temporal relationship (Tatkalika Maitri):
    # Planets in 2nd, 3rd, 4th, 10th, 11th, 12th from each other are temporal friends (+1), else enemies (-1)
    if sign_lord in planet_signs:
        lord_sign = planet_signs[sign_lord]
        diff = (sign_idx - lord_sign) % 12
        tatkalika = 1 if diff in [1, 2, 3, 9, 10, 11] else -1
    else:
        tatkalika = 0

    combined = nat + tatkalika
    if combined >= 2:
        return "Great Friend (Adhi Mitra)"
    elif combined == 1:
        return "Friend (Mitra)"
    elif combined == 0:
        return "Neutral (Sama)"
    elif combined == -1:
        return "Enemy (Shatru)"
    else:
        return "Great Enemy (Adhi Shatru)"


def compute_chart(year: int, month: int, day: int, hour: int, minute: int, second: int,
                  lat: float, lon: float, tz_offset: float,
                  ayanamsa_name: str = "lahiri", node_type: str = "mean") -> dict:
    """
    Main astronomical calculation function.
    Returns complete sidereal chart data including Lagna, Planets, Ayanamsa, Houses.
    """
    # 1. Julian Day UT calculation
    decimal_local_hour = hour + minute / 60.0 + second / 3600.0
    decimal_ut_hour = decimal_local_hour - tz_offset
    
    # Adjust day if UT crosses midnight
    ut_day = day
    ut_month = month
    ut_year = year
    if decimal_ut_hour < 0:
        decimal_ut_hour += 24.0
        # step day back
        dt = datetime(year, month, day) - datetime.resolution
        # Use python datetime for clean calendar rollover
        from datetime import timedelta
        prev_dt = datetime(year, month, day) - timedelta(days=1)
        ut_year, ut_month, ut_day = prev_dt.year, prev_dt.month, prev_dt.day
    elif decimal_ut_hour >= 24.0:
        decimal_ut_hour -= 24.0
        from datetime import timedelta
        next_dt = datetime(year, month, day) + timedelta(days=1)
        ut_year, ut_month, ut_day = next_dt.year, next_dt.month, next_dt.day

    jd_ut = sky.julday(ut_year, ut_month, ut_day, decimal_ut_hour)

    # 2. Set Ayanamsa
    ay_code = AYANAMSA_MAP.get(ayanamsa_name.lower(), sky.SIDM_LAHIRI)
    is_sidereal = (ay_code != -1)
    if is_sidereal:
        sky.set_sid_mode(ay_code)
        ayanamsa_val = sky.get_ayanamsa_ut(jd_ut)
    else:
        ayanamsa_val = 0.0

    calc_flags = sky.FLG_SPEED
    if is_sidereal:
        calc_flags |= sky.FLG_SIDEREAL

    # 3. Ascendant and Houses
    # 'P' for Placidus, 'W' for Whole sign, 'E' for Equal
    cusps, ascmc = sky.houses_ex(jd_ut, lat, lon, b'W', calc_flags)
    lagna_deg = ascmc[0] % 360.0
    mc_deg = ascmc[1] % 360.0
    armc = ascmc[2]  # Right ascension of MC

    # Sidereal time at Greenwich + lon gives local sidereal time
    gst = sky.sidtime(jd_ut)
    lst = (gst + lon / 15.0) % 24.0
    lst_h = int(lst)
    lst_m = int((lst - lst_h) * 60)
    lst_s = round(((lst - lst_h) * 60 - lst_m) * 60)
    sidereal_time_str = f"{lst_h:02d}:{lst_m:02d}:{lst_s:02d}"

    lagna_sign_idx = int(lagna_deg / 30)
    lagna_sign_deg = lagna_deg % 30
    nak_span = 360.0 / 27.0
    lagna_nak_idx = int(lagna_deg / nak_span)
    lagna_pada = int((lagna_deg % nak_span) / (nak_span / 4.0)) + 1

    ascendant_info = {
        "longitude": lagna_deg,
        "sign_index": lagna_sign_idx,
        "sign": ZODIAC_SIGNS[lagna_sign_idx],
        "sign_lord": ZODIAC_LORDS[lagna_sign_idx],
        "degree_in_sign": lagna_sign_deg,
        "dms": format_dms(lagna_sign_deg),
        "nakshatra": NAKSHATRAS[lagna_nak_idx],
        "nakshatra_index": lagna_nak_idx,
        "nakshatra_lord": NAKSHATRA_LORDS[lagna_nak_idx],
        "pada": lagna_pada,
        "sub_lord": get_sub_lord(lagna_nak_idx, lagna_deg % nak_span)
    }

    # 4. Planets setup
    node_flag = sky.TRUE_NODE if node_type.lower() == "true" else sky.MEAN_NODE
    planet_defs = [
        ("Sun", sky.SUN),
        ("Moon", sky.MOON),
        ("Mars", sky.MARS),
        ("Mercury", sky.MERCURY),
        ("Jupiter", sky.JUPITER),
        ("Venus", sky.VENUS),
        ("Saturn", sky.SATURN),
        ("Rahu", node_flag),
        ("Uranus", sky.URANUS),
        ("Neptune", sky.NEPTUNE),
        ("Pluto", sky.PLUTO)
    ]

    raw_planets = {}
    planet_signs = {}

    # Calculate raw positions
    for name, p_id in planet_defs:
        res, _ = sky.calc_ut(jd_ut, p_id, calc_flags)
        pos = res[0] % 360.0
        speed = res[3]
        s_idx = int(pos / 30)
        raw_planets[name] = {
            "longitude": pos,
            "speed": speed,
            "is_retrograde": (speed < 0 and name not in ["Rahu"]),
            "sign_idx": s_idx,
            "sign_deg": pos % 30
        }
        planet_signs[name] = s_idx

    # Ketu is exactly 180° opposite Rahu
    rahu_lon = raw_planets["Rahu"]["longitude"]
    ketu_lon = (rahu_lon + 180.0) % 360.0
    ketu_s_idx = int(ketu_lon / 30)
    raw_planets["Ketu"] = {
        "longitude": ketu_lon,
        "speed": raw_planets["Rahu"]["speed"],
        "is_retrograde": True,
        "sign_idx": ketu_s_idx,
        "sign_deg": ketu_lon % 30
    }
    planet_signs["Ketu"] = ketu_s_idx
    if raw_planets["Rahu"]["speed"] < 0:
        raw_planets["Rahu"]["is_retrograde"] = True

    # 5. Build enriched planet objects
    sun_lon = raw_planets["Sun"]["longitude"]
    planets_result = {}

    order = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn",
             "Rahu", "Ketu", "Uranus", "Neptune", "Pluto"]

    for name in order:
        p_data = raw_planets[name]
        pos = p_data["longitude"]
        s_idx = p_data["sign_idx"]
        s_deg = p_data["sign_deg"]
        speed = p_data["speed"]
        is_retro = p_data["is_retrograde"]

        # Nakshatra
        nak_idx = int(pos / nak_span)
        nak_deg = pos % nak_span
        pada = int(nak_deg / (nak_span / 4.0)) + 1
        nak_lord = NAKSHATRA_LORDS[nak_idx]
        sub_lord = get_sub_lord(nak_idx, nak_deg)

        # Whole Sign House: Lagna sign = House 1
        house_num = ((s_idx - lagna_sign_idx) % 12) + 1

        # Combustion check
        is_combust = False
        if name not in ["Sun", "Rahu", "Ketu", "Uranus", "Neptune", "Pluto"]:
            dist_to_sun = abs(pos - sun_lon)
            if dist_to_sun > 180.0:
                dist_to_sun = 360.0 - dist_to_sun
            limit = COMBUSTION_LIMITS.get(name, 10.0)
            if is_retro and name in ["Mercury", "Venus"]:
                limit -= 2.0
            is_combust = (dist_to_sun <= limit)

        # Dignity & Avastha
        dignity = calculate_dignity(name, pos, s_idx, s_deg, planet_signs)
        avastha = get_avastha(s_idx, s_deg)

        planets_result[name] = {
            "name": name,
            "longitude": pos,
            "sign": ZODIAC_SIGNS[s_idx],
            "sign_index": s_idx,
            "sign_lord": ZODIAC_LORDS[s_idx],
            "degree_in_sign": s_deg,
            "dms": format_dms(s_deg),
            "total_dms": format_dms(pos),
            "speed": speed,
            "is_retrograde": is_retro,
            "is_combust": is_combust,
            "house": house_num,
            "nakshatra": NAKSHATRAS[nak_idx],
            "nakshatra_index": nak_idx,
            "nakshatra_lord": nak_lord,
            "pada": pada,
            "sub_lord": sub_lord,
            "dignity": dignity,
            "avastha": avastha
        }

    return {
        "julian_day": jd_ut,
        "ayanamsa_name": ayanamsa_name,
        "ayanamsa_value": ayanamsa_val,
        "ayanamsa_dms": format_dms(ayanamsa_val),
        "sidereal_time": sidereal_time_str,
        "ascendant": ascendant_info,
        "planets": planets_result,
        "mc_longitude": mc_deg
    }
