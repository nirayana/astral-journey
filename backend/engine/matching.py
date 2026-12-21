"""
Ashtakoot Guna Milan (36-Point Vedic Compatibility) calculation engine.
Calculates Varna (1), Vashya (2), Tara (3), Yoni (4),
Graha Maitri (5), Gana (6), Bhakoot (7), and Nadi (8),
including Dosha cancellations and combined Manglik evaluation.
"""

from .ephemeris import ZODIAC_LORDS, NATURAL_FRIENDSHIP, NAKSHATRAS
from .panchang import (
    NAKSHATRA_GANA, NAKSHATRA_YONI, NAKSHATRA_NADI,
    SIGN_VARNA, SIGN_VASHYA
)

# Yoni Animals: 0=Horse, 1=Elephant, 2=Sheep, 3=Serpent, 4=Dog, 5=Cat, 6=Rat,
# 7=Cow, 8=Buffalo, 9=Tiger, 10=Deer, 11=Monkey, 12=Mongoose, 13=Lion
NAKSHATRA_YONI_INDEX = [
    0, 1, 2, 3, 3, 4, 5, 2, 5, 6,
    6, 7, 8, 9, 8, 9, 10, 10, 4, 11,
    12, 11, 13, 0, 13, 7, 1
]

# Sworn Enemy Yoni Pairs
YONI_ENEMIES = {
    (0, 8), (8, 0),    # Horse - Buffalo
    (1, 13), (13, 1),  # Elephant - Lion
    (2, 11), (11, 2),  # Sheep - Monkey
    (3, 12), (12, 3),  # Serpent - Mongoose
    (4, 10), (10, 4),  # Dog - Deer
    (5, 6), (6, 5),    # Cat - Rat
    (7, 9), (9, 7)     # Cow - Tiger
}


def calc_varna(b_sign: int, g_sign: int) -> dict:
    """Varna Koot (Max 1 point)."""
    varna_ranks = {"Brahmin": 4, "Kshatriya": 3, "Vaishya": 2, "Shudra": 1}
    b_v = SIGN_VARNA[b_sign]
    g_v = SIGN_VARNA[g_sign]

    b_rank = varna_ranks[b_v]
    g_rank = varna_ranks[g_v]

    score = 1.0 if b_rank >= g_rank else 0.0
    desc = f"Boy ({b_v}) >= Girl ({g_v}): Meets the traditional Varna scoring rule." if score == 1.0 else f"Girl ({g_v}) is higher in Varna than Boy ({b_v})."
    return {"name": "Varna", "max_points": 1, "obtained": score, "boy": b_v, "girl": g_v, "desc": desc}


def calc_vashya(b_sign: int, g_sign: int) -> dict:
    """Vashya Koot (Max 2 points)."""
    b_vashya = SIGN_VASHYA[b_sign]
    g_vashya = SIGN_VASHYA[g_sign]

    if b_vashya == g_vashya:
        score = 2.0
    elif (b_vashya, g_vashya) in [("Dvipada (Human)", "Chatushpada (Quadruped)"), ("Dvipada (Human)", "Jalachara (Watery)")]:
        score = 1.0
    elif b_vashya == "Vanachara (Wild/Lion)" and g_vashya != "Vanachara (Wild/Lion)":
        score = 0.5
    else:
        score = 0.5

    desc = f"Traditional Vashya category score: {score}/2 points."
    return {"name": "Vashya", "max_points": 2, "obtained": score, "boy": b_vashya, "girl": g_vashya, "desc": desc}


def calc_tara(b_nak: int, g_nak: int) -> dict:
    """Tara / Dina Koot (Max 3 points)."""
    # Count from Girl to Boy
    diff_g_to_b = ((b_nak - g_nak) % 27) + 1
    tara_b = diff_g_to_b % 9
    b_inauspicious = tara_b in [3, 5, 7]

    # Count from Boy to Girl
    diff_b_to_g = ((g_nak - b_nak) % 27) + 1
    tara_g = diff_b_to_g % 9
    g_inauspicious = tara_g in [3, 5, 7]

    if not b_inauspicious and not g_inauspicious:
        score = 3.0
    elif not b_inauspicious or not g_inauspicious:
        score = 1.5
    else:
        score = 0.0

    desc = f"Traditional Tara count score: {score}/3 points."
    return {"name": "Tara (Dina)", "max_points": 3, "obtained": score, "desc": desc}


