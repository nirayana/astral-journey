"""
Hidden Signatures engine.
Derives the lesser-known, high-signal points of a Vedic chart from positions
that are already computed:
- Yogi / Avayogi / Duplicate Yogi (prosperity & friction planets)
- Arudha Lagna (public image) and Upapada Lagna (partnership mirror)
- Bhrigu Bindu (Rahu-Moon destiny point)
- Jaimini Chara Karakas (7-karaka scheme)
- Vargottama planets (same sign in D1 and D9)
- Birth lunar phase (Rudhyar's eight lunation types)
- Birth star profile (deity, symbol, real stars, animal, shakti)
- Namakshar (name syllable from Moon's nakshatra pada)
- Zodiac shift (tropical vs sidereal placements)
"""

import math

from .ephemeris import ZODIAC_SIGNS, ZODIAC_LORDS, NAKSHATRAS, NAKSHATRA_LORDS, format_dms
from .panchang import NAKSHATRA_YONI, NAKSHATRA_GANA

NAK_SPAN = 360.0 / 27.0
YOGI_CONSTANT = 93.0 + 20.0 / 60.0        # Start of Pushya nakshatra
AVAYOGI_OFFSET = 186.0 + 40.0 / 60.0      # 14 nakshatras past the Yogi point
PRECESSION_ARCSEC_PER_YEAR = 50.29

# Deity, symbol and associated stars per nakshatra (Wikipedia: List of Nakshatras);
# shakti per Frawley's classification, paraphrased.
NAKSHATRA_PROFILES = [
    ("Ashvins", "Horse's head", "Sheratan & Mesarthim, the horns of the Ram", "the power to reach things quickly"),
    ("Yama", "Yoni", "35, 39 & 41 Arietis, the belly of the Ram", "the power to carry away what is finished"),
    ("Agni", "Blade", "the Pleiades, the Seven Sisters", "the power to burn and purify"),
    ("Brahma", "Ox cart", "Aldebaran, the red eye of the Bull", "the power of growth"),
    ("Soma", "Deer's head", "the head of Orion", "the power to give fulfilment"),
    ("Rudra", "Teardrop", "Betelgeuse, Orion's red shoulder", "the power of effort"),
    ("Aditi", "Bow & quiver", "Castor & Pollux, the Twins", "the power of renewal"),
    ("Brihaspati", "Cow's udder", "the heart of Cancer", "the power to create spiritual energy"),
    ("Nagas", "Coiled serpent", "the head of Hydra, the Water Snake", "the power to hypnotise and paralyse"),
    ("Pitrs", "Royal throne", "Regulus, the heart of the Lion", "the power to leave the body"),
    ("Bhaga", "Front legs of a bed", "Zosma & Chertan, the Lion's hindquarters", "the power of procreation"),
    ("Aryaman", "Back legs of a bed", "Denebola, the Lion's tail", "the power of accumulation through union"),
    ("Surya", "Open hand", "Corvus, the Crow", "the power to place what we seek in our hands"),
    ("Tvashtar", "Bright jewel", "Spica, the brightest star of Virgo", "the power to accumulate merit"),
    ("Vayu", "Young shoot in the wind", "Arcturus, the fourth-brightest star in the night sky", "the power to scatter like the wind"),
    ("Indra & Agni", "Triumphal arch", "the scales of Libra", "the power to achieve many fruits"),
    ("Mitra", "Lotus", "the forehead of the Scorpion", "the power of devotion"),
    ("Indra", "Circular amulet", "Antares, the red heart of the Scorpion", "the power to rise and conquer"),
    ("Nirriti", "Bunch of roots", "the Scorpion's stinger, which points at the centre of the Milky Way", "the power to get to the root"),
    ("Apah", "Winnowing fan", "the Archer's bow in Sagittarius", "the power of invigoration"),
    ("Vishvedevas", "Elephant tusk", "Nunki & Ascella in Sagittarius", "the power of unchallengeable victory"),
    ("Vishnu", "Ear", "Altair, the eye of the Eagle", "the power of connection"),
    ("The eight Vasus", "Drum", "Delphinus, the Dolphin", "the power of abundance and fame"),
    ("Varuna", "Empty circle", "Sadachbia and a hundred faint stars of Aquarius", "the power of healing"),
    ("Aja Ekapada", "Two-faced man / sword", "Markab & Scheat, the Great Square of Pegasus", "the power to raise spiritual fire"),
    ("Ahir Budhnya", "Twins at a funeral cot", "Algenib & Alpheratz, the Great Square's far side", "the power to bring the rain"),
    ("Pushan", "Pair of fish", "Zeta Piscium, the old zero-point of the zodiac", "the power of nourishment"),
]

