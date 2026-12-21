"""
Vedic Doshas and Yogas evaluation engine.
Analyzes Mangal Dosha (with Parashari cancellations), Sade Sati (with real-time Saturn transits),
Kaal Sarp Dosha (12 types), Pancha Mahapurusha Yogas, Gaja Kesari, Budhaditya,
Vipreet Raj Yogas, Dhana Yogas, and Kemadruma Yoga.
"""

from datetime import datetime
from tools.nirayana_vectors import reference_sky as sky
from .ephemeris import ZODIAC_LORDS, ZODIAC_SIGNS

KAAL_SARP_TYPES = {
    1: ("Anant Kaal Sarp", "Rahu is in the 1st house and Ketu in the 7th. This pattern is read through the balance between personal identity and partnership."),
    2: ("Kulik Kaal Sarp", "Rahu is in the 2nd house and Ketu in the 8th. Family, speech and the distinction between personal and shared resources frame this reading."),
    3: ("Vasuki Kaal Sarp", "Rahu is in the 3rd house and Ketu in the 9th. Siblings, initiative and exploration frame this reading, alongside questions about inherited beliefs and wider learning."),
    4: ("Shankhpal Kaal Sarp", "Rahu is in the 4th house and Ketu in the 10th. Home, family and belonging frame this reading, alongside work and public responsibilities."),
    5: ("Padma Kaal Sarp", "Rahu is in the 5th house and Ketu in the 11th. The reading connects personal creativity and learning with children, friendships and collective aspirations."),
    6: ("Mahapadma Kaal Sarp", "Rahu is in the 6th house and Ketu in the 12th. Daily effort and responsibilities frame this reading, alongside solitude and connections with distant places."),
    7: ("Takshak Kaal Sarp", "Rahu is in the 7th house and Ketu in the 1st. This pattern is read through personal and business partnerships, alongside questions about individual identity."),
    8: ("Karkotak Kaal Sarp", "Rahu is in the 8th house and Ketu in the 2nd. Change and shared resources frame this reading, alongside questions about what feels familiar or dependable."),
    9: ("Shankhachur Kaal Sarp", "Rahu is in the 9th house and Ketu in the 3rd. This pattern brings broader learning and beliefs into conversation with everyday inquiry and initiative."),
    10: ("Ghatak Kaal Sarp", "Rahu is in the 10th house and Ketu in the 4th. The reading turns towards public roles and work, alongside the private foundations of home."),
    11: ("Vishdhar Kaal Sarp", "Rahu is in the 11th house and Ketu in the 5th. Friendships, resources and shared aspirations frame this reading, alongside personal interests and creative expression."),
    12: ("Sheshnag Kaal Sarp", "Rahu is in the 12th house and Ketu in the 6th. Expenditure, reflection and distant places frame this reading, alongside the practical demands of daily life.")
}


