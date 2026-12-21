"""
Purushartha and Elemental Balance calculation engine.
Translates Ashtakavarga and planetary coordinates into:
1. Four Life Pillars (Dharma, Artha, Kama, Moksha) from SAV 337 points
2. Elemental Geometry (Fire, Earth, Air, Water) & Modalities (Cardinal, Fixed, Dual)
3. Ayurvedic Guna distribution (Sattva, Rajas, Tamas)
4. Jaimini Karakas (Atmakaraka - Soul Planet, Amatyakaraka - Mind/Counsel)
"""

SIGN_ELEMENTS = {
    0: "Fire", 1: "Earth", 2: "Air", 3: "Water",
    4: "Fire", 5: "Earth", 6: "Air", 7: "Water",
    8: "Fire", 9: "Earth", 10: "Air", 11: "Water"
}

SIGN_MODALITIES = {
    0: "Cardinal", 1: "Fixed", 2: "Dual", 3: "Cardinal",
    4: "Fixed", 5: "Dual", 6: "Cardinal", 7: "Fixed",
    8: "Dual", 9: "Cardinal", 10: "Fixed", 11: "Dual"
}

# Ayurvedic Guna associations for classical Grahas
GRAHA_GUNAS = {
    "Sun": "Sattva", "Moon": "Sattva", "Jupiter": "Sattva",
    "Mercury": "Rajas", "Venus": "Rajas",
    "Mars": "Tamas", "Saturn": "Tamas", "Rahu": "Tamas", "Ketu": "Tamas"
}

ATMAKARAKA_MEANINGS = {
    "Sun": "With the Sun as soul planet, honest self-expression sits at the centre. Leading and being recognised may matter more than you expect.",
    "Moon": "The Moon as soul planet puts feeling and belonging at the centre. You respond tenderly, and closeness matters as much as your own emotional space.",
    "Mars": "For Mars as soul planet, courage may look like a helping hand. You often favour direct action, with impatience sometimes accompanying the wish to help.",
    "Mercury": "Mercury as soul planet often follows a conversation's thread towards understanding. You may value careful words, sometimes explaining a feeling before letting it settle.",
    "Jupiter": "With Jupiter as soul planet, a good question often opens a wider room. You may enjoy sharing ideas, with conviction sometimes making reconsideration feel difficult.",
    "Venus": "Venus as soul planet often notices care in a small gesture. You may value affection and beauty, while keeping harmony can complicate saying what matters.",
    "Saturn": "For Saturn as soul planet, care often looks like work quietly repeated. You may value patience, with duty sometimes leaving little room for your own ease."
}


def compute_purusharthas(sav_by_house: list) -> dict:
    """
    Computes the 4 Life Pillars from Sarvashtakavarga 12-house distribution.
    Dharma: Houses 1, 5, 9
    Artha:  Houses 2, 6, 10
    Kama:   Houses 3, 7, 11
    Moksha: Houses 4, 8, 12
    Total points strictly equals 337.
    """
    # Create 1-indexed lookup
    house_pts = {h["house"]: h["points"] for h in sav_by_house}
    
    dharma_pts = house_pts.get(1, 28) + house_pts.get(5, 28) + house_pts.get(9, 28)
    artha_pts  = house_pts.get(2, 28) + house_pts.get(6, 28) + house_pts.get(10, 28)
    kama_pts   = house_pts.get(3, 28) + house_pts.get(7, 28) + house_pts.get(11, 28)
    moksha_pts = house_pts.get(4, 28) + house_pts.get(8, 28) + house_pts.get(12, 28)
    
    total = dharma_pts + artha_pts + kama_pts + moksha_pts
    ideal_pillar = 337 / 4.0  # 84.25 points
    
    def get_status(pts):
        diff = pts - ideal_pillar
        if diff >= 5: return "High Momentum", "More points here suggest a breeze at your back."
        if diff <= -5: return "Conscious Cultivation", "Fewer points suggest slower growth, with room for tending."
        return "Balanced Flow", "Near the midpoint, this reading suggests an even rhythm."

    d_st, d_desc = get_status(dharma_pts)
    a_st, a_desc = get_status(artha_pts)
    k_st, k_desc = get_status(kama_pts)
    m_st, m_desc = get_status(moksha_pts)

    pillars = {
        "dharma": {
            "name": "Dharma",
            "title": "Purpose, Vitality & Right Action",
            "houses": [1, 5, 9],
            "points": dharma_pts,
            "percentage": round((dharma_pts / total) * 100, 1),
            "status": d_st,
            "insight": d_desc
        },
        "artha": {
            "name": "Artha",
            "title": "Wealth, Career & Material Mastery",
            "houses": [2, 6, 10],
            "points": artha_pts,
            "percentage": round((artha_pts / total) * 100, 1),
            "status": a_st,
            "insight": a_desc
        },
        "kama": {
            "name": "Kama",
            "title": "Desire, Relational Harmony & Community",
            "houses": [3, 7, 11],
            "points": kama_pts,
            "percentage": round((kama_pts / total) * 100, 1),
            "status": k_st,
            "insight": k_desc
        },
        "moksha": {
            "name": "Moksha",
            "title": "Inner Sanctuary, Healing & Liberation",
            "houses": [4, 8, 12],
            "points": moksha_pts,
            "percentage": round((moksha_pts / total) * 100, 1),
            "status": m_st,
            "insight": m_desc
        },
        "total_points": total
    }
    return pillars


