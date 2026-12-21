"""
Parashari Shodashvarga (16 Divisional Charts) calculation engine.
Calculates sign placement for all bodies in:
D1 (Rashi), D2 (Hora), D3 (Drekkana), D4 (Chaturthamsha), D7 (Saptamsha),
D9 (Navamsha), D10 (Dashamsha), D12 (Dwadasamsha), D16 (Shodashamsha),
D20 (Vimshamsha), D24 (Chaturvimshamsha), D27 (Saptavimshamsha),
D30 (Trimshamsha), D40 (Khavedamsha), D45 (Akshavedamsha), D60 (Shashtiamsha).
"""

from .ephemeris import ZODIAC_SIGNS, ZODIAC_LORDS

VARGA_NAMES = {
    "D1": ("Rashi", "Physical Body & General Life"),
    "D2": ("Hora", "Wealth & Financial Prosperity"),
    "D3": ("Drekkana", "Siblings, Courage & Energy"),
    "D4": ("Chaturthamsha", "Destiny, Fortune & Immovable Property"),
    "D7": ("Saptamsha", "Children & Progeny"),
    "D9": ("Navamsha", "Spouse, Dharma & Soul Potential"),
    "D10": ("Dashamsha", "Career, Profession & Social Status"),
    "D12": ("Dwadasamsha", "Parents, Lineage & Past Heritage"),
    "D16": ("Shodashamsha", "Vehicles, Conveyances & Inner Happiness"),
    "D20": ("Vimshamsha", "Spiritual Evolution & Worship"),
    "D24": ("Chaturvimshamsha", "Learning, Knowledge & Intellect"),
    "D27": ("Saptavimshamsha", "Inherent Strengths & Weaknesses"),
    "D30": ("Trimshamsha", "Misfortunes, Arishta & Adversities"),
    "D40": ("Khavedamsha", "Auspicious & Inauspicious Results"),
    "D45": ("Akshavedamsha", "General Character & Moral Standing"),
    "D60": ("Shashtiamsha", "Past Life Karma & Root Causes")
}


def calc_varga_sign(deg_float: float, varga_code: str) -> int:
    """
    Calculates the sign index (0..11) of a point for a specified divisional chart.
    """
    deg_float = deg_float % 360.0
    s = int(deg_float / 30.0)
    deg = deg_float % 30.0
    is_odd = (s % 2 == 0)  # Aries=0 is odd, Taurus=1 is even

    code = varga_code.upper()

    if code == "D1":
        return s

    elif code == "D2":
        # Hora (15°): Odd: 0-15 Leo(4), 15-30 Cancer(3). Even: 0-15 Cancer(3), 15-30 Leo(4)
        if is_odd:
            return 4 if deg < 15.0 else 3
        else:
            return 3 if deg < 15.0 else 4

    elif code == "D3":
        # Drekkana (10°): 0-10 same, 10-20 5th, 20-30 9th
        k = int(deg / 10.0)
        offsets = [0, 4, 8]
        return (s + offsets[min(k, 2)]) % 12

    elif code == "D4":
        # Chaturthamsha (7°30'): 1st same, 2nd 4th, 3rd 7th, 4th 10th
        k = int(deg / 7.5)
        return (s + min(k, 3) * 3) % 12

    elif code == "D7":
        # Saptamsha (30/7°): Odd from same, Even from 7th
        k = int(deg / (30.0 / 7.0))
        start = s if is_odd else (s + 6) % 12
        return (start + min(k, 6)) % 12

    elif code == "D9":
        # Navamsha (3°20'): Fire->Aries(0), Earth->Capricorn(9), Air->Libra(6), Water->Cancer(3)
        k = int(deg / (30.0 / 9.0))
        elem = s % 4
        starts = [0, 9, 6, 3]  # Fire, Earth, Air, Water
        return (starts[elem] + min(k, 8)) % 12

    elif code == "D10":
        # Dashamsha (3°): Odd from same, Even from 9th
        k = int(deg / 3.0)
        start = s if is_odd else (s + 8) % 12
        return (start + min(k, 9)) % 12

    elif code == "D12":
        # Dwadasamsha (2°30'): Starts from same sign
        k = int(deg / 2.5)
        return (s + min(k, 11)) % 12

    elif code == "D16":
        # Shodashamsha (1°52'30"): Movable->Aries(0), Fixed->Leo(4), Dual->Sagittarius(8)
        k = int(deg / (30.0 / 16.0))
        modality = s % 3  # 0=movable, 1=fixed, 2=dual
        starts = [0, 4, 8]
        return (starts[modality] + min(k, 15)) % 12

    elif code == "D20":
        # Vimshamsha (1°30'): Movable->Aries(0), Fixed->Sagittarius(8), Dual->Leo(4)
        k = int(deg / 1.5)
        modality = s % 3
        starts = [0, 8, 4]
        return (starts[modality] + min(k, 19)) % 12

    elif code == "D24":
        # Chaturvimshamsha (1°15'): Odd->Leo(4), Even->Cancer(3)
        k = int(deg / 1.25)
        start = 4 if is_odd else 3
        return (start + min(k, 23)) % 12

    elif code == "D27":
        # Saptavimshamsha (30/27°): Fire->Aries(0), Earth->Cancer(3), Air->Libra(6), Water->Cap(9)
        k = int(deg / (30.0 / 27.0))
        elem = s % 4
        starts = [0, 3, 6, 9]
        return (starts[elem] + min(k, 26)) % 12

    elif code == "D30":
        # Trimshamsha: Unequal division
        if is_odd:
            if deg < 5.0: return 0    # Mars (Aries)
            elif deg < 10.0: return 10 # Saturn (Aquarius)
            elif deg < 18.0: return 8  # Jupiter (Sagittarius)
            elif deg < 25.0: return 2  # Mercury (Gemini)
            else: return 6            # Venus (Libra)
        else:
            if deg < 5.0: return 1    # Venus (Taurus)
            elif deg < 12.0: return 5  # Mercury (Virgo)
            elif deg < 20.0: return 11 # Jupiter (Pisces)
            elif deg < 25.0: return 9  # Saturn (Capricorn)
            else: return 7            # Mars (Scorpio)

    elif code == "D40":
        # Khavedamsha (0°45'): Odd->Aries(0), Even->Libra(6)
        k = int(deg / 0.75)
        start = 0 if is_odd else 6
        return (start + min(k, 39)) % 12

    elif code == "D45":
        # Akshavedamsha (0°40'): Movable->Aries(0), Fixed->Leo(4), Dual->Sagittarius(8)
        k = int(deg / (30.0 / 45.0))
        modality = s % 3
        starts = [0, 4, 8]
        return (starts[modality] + min(k, 44)) % 12

    elif code == "D60":
        # Shashtiamsha (0°30'): Starts from same sign
        k = int(deg / 0.5)
        return (s + min(k, 59)) % 12

    return s