def check_mangal_dosha(planets: dict, ascendant_sign: int) -> dict:
    """
    Evaluates Kuja / Mangal Dosha from Lagna, Moon, and Venus with classical cancellation rules.
    """
    mars = planets.get("Mars", {})
    moon = planets.get("Moon", {})
    venus = planets.get("Venus", {})
    jupiter = planets.get("Jupiter", {})

    mars_sign = mars.get("sign_index", 0)
    moon_sign = moon.get("sign_index", 0)
    venus_sign = venus.get("sign_index", 0)

    # Houses of Mars from Lagna, Moon, and Venus
    h_lagna = ((mars_sign - ascendant_sign) % 12) + 1
    h_moon = ((mars_sign - moon_sign) % 12) + 1
    h_venus = ((mars_sign - venus_sign) % 12) + 1

    dosha_houses = [1, 2, 4, 7, 8, 12]

    in_lagna = h_lagna in dosha_houses
    in_moon = h_moon in dosha_houses
    in_venus = h_venus in dosha_houses

    has_dosha = in_lagna or in_moon or in_venus

    # Cancellations / Exceptions
    cancellations = []

    # 1. Mars in own or exalted sign
    if mars_sign in [0, 7]:  # Aries or Scorpio
        cancellations.append("Mars is in its own sign, Aries or Scorpio. This meets a traditional mitigating rule for Kuja Dosha.")
    elif mars_sign == 9:     # Capricorn
        cancellations.append("Mars is exalted in Capricorn. This meets a traditional mitigating rule for Kuja Dosha.")

    # 2. House-specific cancellations
    if h_lagna == 1 and mars_sign == 0:
        cancellations.append("Mars in the 1st house in Aries forms Ruchaka Yoga and meets a traditional cancellation rule for Kuja Dosha.")
    if h_lagna == 4 and mars_sign in [0, 7]:
        cancellations.append("Mars in the 4th house in its own sign meets a traditional cancellation rule for Kuja Dosha.")
    if h_lagna == 7 and mars_sign in [9, 11]:
        cancellations.append("Mars in the 7th house in Capricorn or Pisces meets a traditional exception for Kuja Dosha.")
    if h_lagna == 8 and mars_sign in [8, 11]:
        cancellations.append("Mars in the 8th house in Sagittarius or Pisces meets a traditional cancellation rule for Kuja Dosha.")
    if h_lagna == 12 and mars_sign in [1, 6]:
        cancellations.append("Mars in the 12th house in Taurus or Libra meets a traditional cancellation rule for Kuja Dosha.")

    # 3. Beneficial aspects (Jupiter aspecting Mars or conjunct Mars)
    jup_sign = jupiter.get("sign_index", 0)
    jup_dist = (mars_sign - jup_sign) % 12
    if jup_dist in [0, 4, 6, 8]:  # Conjunction, 5th, 7th, 9th aspect
        cancellations.append("Jupiter joins or aspects Mars. This meets a traditional mitigating rule for Kuja Dosha.")

    # 4. Moon-Mars conjunction (Chandra Mangala)
    if mars_sign == moon_sign:
        cancellations.append("The Moon and Mars are conjunct, forming Chandra-Mangala Yoga. This meets a traditional mitigating rule for Kuja Dosha.")

    is_cancelled = len(cancellations) > 0

    if not has_dosha:
        severity = "None"
        summary = "This chart does not meet the Mangal Dosha placement rule."
    elif is_cancelled:
        severity = "Cancelled (Nivritti)"
        summary = "The Mangal Dosha placement rule is met, with a traditional cancellation rule also met."
    else:
        count = sum([in_lagna, in_moon, in_venus])
        severity = "High" if count >= 2 else "Moderate"
        summary = f"The active Mangal Dosha rule is met from {', '.join([k for k, v in [('Lagna', in_lagna), ('Moon', in_moon), ('Venus', in_venus)] if v])}."

    return {
        "has_dosha": has_dosha,
        "is_cancelled": is_cancelled,
        "severity": severity,
        "summary": summary,
        "details": {
            "from_lagna_house": h_lagna,
            "is_from_lagna": in_lagna,
            "from_moon_house": h_moon,
            "is_from_moon": in_moon,
            "from_venus_house": h_venus,
            "is_from_venus": in_venus
        },
        "cancellations": cancellations
    }


