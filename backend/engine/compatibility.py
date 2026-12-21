"""
Compatibility beyond the Guna Milan score.
Ashtakoot only compares Moon nakshatras. These checks read the rest of both
charts the way a Jyotishi would before trusting a number:
- The 7th house of each chart: its lord's condition, occupants and SAV points
- Venus, the natural significator of partnership
- The Navamsha (D9): 7th lord's dignity there
- Mangal Dosha on both sides (matched or not)
- How the two Ascendants and Moons relate by sign distance
- Cross-links: one partner's Moon or Venus on the other's Ascendant or 7th
- Jaimini hint: each Darakaraka's sign against the partner's Ascendant and Moon
- Timing: whether the currently running Mahadasha lords are natural friends
"""

from .ephemeris import (ZODIAC_SIGNS, ZODIAC_LORDS, NATURAL_FRIENDSHIP,
                        EXALTATION_DEGREES, DEBILITATION_DEGREES, OWN_SIGNS)
from .yogas_doshas import check_mangal_dosha

SUPPORTIVE, MIXED, CAUTION = "supportive", "mixed", "caution"

SIGN_DISTANCE = {
    1: (SUPPORTIVE, "the same sign, suggesting a familiar rhythm in this part of the two charts"),
    7: (SUPPORTIVE, "opposite signs (1/7), suggesting contrasting approaches that may complement each other"),
    5: (SUPPORTIVE, "trine (5/9), a supportive sign relationship suggesting some common ground"),
    9: (SUPPORTIVE, "trine (5/9), a supportive sign relationship suggesting some common ground"),
    4: (MIXED, "square (4/10), suggesting different priorities that may both ask for room"),
    10: (MIXED, "square (4/10), suggesting different priorities that may both ask for room"),
    3: (MIXED, "3/11, a sign relationship read through cooperation and shared interests"),
    11: (MIXED, "3/11, a sign relationship read through cooperation and shared interests"),
    2: (CAUTION, "2/12, a less supportive sign relationship in this comparison, with different ideas of what feels secure"),
    12: (CAUTION, "2/12, a less supportive sign relationship in this comparison, with different ideas of what feels secure"),
    6: (CAUTION, "6/8, a challenging sign relationship in this comparison, suggesting approaches that may take time to understand"),
    8: (CAUTION, "6/8, a challenging sign relationship in this comparison, suggesting approaches that may take time to understand"),
}

STRONG_DIGNITY = ("Exalted", "Moolatrikona", "Own Sign", "Great Friend", "Friend")
WEAK_DIGNITY = ("Debilitated", "Great Enemy", "Enemy")


def _ord(n: int) -> str:
    return f"{n}{ {1: 'st', 2: 'nd', 3: 'rd'}.get(n if n < 20 else n % 10, 'th') }"


def _distance(a: int, b: int) -> int:
    return (b - a) % 12 + 1


def _dignity_tone(dignity: str) -> str:
    if dignity.startswith(STRONG_DIGNITY):
        return SUPPORTIVE
    if dignity.startswith(WEAK_DIGNITY):
        return CAUTION
    return MIXED


def _seventh_house(chart: dict) -> dict:
    asc = chart["ascendant"]["sign_index"]
    seventh = (asc + 6) % 12
    lord = ZODIAC_LORDS[seventh]
    lord_p = chart["planets"][lord]
    occupants = [n for n, p in chart["planets"].items()
                 if p["sign_index"] == seventh and n not in ("Uranus", "Neptune", "Pluto")]
    sav = next((h["points"] for h in chart["ashtakavarga"]["sarvashtakavarga"]["by_house"] if h["house"] == 7), None)
    tone = _dignity_tone(lord_p["dignity"])
    if lord_p["house"] in (6, 8, 12):
        # A 7th lord in a dusthana is classically weakened, whatever its sign
        tone = MIXED if tone == SUPPORTIVE else CAUTION
    elif sav is not None and sav >= 28 and tone == MIXED:
        tone = SUPPORTIVE
    return {
        "sign": ZODIAC_SIGNS[seventh],
        "lord": lord,
        "lord_house": lord_p["house"],
        "lord_dignity": lord_p["dignity"],
        "occupants": occupants,
        "sav_points": sav,
        "tone": tone,
    }


