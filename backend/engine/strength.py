"""
Planetary strength index.
A transparent 0-100 composite for the seven classical grahas, built from
classical ingredients rather than a black box. Every component is reported
so a reader (or a chatbot via MCP) can see why a planet ranks where it does:

  Sign dignity (30)       exalted ... debilitated, from Panchadha Maitri
  House placement (15)    kendra / trikona strong, dusthana (6, 8, 12) weak
  Directional strength (15)  Dig Bala: distance from the planet's powerless point
  Ashtakavarga bindus (15)   the planet's own BAV points in its sign (0-8)
  Navamsha dignity (10)   exalted / own / vargottama in D9
  Motion & light (10)     retrograde vigour; the Moon's brightness (Paksha)
  Age state (5)           Baladi Avastha, Yuva strongest
  Combustion              -10 when too close to the Sun
This is not full Shadbala; it is a readable proxy for "strongest and weakest".
"""

from .ephemeris import EXALTATION_DEGREES, DEBILITATION_DEGREES, OWN_SIGNS

CLASSICAL = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]

WEIGHTS = {
    "dignity": 30, "house": 15, "direction": 15, "bindus": 15,
    "navamsha": 10, "motion": 10, "avastha": 5,
}
COMBUST_PENALTY = 10

DIGNITY_SCORES = [
    ("Exalted", 1.0), ("Moolatrikona", 0.85), ("Own Sign", 0.75),
    ("Great Friend", 0.65), ("Friend", 0.55), ("Neutral", 0.45),
    ("Great Enemy", 0.2), ("Enemy", 0.3), ("Debilitated", 0.05),
]

HOUSE_SCORES = {1: 1.0, 4: 1.0, 7: 1.0, 10: 1.0, 5: 0.85, 9: 0.85,
                2: 0.65, 11: 0.65, 3: 0.5, 6: 0.2, 8: 0.2, 12: 0.2}

AVASTHA_SCORES = {"Bala": 0.25, "Kumara": 0.5, "Yuva": 1.0, "Vriddha": 0.5, "Mrita": 0.1}

# Dig Bala: the cusp where each planet is strongest (its powerless point is opposite)
DIRECTION_STRONG = {"Jupiter": "asc", "Mercury": "asc", "Sun": "mc", "Mars": "mc",
                    "Saturn": "desc", "Moon": "ic", "Venus": "ic"}
DIRECTION_NAMES = {"asc": "the Ascendant (east)", "mc": "the Midheaven (south)",
                   "desc": "the Descendant (west)", "ic": "the Nadir (north)"}

PLANET_THEMES = {
    "Sun": "vitality, confidence, authority and the father",
    "Moon": "the mind, emotions, comfort and the mother",
    "Mars": "energy, courage, drive and siblings",
    "Mercury": "intellect, speech, learning and trade",
    "Jupiter": "wisdom, teachers, children and good fortune",
    "Venus": "love, beauty, art and comfort",
    "Saturn": "discipline, work, endurance and time",
}


HOUSE_KINDS = {1: "a kendra (angle)", 4: "a kendra (angle)", 7: "a kendra (angle)", 10: "a kendra (angle)",
               5: "a trikona (trine)", 9: "a trikona (trine)", 2: "a wealth house", 11: "a house of gains",
               3: "an upachaya (growth) house", 6: "a dusthana (difficult) house",
               8: "a dusthana (difficult) house", 12: "a dusthana (difficult) house"}


def _house_note(house: int) -> str:
    suffix = {1: "st", 2: "nd", 3: "rd"}.get(house, "th")
    return f"{house}{suffix} house, {HOUSE_KINDS[house]}"


def _dignity_score(dignity: str) -> float:
    for prefix, score in DIGNITY_SCORES:
        if dignity.startswith(prefix):
            return score
    return 0.45


def _arc(a: float, b: float) -> float:
    d = abs((a - b) % 360.0)
    return 360.0 - d if d > 180.0 else d


def _navamsha_score(planet: str, d1_sign: int, d9_sign: int) -> tuple:
    if d9_sign == int(EXALTATION_DEGREES[planet] / 30.0):
        return 1.0, "exalted in the Navamsha"
    if d9_sign == d1_sign:
        return 0.9, "vargottama (same sign in D1 and D9)"
    if d9_sign in OWN_SIGNS.get(planet, []):
        return 0.8, "own sign in the Navamsha"
    if d9_sign == int(DEBILITATION_DEGREES[planet] / 30.0):
        return 0.1, "debilitated in the Navamsha"
    return 0.5, "an ordinary Navamsha"