def check_sade_sati(natal_moon_sign: int, ref_date: datetime = None) -> dict:
    """
    Computes current Saturn transit relative to natal Moon sign to determine Sade Sati or Dhaiya.
    """
    if ref_date is None:
        ref_date = datetime.now()

    # Calculate current transit Saturn position
    sky.set_sid_mode(sky.SIDM_LAHIRI)
    jd_now = sky.julday(ref_date.year, ref_date.month, ref_date.day, 12.0)
    res, _ = sky.calc_ut(jd_now, sky.SATURN, sky.FLG_SIDEREAL | sky.FLG_SPEED)
    saturn_transit_lon = res[0] % 360.0
    saturn_transit_sign = int(saturn_transit_lon / 30.0)

    diff = (saturn_transit_sign - natal_moon_sign) % 12

    status = "Inactive"
    phase_name = "None"
    description = f"Transit Saturn is currently in {ZODIAC_SIGNS[saturn_transit_sign]}, which is the {diff + 1}th house from natal Moon ({ZODIAC_SIGNS[natal_moon_sign]})."

    if diff == 11:
        status = "Active"
        phase_name = "Rising Phase (1st Charan)"
        description = f"Saturn is transiting {ZODIAC_SIGNS[saturn_transit_sign]}, 12th from the natal Moon, beginning Sade Sati. The opening phase turns attention towards the quieter work of reflection, responsibility and considering what needs room in daily life."
    elif diff == 0:
        status = "Active"
        phase_name = "Peak Phase (2nd Charan)"
        description = f"Saturn is transiting {ZODIAC_SIGNS[saturn_transit_sign]}, the natal Moon sign, in the middle phase of Sade Sati. This phase is read through patience and emotional steadiness, with attention to the responsibilities held close to home."
    elif diff == 1:
        status = "Active"
        phase_name = "Setting Phase (3rd Charan)"
        description = f"Saturn is transiting {ZODIAC_SIGNS[saturn_transit_sign]}, 2nd from the natal Moon, in the concluding phase of Sade Sati. The reading turns towards family and material responsibilities: what is shared, what is kept and what needs tending."
    elif diff == 3:
        status = "Active"
        phase_name = "Kantaka Shani (Small Panoti / 4th Dhaiya)"
        description = f"Saturn is transiting {ZODIAC_SIGNS[saturn_transit_sign]}, 4th from the natal Moon, a Dhaiya transit. Home and work responsibilities come into the reading, with attention to the foundations and familiar structures of daily life."
    elif diff == 7:
        status = "Active"
        phase_name = "Ashtama Shani (8th Dhaiya)"
        description = f"Saturn is transiting {ZODIAC_SIGNS[saturn_transit_sign]}, 8th from the natal Moon, a Dhaiya transit. The reading centres on uncertainty and adjustment, with patience as a theme when a clear picture takes time to emerge."

    return {
        "status": status,
        "phase": phase_name,
        "description": description,
        "transit_saturn_sign": ZODIAC_SIGNS[saturn_transit_sign],
        "transit_saturn_sign_idx": saturn_transit_sign,
        "natal_moon_sign": ZODIAC_SIGNS[natal_moon_sign],
        "relative_house": diff + 1
    }


def check_kaal_sarp_dosha(planets: dict, ascendant_sign: int) -> dict:
    """
    Evaluates Kaal Sarp Dosha (all 7 planets enclosed between Rahu and Ketu).
    """
    rahu_lon = planets["Rahu"]["longitude"]
    ketu_lon = planets["Ketu"]["longitude"]
    rahu_house = planets["Rahu"]["house"]

    # 7 classical planets
    check_planets = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]

    side_1_count = 0  # From Rahu forward to Ketu
    side_2_count = 0  # From Ketu forward to Rahu

    arc_rahu_to_ketu = (ketu_lon - rahu_lon) % 360.0

    for p in check_planets:
        p_lon = planets[p]["longitude"]
        dist_from_rahu = (p_lon - rahu_lon) % 360.0
        if dist_from_rahu <= arc_rahu_to_ketu:
            side_1_count += 1
        else:
            side_2_count += 1

    has_dosha = False
    is_partial = False
    dosha_type = "None"
    description = "This chart has no Kaal Sarp pattern: the seven classical planets fall on both sides of the Rahu–Ketu axis."

    if side_1_count == 7 or side_2_count == 7:
        has_dosha = True
        type_name, type_desc = KAAL_SARP_TYPES.get(rahu_house, ("Kaal Sarp Yoga", ""))
        dosha_type = f"{type_name} (Complete)"
        direction = "Udit (Ascending)" if side_1_count == 7 else "Anudit (Descending)"
        description = f"{type_name} ({direction}): All seven classical planets lie on one side of the Rahu–Ketu axis. {type_desc}"
    elif side_1_count == 6 or side_2_count == 6:
        is_partial = True
        type_name, _ = KAAL_SARP_TYPES.get(rahu_house, ("Kaal Sarp Yoga", ""))
        dosha_type = f"Partial {type_name} (Anshik)"
        description = f"Six classical planets lie on one side of the Rahu–Ketu axis and one lies outside it. Tradition counts this as a partial Kaal Sarp pattern."

    return {
        "has_dosha": has_dosha,
        "is_partial": is_partial,
        "type": dosha_type,
        "rahu_house": rahu_house,
        "description": description
    }


def _ordinal(n: int) -> str:
    return f"{n}{'th' if 11 <= n % 100 <= 13 else {1: 'st', 2: 'nd', 3: 'rd'}.get(n % 10, 'th')}"


def _the(p: str) -> str:
    """"the Sun" and "the Moon"; other planets by name."""
    return f"the {p}" if p in ("Sun", "Moon") else p