def compute_elemental_geometry(planets: dict, ascendant: dict) -> dict:
    """
    Computes Fire, Earth, Air, Water weights and Guna balance
    across the 9 Vedic Grahas + Ascendant.
    """
    elements = {"Fire": 0, "Earth": 0, "Air": 0, "Water": 0}
    modalities = {"Cardinal": 0, "Fixed": 0, "Dual": 0}
    gunas = {"Sattva": 0, "Rajas": 0, "Tamas": 0}
    
    # 1. Ascendant
    asc_sign_idx = ascendant.get("sign_index", 0)
    elements[SIGN_ELEMENTS[asc_sign_idx]] += 1
    modalities[SIGN_MODALITIES[asc_sign_idx]] += 1
    
    # 2. Grahas
    counted_planets = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"]
    for p in counted_planets:
        p_data = planets.get(p)
        if not p_data: continue
        s_idx = p_data.get("sign_index", 0)
        elements[SIGN_ELEMENTS[s_idx]] += 1
        modalities[SIGN_MODALITIES[s_idx]] += 1
        gunas[GRAHA_GUNAS[p]] += 1

    total_bodies = 10
    element_percentages = {k: round((v / total_bodies) * 100, 1) for k, v in elements.items()}
    modality_percentages = {k: round((v / total_bodies) * 100, 1) for k, v in modalities.items()}
    guna_percentages = {k: round((v / len(counted_planets)) * 100, 1) for k, v in gunas.items()}

    # Dominant element
    dominant_elem = max(elements, key=elements.get)
    element_insights = {
        "Fire": "Fire leads this balance, suggesting the spark of a beginning. You may favour initiative and possibility, sometimes moving before the details settle.",
        "Earth": "Earth leads this balance, suggesting a garden tended over time. You may favour practical work and patience, taking longer to welcome a change.",
        "Air": "Air leads this balance, where conversation may carry an idea further. You often favour curiosity and connection, with several perspectives asking for attention.",
        "Water": "Water leads this balance, suggesting sensitivity to a room's changing mood. You may favour empathy and reflection, with quiet space helping feelings become clearer."
    }

    return {
        "elements": elements,
        "element_percentages": element_percentages,
        "dominant_element": dominant_elem,
        "dominant_insight": element_insights[dominant_elem],
        "modalities": modalities,
        "modality_percentages": modality_percentages,
        "gunas": gunas,
        "guna_percentages": guna_percentages
    }


def compute_jaimini_atmakaraka(planets: dict) -> dict:
    """
    Computes Jaimini Atmakaraka (King of the Soul) -
    the planet with the highest longitudinal degree in its sign (0° to 30°).
    Uses the 7 classical planets (Sun through Saturn).
    """
    candidates = []
    classical = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]
    
    for p in classical:
        p_data = planets.get(p)
        if not p_data: continue
        deg = p_data.get("degree_in_sign", 0.0)
        candidates.append((deg, p, p_data))
        
    candidates.sort(key=lambda x: x[0], reverse=True)
    
    if not candidates:
        return {"planet": "Sun", "degree": 0.0, "sign": "Aries", "meaning": ""}
        
    ak_deg, ak_planet, ak_data = candidates[0]
    amk_deg, amk_planet, amk_data = candidates[1] if len(candidates) > 1 else candidates[0]
    
    return {
        "atmakaraka": {
            "planet": ak_planet,
            "degree_in_sign": round(ak_deg, 4),
            "dms": ak_data.get("dms", ""),
            "sign": ak_data.get("sign", ""),
            "nakshatra": ak_data.get("nakshatra", ""),
            "pada": ak_data.get("pada", 1),
            "meaning": ATMAKARAKA_MEANINGS.get(ak_planet, "A reading for this soul planet is unavailable.")
        },
        "amatyakaraka": {
            "planet": amk_planet,
            "degree_in_sign": round(amk_deg, 4),
            "dms": amk_data.get("dms", ""),
            "sign": amk_data.get("sign", ""),
            "nakshatra": amk_data.get("nakshatra", "")
        }
    }