# Namakshar: 108 pada syllables (Drik Panchang, Swar Siddhanta)
NAMAKSHAR = [
    ["Chu", "Che", "Cho", "La"], ["Li", "Lu", "Le", "Lo"], ["A", "I", "U", "E"],
    ["O", "Va", "Vi", "Vu"], ["Ve", "Vo", "Ka", "Ki"], ["Ku", "Gha", "Ing", "Chha"],
    ["Ke", "Ko", "Ha", "Hi"], ["Hu", "He", "Ho", "Da"], ["Di", "Du", "De", "Do"],
    ["Ma", "Mi", "Mu", "Me"], ["Mo", "Ta", "Ti", "Tu"], ["Te", "To", "Pa", "Pi"],
    ["Pu", "Sha", "Na", "Tha"], ["Pe", "Po", "Ra", "Ri"], ["Ru", "Re", "Ro", "Ta"],
    ["Ti", "Tu", "Te", "To"], ["Na", "Ni", "Nu", "Ne"], ["No", "Ya", "Yi", "Yu"],
    ["Ye", "Yo", "Bha", "Bhi"], ["Bhu", "Dha", "Pha", "Dha"], ["Bhe", "Bho", "Ja", "Ji"],
    ["Khi", "Khu", "Khe", "Kho"], ["Ga", "Gi", "Gu", "Ge"], ["Go", "Sa", "Si", "Su"],
    ["Se", "So", "Da", "Di"], ["Du", "Tha", "Jha", "Na"], ["De", "Do", "Cha", "Chi"],
]

# Rudhyar's eight lunation types, 45° each from the Sun-Moon elongation
LUNAR_PHASES = [
    ("New Moon", "The cycle is just beginning: you tend to act first and work out the plan along the way."),
    ("Crescent", "The first light is showing: you tend to push for something of your own against the habits around you."),
    ("First Quarter", "The Moon is half lit and growing: you tend to meet obstacles head-on and rebuild what no longer works."),
    ("Gibbous", "The Moon is nearly full: you tend to refine things, asking how they work and how they could work better."),
    ("Full Moon", "The Moon faces the Sun: you tend to understand yourself best through other people and what they reflect back."),
    ("Disseminating", "The Moon has just passed full: you tend to pass on what you have learned and want to hear what others make of it."),
    ("Last Quarter", "The Moon is half lit and shrinking: you tend to question old assumptions and drop what has stopped making sense."),
    ("Balsamic", "The Moon is nearly dark: you tend to finish, reflect and let go before starting something new."),
]

KARAKA_ROLES = [
    ("AK", "Atmakaraka", "Soul", "the planet that shows what matters most to you at heart"),
    ("AmK", "Amatyakaraka", "Career & counsel", "the planet that shapes your work and the advice you give and take"),
    ("BK", "Bhratrukaraka", "Siblings & courage", "the planet of siblings, close allies and the nerve you find with them"),
    ("MK", "Matrukaraka", "Mother & nurture", "the planet of your mother and the care that steadies you"),
    ("PK", "Putrakaraka", "Children & creativity", "the planet of children, students and what you create"),
    ("GK", "Gnatikaraka", "Rivals & obstacles", "the planet of rivals and setbacks, and how you meet them"),
    ("DK", "Darakaraka", "Spouse & partners", "the planet that describes the partner you are drawn to"),
]