def _navamsha_seventh(chart: dict) -> dict:
    d9 = chart["vargas"]["D9"]
    seventh = (d9["ascendant_sign_index"] + 6) % 12
    lord = ZODIAC_LORDS[seventh]
    lord_sign = d9["placements"][lord]["sign_index"]
    if lord_sign == int(EXALTATION_DEGREES[lord] / 30.0):
        state, tone = "exalted", SUPPORTIVE
    elif lord_sign in OWN_SIGNS.get(lord, []):
        state, tone = "in its own sign", SUPPORTIVE
    elif lord_sign == int(DEBILITATION_DEGREES[lord] / 30.0):
        state, tone = "debilitated", CAUTION
    else:
        house = (lord_sign - d9["ascendant_sign_index"]) % 12 + 1
        state = f"in the {_ord(house)} house of the D9"
        tone = CAUTION if house in (6, 8, 12) else MIXED
    return {"d9_ascendant": d9["ascendant_sign"], "seventh_sign": ZODIAC_SIGNS[seventh],
            "lord": lord, "state": state, "tone": tone}


def _darakaraka(chart: dict) -> str:
    classical = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]
    return min(classical, key=lambda p: chart["planets"][p]["degree_in_sign"])


def _running_md(chart: dict):
    running = chart.get("dashas", {}).get("current_running") or {}
    return running.get("mahadasha")