def compute_all_vargas(ascendant: dict, planets: dict) -> dict:
    """
    Computes all 16 divisional charts for Ascendant and all Planets.
    Returns structured vargas dictionary with houses, signs, and planetary placements.
    """
    result = {}
    bodies = ["Ascendant"] + list(planets.keys())

    for varga_code, (title, desc) in VARGA_NAMES.items():
        varga_chart = {
            "code": varga_code,
            "title": title,
            "description": desc,
            "houses": {h: {"sign_index": 0, "sign": "", "planets": []} for h in range(1, 13)},
            "placements": {}
        }

        # Calculate Ascendant for this varga
        asc_lon = ascendant["longitude"]
        asc_v_sign = calc_varga_sign(asc_lon, varga_code)

        varga_chart["ascendant_sign_index"] = asc_v_sign
        varga_chart["ascendant_sign"] = ZODIAC_SIGNS[asc_v_sign]

        # Set house signs (House 1 = Ascendant sign)
        for h in range(1, 13):
            sign_i = (asc_v_sign + (h - 1)) % 12
            varga_chart["houses"][h]["sign_index"] = sign_i
            varga_chart["houses"][h]["sign"] = ZODIAC_SIGNS[sign_i]

        # Place Ascendant
        varga_chart["placements"]["Ascendant"] = {
            "sign_index": asc_v_sign,
            "sign": ZODIAC_SIGNS[asc_v_sign],
            "house": 1
        }

        # Place Planets
        for p_name, p_data in planets.items():
            p_lon = p_data["longitude"]
            p_v_sign = calc_varga_sign(p_lon, varga_code)
            p_house = ((p_v_sign - asc_v_sign) % 12) + 1

            varga_chart["placements"][p_name] = {
                "sign_index": p_v_sign,
                "sign": ZODIAC_SIGNS[p_v_sign],
                "house": p_house,
                "is_retrograde": p_data.get("is_retrograde", False),
                "is_combust": p_data.get("is_combust", False)
            }
            varga_chart["houses"][p_house]["planets"].append(p_name)

        result[varga_code] = varga_chart

    return result