CLASSICAL = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]


def _nak_index(lon: float) -> int:
    return int((lon % 360.0) / NAK_SPAN)


def _point(lon: float, asc_sign_idx: int) -> dict:
    """Describe an abstract ecliptic point (sign, degree, nakshatra, house)."""
    lon = lon % 360.0
    s_idx = int(lon / 30.0)
    n_idx = _nak_index(lon)
    return {
        "longitude": round(lon, 4),
        "sign_index": s_idx,
        "sign": ZODIAC_SIGNS[s_idx],
        "dms": format_dms(lon % 30.0),
        "nakshatra": NAKSHATRAS[n_idx],
        "nakshatra_index": n_idx,
        "house": (s_idx - asc_sign_idx) % 12 + 1,
    }


def compute_arudha(house_sign_idx: int, planets: dict) -> int:
    """
    Arudha pada of a house: count from the house to its lord, then the same
    count again from the lord. If that lands in the 1st or 7th from the house,
    take the 10th from there (Jaimini exception).
    """
    lord = ZODIAC_LORDS[house_sign_idx]
    lord_sign = planets[lord]["sign_index"]
    distance = (lord_sign - house_sign_idx) % 12
    pada = (lord_sign + distance) % 12
    if (pada - house_sign_idx) % 12 in (0, 6):
        pada = (pada + 9) % 12
    return pada


def compute_chara_karakas(planets: dict) -> list:
    """Jaimini 7-karaka scheme: rank Sun..Saturn by degree travelled in sign."""
    ranked = sorted(CLASSICAL, key=lambda p: planets[p]["degree_in_sign"], reverse=True)
    result = []
    for (short, name, domain, meaning), planet in zip(KARAKA_ROLES, ranked):
        p = planets[planet]
        result.append({
            "short": short,
            "role": name,
            "domain": domain,
            "meaning": meaning,
            "planet": planet,
            "sign": p["sign"],
            "house": p["house"],
            "degree_in_sign": round(p["degree_in_sign"], 4),
            "dms": p["dms"],
        })
    return result


def compute_yogi(sun_lon: float, moon_lon: float, planets: dict, asc_sign_idx: int) -> dict:
    yogi_lon = (sun_lon + moon_lon + YOGI_CONSTANT) % 360.0
    avayogi_lon = (yogi_lon + AVAYOGI_OFFSET) % 360.0
    yogi_planet = NAKSHATRA_LORDS[_nak_index(yogi_lon)]
    avayogi_planet = NAKSHATRA_LORDS[_nak_index(avayogi_lon)]
    duplicate = ZODIAC_LORDS[int(yogi_lon / 30.0)]

    def placed(name):
        p = planets.get(name, {})
        return {"planet": name, "sign": p.get("sign"), "house": p.get("house"), "dignity": p.get("dignity")}

    return {
        "yogi_point": _point(yogi_lon, asc_sign_idx),
        "avayogi_point": _point(avayogi_lon, asc_sign_idx),
        "yogi": placed(yogi_planet),
        "duplicate_yogi": placed(duplicate),
        "avayogi": placed(avayogi_planet),
    }


def compute_lunar_phase(sun_lon: float, moon_lon: float) -> dict:
    elongation = (moon_lon - sun_lon) % 360.0
    idx = int(elongation / 45.0) % 8
    name, meaning = LUNAR_PHASES[idx]
    illumination = (1.0 - math.cos(math.radians(elongation))) / 2.0
    return {
        "elongation": round(elongation, 3),
        "phase": name,
        "phase_index": idx,
        "meaning": meaning,
        "illumination": round(illumination, 4),
        "waxing": elongation < 180.0,
    }


