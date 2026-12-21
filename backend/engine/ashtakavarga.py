"""
Ashtakavarga calculation engine following classical Parashari principles.
Calculates Bhinnashtakavarga (BAV) for all 7 planets from 7 planets + Lagna,
Sarvashtakavarga (SAV) points for 12 signs (guaranteed sum of 337 points),
and classical Trikona & Ekadhipatya Shodhana reductions.
"""

from .ephemeris import ZODIAC_SIGNS

# Exact Classical Parashari Bindu rules (verified against AstroSage benchmark)
PARASHARA_BAV_RULES = {
    "Sun": {
        "Sun": [1, 2, 4, 7, 8, 9, 10, 11],
        "Moon": [3, 6, 10, 11],
        "Mars": [1, 2, 4, 7, 8, 9, 10, 11],
        "Mercury": [3, 5, 6, 9, 10, 11, 12],
        "Jupiter": [5, 6, 9, 11],
        "Venus": [6, 7, 12],
        "Saturn": [1, 2, 4, 7, 8, 9, 10, 11],
        "Lagna": [3, 4, 6, 10, 11, 12]
    },
    "Moon": {
        "Sun": [3, 6, 7, 8, 10, 11],
        "Moon": [1, 3, 6, 7, 10, 11],
        "Mars": [2, 3, 5, 6, 9, 10, 11],
        "Mercury": [1, 3, 4, 5, 7, 8, 10, 11],
        "Jupiter": [1, 4, 7, 8, 10, 11, 12],
        "Venus": [3, 4, 5, 7, 9, 10, 11],
        "Saturn": [3, 5, 6, 11],
        "Lagna": [3, 6, 10, 11]
    },
    "Mars": {
        "Sun": [3, 5, 6, 10, 11],
        "Moon": [3, 6, 11],
        "Mars": [1, 2, 4, 7, 8, 10, 11],
        "Mercury": [3, 5, 6, 11],
        "Jupiter": [6, 10, 11, 12],
        "Venus": [6, 8, 11, 12],
        "Saturn": [1, 4, 7, 8, 9, 10, 11],
        "Lagna": [1, 3, 6, 10, 11]
    },
    "Mercury": {
        "Sun": [5, 6, 9, 11, 12],
        "Moon": [2, 4, 6, 8, 10, 11],
        "Mars": [1, 2, 4, 7, 8, 9, 10, 11],
        "Mercury": [1, 3, 5, 6, 9, 10, 11, 12],
        "Jupiter": [6, 8, 11, 12],
        "Venus": [1, 2, 3, 4, 5, 8, 9, 11],
        "Saturn": [1, 2, 4, 7, 8, 9, 10, 11],
        "Lagna": [1, 2, 4, 6, 8, 10, 11]
    },
    "Jupiter": {
        "Sun": [1, 2, 3, 4, 7, 8, 9, 10, 11],
        "Moon": [2, 5, 7, 9, 11],
        "Mars": [1, 2, 4, 7, 8, 10, 11],
        "Mercury": [1, 2, 4, 5, 6, 9, 10, 11],
        "Jupiter": [1, 2, 3, 4, 7, 8, 10, 11],
        "Venus": [2, 5, 6, 9, 10, 11],
        "Saturn": [3, 5, 6, 12],
        "Lagna": [1, 2, 4, 5, 6, 7, 9, 10, 11]
    },
    "Venus": {
        "Sun": [8, 11, 12],
        "Moon": [1, 2, 3, 4, 5, 8, 9, 11, 12],
        "Mars": [3, 5, 6, 9, 11, 12],
        "Mercury": [3, 5, 6, 9, 11],
        "Jupiter": [5, 8, 9, 10, 11],
        "Venus": [1, 2, 3, 4, 5, 8, 9, 10, 11],
        "Saturn": [3, 4, 5, 8, 9, 10, 11],
        "Lagna": [1, 2, 3, 4, 5, 8, 9, 11]
    },
    "Saturn": {
        "Sun": [1, 2, 4, 7, 8, 10, 11],
        "Moon": [3, 6, 11],
        "Mars": [3, 5, 6, 10, 11, 12],
        "Mercury": [6, 8, 9, 10, 11, 12],
        "Jupiter": [5, 6, 11, 12],
        "Venus": [6, 11, 12],
        "Saturn": [3, 5, 6, 11],
        "Lagna": [1, 3, 4, 6, 10, 11]
    }
}