def calc_yoni(b_nak: int, g_nak: int) -> dict:
    """Yoni Koot (Max 4 points)."""
    b_yoni = NAKSHATRA_YONI_INDEX[b_nak]
    g_yoni = NAKSHATRA_YONI_INDEX[g_nak]
    b_yoni_name = NAKSHATRA_YONI[b_nak]
    g_yoni_name = NAKSHATRA_YONI[g_nak]

    if b_yoni == g_yoni:
        score = 4.0
        desc = "The Yoni categories match, receiving the full score under this traditional rule."
    elif (b_yoni, g_yoni) in YONI_ENEMIES:
        score = 0.0
        desc = "The Yoni categories form a traditional opposing pair, receiving no points under this rule."
    else:
        score = 2.0
        desc = "The Yoni categories form a neutral or friendly pair under this traditional rule."

    return {"name": "Yoni", "max_points": 4, "obtained": score, "boy": b_yoni_name, "girl": g_yoni_name, "desc": desc}


def calc_graha_maitri(b_sign: int, g_sign: int) -> dict:
    """Graha Maitri Koot (Max 5 points)."""
    lord_b = ZODIAC_LORDS[b_sign]
    lord_g = ZODIAC_LORDS[g_sign]

    if lord_b == lord_g:
        score = 5.0
    else:
        rel_b_to_g = NATURAL_FRIENDSHIP.get(lord_b, {}).get(lord_g, 0)
        rel_g_to_b = NATURAL_FRIENDSHIP.get(lord_g, {}).get(lord_b, 0)

        sum_rel = rel_b_to_g + rel_g_to_b
        if sum_rel == 2:
            score = 5.0  # Mutual friends
        elif sum_rel == 1:
            score = 4.0  # One friend, one neutral
        elif sum_rel == 0:
            score = 3.0  # Mutual neutral or one friend, one enemy
        elif sum_rel == -1:
            score = 1.0  # One neutral, one enemy
        else:
            score = 0.0  # Mutual enemies

    desc = f"Traditional relationship score between Moon sign lords ({lord_b} & {lord_g}): {score}/5 points."
    return {"name": "Graha Maitri", "max_points": 5, "obtained": score, "boy_lord": lord_b, "girl_lord": lord_g, "desc": desc}


def calc_gana(b_nak: int, g_nak: int) -> dict:
    """Gana Koot (Max 6 points)."""
    b_gana = NAKSHATRA_GANA[b_nak]
    g_gana = NAKSHATRA_GANA[g_nak]

    if b_gana == g_gana:
        score = 6.0
    elif (b_gana == "Deva" and g_gana == "Manushya") or (b_gana == "Manushya" and g_gana == "Deva"):
        score = 5.0
    elif (b_gana == "Rakshasa" and g_gana == "Deva") or (b_gana == "Deva" and g_gana == "Rakshasa"):
        score = 1.0
    else:
        score = 0.0

    desc = f"Traditional Gana category score ({b_gana} & {g_gana}): {score}/6 points."
    return {"name": "Gana", "max_points": 6, "obtained": score, "boy": b_gana, "girl": g_gana, "desc": desc}


def calc_bhakoot(b_sign: int, g_sign: int) -> dict:
    """Bhakoot Koot (Max 7 points)."""
    diff_b_to_g = ((g_sign - b_sign) % 12) + 1
    diff_g_to_b = ((b_sign - g_sign) % 12) + 1

    pair = tuple(sorted([diff_b_to_g, diff_g_to_b]))

    lord_b = ZODIAC_LORDS[b_sign]
    lord_g = ZODIAC_LORDS[g_sign]
    same_lord = (lord_b == lord_g)

    # Inauspicious pairs: 2/12 (Dwidwadasha), 6/8 (Shadashtaka), 9/5 (Navapanchama)
    if pair in [(2, 12), (6, 8), (5, 9)]:
        if same_lord:
            score = 7.0
            desc = f"Bhakoot Dosha ({pair[0]}/{pair[1]}): the shared Moon sign lord, {lord_b}, meets a traditional cancellation rule."
        else:
            score = 0.0
            desc = f"Bhakoot Dosha ({pair[0]}/{pair[1]}): this sign relationship meets the traditional dosha rule."
    else:
        score = 7.0
        desc = f"Bhakoot relationship ({pair[0]}/{pair[1]}): this sign relationship receives the full score under the traditional rule."

    return {"name": "Bhakoot", "max_points": 7, "obtained": score, "desc": desc}