def compute_strength(planets: dict, ascendant: dict, mc_longitude: float,
                     vargas: dict, ashtakavarga: dict) -> dict:
    asc = ascendant["longitude"]
    cusps = {"asc": asc, "desc": (asc + 180.0) % 360.0,
             "mc": mc_longitude % 360.0, "ic": (mc_longitude + 180.0) % 360.0}
    d9 = vargas.get("D9", {}).get("placements", {})
    bav = ashtakavarga.get("bhinnashtakavarga", {})
    sun_lon = planets["Sun"]["longitude"]

    results = []
    for name in CLASSICAL:
        p = planets[name]
        comps = []

        def add(key, label, value, note):
            comps.append({"key": key, "label": label, "value": round(value, 3),
                          "weight": WEIGHTS[key], "points": round(value * WEIGHTS[key], 1), "note": note})

        add("dignity", "Sign dignity", _dignity_score(p["dignity"]), p["dignity"])

        add("house", "House placement", HOUSE_SCORES[p["house"]], _house_note(p["house"]))

        strong_at = cusps[DIRECTION_STRONG[name]]
        powerless = (strong_at + 180.0) % 360.0
        direction = _arc(p["longitude"], powerless) / 180.0
        add("direction", "Directional strength", direction,
            f"{round(direction * 100)}% of full Dig Bala; strongest near {DIRECTION_NAMES[DIRECTION_STRONG[name]]}")

        bindus = bav.get(name, {}).get("by_sign", [4] * 12)[p["sign_index"]]
        add("bindus", "Ashtakavarga bindus", bindus / 8.0, f"{bindus} of 8 bindus in {p['sign']}")

        d9_sign = d9.get(name, {}).get("sign_index", p["sign_index"])
        nav_score, nav_note = _navamsha_score(name, p["sign_index"], d9_sign)
        add("navamsha", "Navamsha dignity", nav_score, nav_note)

        if name == "Moon":
            elong = (p["longitude"] - sun_lon) % 360.0
            light = elong / 180.0 if elong <= 180.0 else (360.0 - elong) / 180.0
            add("motion", "Motion & light", light, f"{round(light * 100)}% lunar brightness (Paksha Bala)")
        elif name == "Sun":
            add("motion", "Motion & light", 0.6, "the Sun is always direct")
        elif p["is_retrograde"]:
            add("motion", "Motion & light", 1.0, "retrograde, closest to Earth and brightest (Chesta Bala)")
        else:
            add("motion", "Motion & light", 0.5, "direct motion")

        stage = p.get("avastha", "").split(" ")[0]
        add("avastha", "Age state", AVASTHA_SCORES.get(stage, 0.5), p.get("avastha", ""))

        score = sum(c["points"] for c in comps)
        if p.get("is_combust"):
            score -= COMBUST_PENALTY
            comps.append({"key": "combust", "label": "Combustion", "value": 0.0, "weight": 0,
                          "points": -COMBUST_PENALTY,
                          "note": f"within the Sun's rays ({round(_arc(p['longitude'], sun_lon), 1)}° away)"})
        results.append({
            "planet": name,
            "score": round(max(0.0, min(100.0, score)), 1),
            "sign": p["sign"],
            "house": p["house"],
            "themes": PLANET_THEMES[name],
            "components": comps,
        })

    results.sort(key=lambda r: r["score"], reverse=True)
    for rank, r in enumerate(results, start=1):
        r["rank"] = rank
        ordered = sorted((c for c in r["components"] if c["key"] != "combust"),
                         key=lambda c: c["value"], reverse=True)
        r["best"] = [c["note"] for c in ordered[:2]]
        r["worst"] = [c["note"] for c in ordered[-2:]][::-1] + \
                     [c["note"] for c in r["components"] if c["key"] == "combust"]

    strongest, weakest = results[0], results[-1]
    return {
        "method": "Composite strength index (0-100) from dignity, house, Dig Bala, "
                  "Ashtakavarga, Navamsha, motion and avastha. A readable proxy, not full Shadbala.",
        "ranking": results,
        "strongest": {"planet": strongest["planet"], "score": strongest["score"],
                      "why": strongest["best"], "themes": strongest["themes"]},
        "weakest": {"planet": weakest["planet"], "score": weakest["score"],
                    "why": weakest["worst"], "themes": weakest["themes"]},
    }