def compute_zodiac_shift(ascendant: dict, planets: dict, ayanamsa_value: float, birth_year: int) -> dict:
    """Where the same bodies fall in the tropical (Western) zodiac."""
    bodies = {"Ascendant": ascendant, "Sun": planets["Sun"], "Moon": planets["Moon"]}
    shifted = {}
    for name, body in bodies.items():
        trop = (body["longitude"] + ayanamsa_value) % 360.0
        t_idx = int(trop / 30.0)
        shifted[name] = {
            "sidereal_sign": body["sign"],
            "sidereal_dms": body["dms"],
            "tropical_sign": ZODIAC_SIGNS[t_idx],
            "tropical_dms": format_dms(trop % 30.0),
            "changed": t_idx != body["sign_index"],
        }
    years_since_alignment = ayanamsa_value * 3600.0 / PRECESSION_ARCSEC_PER_YEAR
    return {
        "ayanamsa_value": round(ayanamsa_value, 4),
        "ayanamsa_dms": format_dms(ayanamsa_value),
        "alignment_year": round(birth_year - years_since_alignment) if ayanamsa_value else None,
        "years_per_degree": round(3600.0 / PRECESSION_ARCSEC_PER_YEAR, 1),
        "bodies": shifted,
    }


def compute_birth_star(moon: dict) -> dict:
    n_idx = moon["nakshatra_index"]
    pada = moon["pada"]
    deity, symbol, stars, shakti = NAKSHATRA_PROFILES[n_idx]
    syllables = NAMAKSHAR[n_idx]
    return {
        "nakshatra": NAKSHATRAS[n_idx],
        "nakshatra_index": n_idx,
        "pada": pada,
        "lord": NAKSHATRA_LORDS[n_idx],
        "deity": deity,
        "symbol": symbol,
        "stars": stars,
        "shakti": shakti,
        "animal": NAKSHATRA_YONI[n_idx],
        "gana": NAKSHATRA_GANA[n_idx],
        "name_syllable": syllables[pada - 1],
        "pada_syllables": syllables,
    }


def compute_vargottama(vargas: dict) -> list:
    d1 = vargas.get("D1", {}).get("placements", {})
    d9 = vargas.get("D9", {}).get("placements", {})
    names = ["Ascendant"] + CLASSICAL + ["Rahu", "Ketu"]
    return [n for n in names if n in d1 and n in d9 and d1[n]["sign_index"] == d9[n]["sign_index"]]


def compute_signatures(ascendant: dict, planets: dict, vargas: dict,
                       ayanamsa_value: float, birth_year: int) -> dict:
    asc_idx = ascendant["sign_index"]
    sun_lon = planets["Sun"]["longitude"]
    moon_lon = planets["Moon"]["longitude"]
    rahu_lon = planets["Rahu"]["longitude"]

    arudha_idx = compute_arudha(asc_idx, planets)
    upapada_idx = compute_arudha((asc_idx + 11) % 12, planets)
    bhrigu_lon = (rahu_lon + ((moon_lon - rahu_lon) % 360.0) / 2.0) % 360.0

    return {
        "yogi": compute_yogi(sun_lon, moon_lon, planets, asc_idx),
        "arudha_lagna": {
            "sign_index": arudha_idx,
            "sign": ZODIAC_SIGNS[arudha_idx],
            "house": (arudha_idx - asc_idx) % 12 + 1,
            "lagna_sign": ascendant["sign"],
        },
        "upapada_lagna": {
            "sign_index": upapada_idx,
            "sign": ZODIAC_SIGNS[upapada_idx],
            "house": (upapada_idx - asc_idx) % 12 + 1,
        },
        "bhrigu_bindu": _point(bhrigu_lon, asc_idx),
        "chara_karakas": compute_chara_karakas(planets),
        "vargottama": compute_vargottama(vargas),
        "lunar_phase": compute_lunar_phase(sun_lon, moon_lon),
        "birth_star": compute_birth_star(planets["Moon"]),
        "zodiac_shift": compute_zodiac_shift(ascendant, planets, ayanamsa_value, birth_year),
    }