def calc_nadi(b_nak: int, g_nak: int, b_sign: int, g_sign: int) -> dict:
    """Nadi Koot (Max 8 points)."""
    b_nadi = NAKSHATRA_NADI[b_nak]
    g_nadi = NAKSHATRA_NADI[g_nak]

    if b_nadi != g_nadi:
        score = 8.0
        desc = f"The Nadi categories differ ({b_nadi} & {g_nadi}), receiving the full score under this traditional rule."
    else:
        # Check Nadi Dosha cancellations
        lord_b = ZODIAC_LORDS[b_sign]
        lord_g = ZODIAC_LORDS[g_sign]

        if b_sign == g_sign and b_nak != g_nak:
            score = 8.0
            desc = "The Moon signs match and the nakshatras differ. This meets a traditional cancellation rule for Nadi Dosha."
        elif b_nak == g_nak:
            score = 0.0
            desc = f"Nadi Dosha ({b_nadi}): The nakshatra and Nadi categories match under this traditional rule."
        elif lord_b == lord_g:
            score = 8.0
            desc = "The Moon signs share a planetary lord. This meets a traditional cancellation rule for Nadi Dosha."
        else:
            score = 0.0
            desc = f"Nadi Dosha ({b_nadi}): The Nadi categories match under this traditional rule."

    return {"name": "Nadi", "max_points": 8, "obtained": score, "boy": b_nadi, "girl": g_nadi, "desc": desc}


def compute_guna_milan(boy_chart: dict, girl_chart: dict) -> dict:
    """
    Computes complete Ashtakoot 36-point Guna Milan between two charts.
    """
    b_moon = boy_chart["planets"]["Moon"]
    g_moon = girl_chart["planets"]["Moon"]

    b_sign = b_moon["sign_index"]
    g_sign = g_moon["sign_index"]

    b_nak = b_moon["nakshatra_index"]
    g_nak = g_moon["nakshatra_index"]

    koots = [
        calc_varna(b_sign, g_sign),
        calc_vashya(b_sign, g_sign),
        calc_tara(b_nak, g_nak),
        calc_yoni(b_nak, g_nak),
        calc_graha_maitri(b_sign, g_sign),
        calc_gana(b_nak, g_nak),
        calc_bhakoot(b_sign, g_sign),
        calc_nadi(b_nak, g_nak, b_sign, g_sign)
    ]

    total_score = sum(k["obtained"] for k in koots)

    if total_score >= 28:
        verdict = "Uttam (Excellent Match)"
        recommendation = "In the highest traditional Guna Milan band, 28 points or more. The score reads only the two Moons; the rest of the two charts adds detail to the picture."
    elif total_score >= 18:
        verdict = "Madhyam (Good / Acceptable Match)"
        recommendation = "At or above the traditional 18-point threshold. Guna Milan reads only the two Moons; the rest of the two charts tells more."
    else:
        verdict = "Ashubh (Low Compatibility)"
        recommendation = "Below the traditional 18-point threshold. Guna Milan reads only the two Moons; the other chart findings add context that this score cannot hold."

    # Relationship Dynamics Narrative
    dynamics = []
    
    # Emotional Alignment (Moon)
    if b_moon["sign"] == g_moon["sign"]:
        dynamics.append({"title": "Emotional Resonance (Moon)", "body": "The two Moons share a sign, suggesting some familiar emotional rhythms. You may recognise a response in each other, while still finding that similar feelings take different forms in two lives."})
    elif b_moon["sign"] in ["Cancer", "Scorpio", "Pisces"] and g_moon["sign"] in ["Cancer", "Scorpio", "Pisces"]:
        dynamics.append({"title": "Emotional Depth (Moon)", "body": "Both Moons are in water signs, where feeling often colours the whole conversation. Emotional receptivity is a shared theme in this reading, though each person may need a different amount of closeness or quiet."})
    else:
        dynamics.append({"title": "Emotional Growth (Moon)", "body": "The Moons are in different signs, suggesting different emotional rhythms. What one person voices quickly, the other may hold or consider differently; the sign contrast offers a starting point for noticing those differences."})
        
    # Communication (Mercury)
    b_merc = boy_chart["planets"].get("Mercury", {}).get("sign", "Aries")
    g_merc = girl_chart["planets"].get("Mercury", {}).get("sign", "Aries")
    if b_merc == g_merc:
        dynamics.append({"title": "Mental Synergy (Mercury)", "body": "Mercury shares a sign in both charts, suggesting familiar routes through a conversation. You may recognise how the other approaches a question, while shared habits of thought can still lead to different conclusions."})
    else:
        dynamics.append({"title": "Mental Complement (Mercury)", "body": "Mercury is in different signs, suggesting different routes through a conversation. One person's preferred way of asking or explaining may take time for the other to recognise, leaving room for more than one perspective."})

    return {
        "total_score": round(total_score, 1),
        "max_score": 36,
        "percentage": round((total_score / 36.0) * 100, 1),
        "verdict": verdict,
        "recommendation": recommendation,
        "koots": koots,
        "dynamics": dynamics,
        "boy_summary": {
            "moon_sign": b_moon["sign"],
            "nakshatra": b_moon["nakshatra"],
            "pada": b_moon["pada"]
        },
        "girl_summary": {
            "moon_sign": g_moon["sign"],
            "nakshatra": g_moon["nakshatra"],
            "pada": g_moon["pada"]
        }
    }