def evaluate_yogas(planets: dict, ascendant_sign: int) -> list:
    """
    Evaluates major Parashari Yogas (Pancha Mahapurusha, Gaja Kesari,
    Budhaditya, Chandra-Mangala, Vipreet Raj, Kemadruma, Dhana Yoga).
    Ported to ios/AstralKit YogasDoshas.swift; keep the wording identical.
    """
    yogas = []
    kendra = [1, 4, 7, 10]

    # 1. Pancha Mahapurusha: the planet in a kendra, in its own or exaltation sign.
    mahapurusha = [
        ("Ruchaka Yoga (Pancha Mahapurusha)", "Mars", [0, 7, 9],
         "Ruchaka Yoga: tradition reads it as a strong drive to lead and to meet a challenge directly."),
        ("Bhadra Yoga (Pancha Mahapurusha)", "Mercury", [2, 5],
         "Bhadra Yoga: tradition reads it as a quick, practical mind that learns fast and explains well."),
        ("Hamsa Yoga (Pancha Mahapurusha)", "Jupiter", [3, 8, 11],
         "Hamsa Yoga: tradition reads it as a teacher's temperament, generous with what it knows and guided by principle."),
        ("Malavya Yoga (Pancha Mahapurusha)", "Venus", [1, 6, 11],
         "Malavya Yoga: tradition reads it as a keen eye for beauty and a gift for putting people at ease."),
        ("Sasa Yoga (Pancha Mahapurusha)", "Saturn", [6, 9, 10],
         "Sasa Yoga: tradition reads it as staying power, the person who organises the work and sees it through."),
    ]
    for name, planet, signs, text in mahapurusha:
        pl = planets[planet]
        if pl["house"] in kendra and pl["sign_index"] in signs:
            kind = "its sign of exaltation" if pl.get("dignity", "").lower().startswith("exalted") else "a sign it rules"
            yogas.append({
                "name": name, "category": "Pancha Mahapurusha", "planet": planet, "nature": "Auspicious",
                "description": f"{planet} in {pl['sign']}, {kind}, sits in your {_ordinal(pl['house'])} house, an angle, forming {text}"
            })

    # 2. Gaja Kesari: Jupiter in a kendra from the Moon.
    moon_s = planets["Moon"]["sign_index"]
    jup_from_moon = ((planets["Jupiter"]["sign_index"] - moon_s) % 12) + 1
    if jup_from_moon in kendra:
        where = "Jupiter shares the Moon's sign" if jup_from_moon == 1 else f"Jupiter sits {_ordinal(jup_from_moon)} from the Moon, an angle from it"
        yogas.append({
            "name": "Gaja Kesari Yoga", "category": "Auspicious Yoga", "planet": "Jupiter & Moon",
            "nature": "Highly Auspicious",
            "description": f"{where}, forming Gaja Kesari Yoga: tradition links it with sound judgement and a good name."
        })

    # 3. Budhaditya: the Sun and Mercury in one sign.
    sun_s = planets["Sun"]["sign_index"]
    if sun_s == planets["Mercury"]["sign_index"]:
        note = ("; Mercury is combust, so close to the Sun that tradition counts the yoga weaker"
                if planets["Mercury"].get("is_combust", False)
                else "; Mercury is far enough from the Sun not to be combust")
        yogas.append({
            "name": "Budhaditya Yoga", "category": "Intellectual Yoga", "planet": "Sun & Mercury",
            "nature": "Auspicious",
            "description": f"The Sun and Mercury share {ZODIAC_SIGNS[sun_s]}, forming Budhaditya Yoga: tradition links it with a sharp, articulate mind{note}."
        })

    # 4. Chandra-Mangala: the Moon and Mars in one sign.
    if moon_s == planets["Mars"]["sign_index"]:
        yogas.append({
            "name": "Chandra-Mangala Yoga", "category": "Dhana / Wealth Yoga", "planet": "Moon & Mars",
            "nature": "Auspicious",
            "description": f"The Moon and Mars share {ZODIAC_SIGNS[moon_s]}, forming Chandra-Mangala Yoga: tradition links it with acting quickly on feelings and a practical head for money."
        })

    # 5. Vipreet Raj Yogas: lords of 6, 8 and 12 in 6, 8 or 12.
    dusthana = [6, 8, 12]
    lord_6 = ZODIAC_LORDS[(ascendant_sign + 5) % 12]
    lord_8 = ZODIAC_LORDS[(ascendant_sign + 7) % 12]
    lord_12 = ZODIAC_LORDS[(ascendant_sign + 11) % 12]
    vipreet = [
        ("Harsha Yoga (Vipreet Raj Yoga)", 6, lord_6, "Harsha Yoga: tradition reads it as resilience, doing well under competition and strain."),
        ("Sarala Yoga (Vipreet Raj Yoga)", 8, lord_8, "Sarala Yoga: tradition reads it as steadiness through upheaval and a knack for recovering."),
        ("Vimala Yoga (Vipreet Raj Yoga)", 12, lord_12, "Vimala Yoga: tradition reads it as care with money and contentment with little."),
    ]
    for name, n, lord, text in vipreet:
        h = planets[lord]["house"]
        if h in dusthana:
            yogas.append({
                "name": name, "category": "Vipreet Raj Yoga", "planet": lord, "nature": "Protective",
                "description": f"Your {_ordinal(n)} lord, {_the(lord)}, sits in your {_ordinal(h)} house, forming {text}"
            })

    # 6. Kemadruma Yoga: no planet (other than the Sun and the nodes) either side of the Moon.
    # A planet in a kendra prevents it, and then there is nothing to report: a yoga that never
    # formed can't be "cancelled" (the maintainer's astrologer, 2026-10-05).
    adj_signs = [(moon_s + 1) % 12, (moon_s - 1) % 12]
    has_adj_planet = any(planets[p]["sign_index"] in adj_signs for p in ["Mars", "Mercury", "Jupiter", "Venus", "Saturn"])
    in_kendra = any(planets[p]["house"] in kendra for p in ["Mars", "Mercury", "Jupiter", "Venus"])
    if not has_adj_planet and not in_kendra:
        yogas.append({
            "name": "Kemadruma Yoga", "category": "Challenging Formation", "planet": "Moon",
            "nature": "Inauspicious",
            "description": "No planet sits in the signs either side of the Moon, and none in an angle, so Kemadruma Yoga forms: tradition reads it as stretches of feeling unsupported, and of learning to stand alone."
        })

    # 7. Dhana Yoga from the 2nd and 11th lords (BPHS): both in wealth houses (1, 2, 5, 9, 11), or
    # the two joined in one sign. When one planet rules both houses it cannot join itself, so only
    # its house counts (FB-07 C2).
    lord_2 = ZODIAC_LORDS[(ascendant_sign + 1) % 12]
    lord_11 = ZODIAC_LORDS[(ascendant_sign + 10) % 12]
    wealth = [1, 2, 5, 9, 11]
    reading = "forming a Dhana Yoga: tradition counts it among the combinations for wealth, with money and gains as a recurring theme."
    p2, p11 = planets[lord_2], planets[lord_11]
    if lord_2 == lord_11:
        if p2["house"] in wealth:
            who = _the(lord_2)
            yogas.append({
                "name": "Dhana Yoga", "category": "Wealth Yoga", "planet": lord_2, "nature": "Highly Auspicious",
                "description": f"{who[0].upper() + who[1:]} rules both your 2nd and 11th houses and sits in your {_ordinal(p2['house'])}, a house of wealth, {reading}"
            })
    elif p2["sign_index"] == p11["sign_index"]:
        yogas.append({
            "name": "Dhana Yoga", "category": "Wealth Yoga", "planet": f"{lord_2} & {lord_11}", "nature": "Highly Auspicious",
            "description": f"Your 2nd lord, {_the(lord_2)}, and 11th lord, {_the(lord_11)}, share {p2['sign']}, {reading}"
        })
    elif p2["house"] in wealth and p11["house"] in wealth:
        yogas.append({
            "name": "Dhana Yoga", "category": "Wealth Yoga", "planet": f"{lord_2} & {lord_11}", "nature": "Highly Auspicious",
            "description": f"Your 2nd lord, {_the(lord_2)}, sits in your {_ordinal(p2['house'])} house and your 11th lord, {_the(lord_11)}, in your {_ordinal(p11['house'])}, both houses of wealth, {reading}"
        })

    return yogas