def compute_compatibility_insights(a: dict, b: dict, name_a: str = "Person A", name_b: str = "Person B") -> dict:
    findings = []

    def add(area, tone, title, detail):
        findings.append({"area": area, "tone": tone, "title": title, "detail": detail})

    # 1. The 7th house on each side
    for name, chart in ((name_a, a), (name_b, b)):
        h = _seventh_house(chart)
        occ = f"; holds {', '.join(h['occupants'])}" if h["occupants"] else ""
        sav = f", {h['sav_points']} SAV points" if h["sav_points"] is not None else ""
        add("7th house", h["tone"], f"{name}'s house of partnership",
            f"7th house {h['sign']}{sav}. Its lord {h['lord']} is in the {_ord(h['lord_house'])} house, "
            f"{h['lord_dignity'].split(' (')[0].lower()}{occ}.")

    # 2. Venus, the significator of love
    for name, chart in ((name_a, a), (name_b, b)):
        v = chart["planets"]["Venus"]
        tone = _dignity_tone(v["dignity"])
        if v.get("is_combust"):
            tone = CAUTION if tone != SUPPORTIVE else MIXED
        comb = ", combust" if v.get("is_combust") else ""
        add("Venus", tone, f"{name}'s Venus",
            f"Venus in {v['sign']} (house {v['house']}), {v['dignity'].split(' (')[0].lower()}{comb}.")

    # 3. Navamsha 7th lord
    for name, chart in ((name_a, a), (name_b, b)):
        n = _navamsha_seventh(chart)
        add("Navamsha", n["tone"], f"{name}'s marriage chart (D9)",
            f"D9 rises in {n['d9_ascendant']}; its 7th lord {n['lord']} is {n['state']}.")

    # 4. Mangal Dosha on both sides
    ma = check_mangal_dosha(a["planets"], a["ascendant"]["sign_index"])
    mb = check_mangal_dosha(b["planets"], b["ascendant"]["sign_index"])
    active_a = ma["has_dosha"] and not ma["is_cancelled"]
    active_b = mb["has_dosha"] and not mb["is_cancelled"]
    if active_a == active_b:
        add("Mangal Dosha", SUPPORTIVE, "The Mangal Dosha classifications match",
            "Both charts meet the active Mangal Dosha rule. Tradition treats this matching classification as a mitigating factor." if active_a
            else "Neither chart meets the active Mangal Dosha rule.")
    else:
        who = name_a if active_a else name_b
        add("Mangal Dosha", CAUTION, "The Mangal Dosha classifications differ",
            f"Only {who}'s chart meets the active Mangal Dosha rule. Tradition treats the difference as a point for further interpretation.")

    # 5. Ascendant and Moon relationships
    for label, key in (("Ascendants", "ascendant"), ("Moons", "Moon")):
        sa = a["ascendant"]["sign_index"] if key == "ascendant" else a["planets"]["Moon"]["sign_index"]
        sb = b["ascendant"]["sign_index"] if key == "ascendant" else b["planets"]["Moon"]["sign_index"]
        tone, text = SIGN_DISTANCE[_distance(sa, sb)]
        add("Sign harmony", tone, f"The two {label.lower()}",
            f"{ZODIAC_SIGNS[sa]} and {ZODIAC_SIGNS[sb]} are {text}.")

    # 6. Cross-links: Moon / Venus of one on the Ascendant or 7th of the other
    for (na, ca), (nb, cb) in (((name_a, a), (name_b, b)), ((name_b, b), (name_a, a))):
        asc_b = cb["ascendant"]["sign_index"]
        for planet in ("Moon", "Venus"):
            s = ca["planets"][planet]["sign_index"]
            if s == asc_b:
                add("Cross-links", SUPPORTIVE, f"{na}'s {planet} rises in {nb}'s chart",
                    f"{na}'s {planet} is in {ZODIAC_SIGNS[s]}, {nb}'s Ascendant sign. This link may suggest a feeling of recognition in how the two people meet each other.")
            elif s == (asc_b + 6) % 12:
                add("Cross-links", SUPPORTIVE, f"{na}'s {planet} sits on {nb}'s 7th house",
                    f"{na}'s {planet} is in {ZODIAC_SIGNS[s]}, the sign of {nb}'s partnership house.")

    # 7. Jaimini hint: Darakaraka against the partner's Ascendant and Moon
    for (na, ca), (nb, cb) in (((name_a, a), (name_b, b)), ((name_b, b), (name_a, a))):
        dk = _darakaraka(ca)
        dk_sign = ca["planets"][dk]["sign_index"]
        if dk_sign in (cb["ascendant"]["sign_index"], cb["planets"]["Moon"]["sign_index"]):
            where = "Ascendant" if dk_sign == cb["ascendant"]["sign_index"] else "Moon sign"
            add("Jaimini", SUPPORTIVE, f"{na}'s Darakaraka shares a sign with {nb}'s {where}",
                f"{na}'s Darakaraka {dk} is in {ZODIAC_SIGNS[dk_sign]}, {nb}'s {where}.")

    # 8. Timing: running Mahadasha lords
    md_a, md_b = _running_md(a), _running_md(b)
    if md_a and md_b:
        rel = NATURAL_FRIENDSHIP.get(md_a, {}).get(md_b, 0) if md_a != md_b else 1
        rel_b = NATURAL_FRIENDSHIP.get(md_b, {}).get(md_a, 0) if md_a != md_b else 1
        score = rel + rel_b
        if md_a in ("Rahu", "Ketu") or md_b in ("Rahu", "Ketu"):
            tone, text = MIXED, "one period is ruled by a lunar node, bringing change and uncertainty into this timing reading"
        elif score >= 1:
            tone, text = SUPPORTIVE, "the combined relationship of their lords is supportive in this timing comparison, suggesting some common ground"
        elif score <= -1:
            tone, text = CAUTION, "the combined relationship of their lords is less supportive in this timing comparison, suggesting different priorities"
        else:
            tone, text = MIXED, "their lords are neutral to each other"
        add("Timing", tone, "The current chapters in both charts",
            f"{name_a} is in {md_a} Mahadasha, {name_b} in {md_b}: {text}.")

    counts = {t: sum(1 for f in findings if f["tone"] == t) for t in (SUPPORTIVE, MIXED, CAUTION)}
    return {"findings": findings, "counts": counts}