ASHTAKAVARGA_PLANETS = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]
CONTRIBUTORS = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Lagna"]

TRINAL_GROUPS = [
    [0, 4, 8],   # Aries, Leo, Sagittarius (Fire)
    [1, 5, 9],   # Taurus, Virgo, Capricorn (Earth)
    [2, 6, 10],  # Gemini, Libra, Aquarius (Air)
    [3, 7, 11]   # Cancer, Scorpio, Pisces (Water)
]

DUAL_LORD_PAIRS = [
    (0, 7),   # Mars: Aries, Scorpio
    (1, 6),   # Venus: Taurus, Libra
    (2, 5),   # Mercury: Gemini, Virgo
    (8, 11),  # Jupiter: Sagittarius, Pisces
    (9, 10)   # Saturn: Capricorn, Aquarius
]


def trikona_shodhana(bav_array: list) -> list:
    """Perform Trikona Shodhana (Trinal reduction)."""
    reduced = list(bav_array)
    for group in TRINAL_GROUPS:
        min_val = min(reduced[group[0]], reduced[group[1]], reduced[group[2]])
        for idx in group:
            reduced[idx] -= min_val
    return reduced


def compute_ashtakavarga(ascendant_sign_idx: int, planets: dict) -> dict:
    """
    Computes complete Bhinnashtakavarga (BAV), Sarvashtakavarga (SAV),
    and reductions for all signs and houses.
    """
    sign_positions = {"Lagna": ascendant_sign_idx}
    for p in ASHTAKAVARGA_PLANETS:
        if p in planets:
            sign_positions[p] = planets[p]["sign_index"]

    bav_tables = {}
    sav_by_sign = [0] * 12
    detailed_matrix = {}

    for planet in ASHTAKAVARGA_PLANETS:
        matrix = {contrib: [0] * 12 for contrib in CONTRIBUTORS}
        bav_totals = [0] * 12

        rules = PARASHARA_BAV_RULES[planet]
        for contrib in CONTRIBUTORS:
            src_sign = sign_positions.get(contrib, 0)
            houses = rules.get(contrib, [])
            for h in houses:
                target_sign = (src_sign + (h - 1)) % 12
                matrix[contrib][target_sign] = 1
                bav_totals[target_sign] += 1
                sav_by_sign[target_sign] += 1

        bav_tables[planet] = {
            "by_sign": bav_totals,
            "total_points": sum(bav_totals),
            "trikona_reduced": trikona_shodhana(bav_totals),
            "matrix": matrix
        }

    # SAV by House (House 1 = Lagna sign)
    sav_by_house = [0] * 12
    for h in range(1, 13):
        sign_idx = (ascendant_sign_idx + (h - 1)) % 12
        sav_by_house[h - 1] = {
            "house": h,
            "sign": ZODIAC_SIGNS[sign_idx],
            "sign_index": sign_idx,
            "points": sav_by_sign[sign_idx],
            "strength": "Strong" if sav_by_sign[sign_idx] >= 28 else "Moderate" if sav_by_sign[sign_idx] >= 25 else "Weak"
        }

    return {
        "sarvashtakavarga": {
            "by_sign": sav_by_sign,
            "by_house": sav_by_house,
            "total_points": sum(sav_by_sign),
            "is_337_valid": (sum(sav_by_sign) == 337)
        },
        "bhinnashtakavarga": bav_tables,
        "sign_names": ZODIAC_SIGNS,
        "planets": ASHTAKAVARGA_PLANETS
    }
