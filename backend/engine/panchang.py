"""
Vedic Panchanga and Avakahada Chakra engine.
Calculates Tithi, Vaar (Hindu weekday), Nakshatra, Yoga, Karana,
Sunrise, Sunset, Day duration, Ishtakaal, and Avakahada attributes (Varna, Vashya, Yoni, Gana, Nadi, Paya).
"""

from datetime import datetime, timedelta
from tools.nirayana_vectors import reference_sky as sky

TITHI_NAMES = [
    "Pratipada", "Dwitiya", "Tritiya", "Chaturthi", "Panchami",
    "Shashti", "Saptami", "Ashtami", "Navami", "Dashami",
    "Ekadashi", "Dwadashi", "Trayodashi", "Chaturdashi", "Purnima"
]

YOGA_NAMES = [
    "Vishkambha", "Priti", "Ayushman", "Saubhagya", "Shobhana",
    "Atiganda", "Sukarma", "Dhriti", "Shoola", "Ganda",
    "Vriddhi", "Dhruva", "Vyaghata", "Harshana", "Vajra",
    "Asiddhi", "Vyatipata", "Variyan", "Parigha", "Shiva",
    "Siddha", "Sadhya", "Shubha", "Shukla", "Brahma",
    "Indra", "Vaidhriti"
]

REPEATING_KARANAS = ["Bava", "Balava", "Kaulava", "Taitila", "Gara", "Vanija", "Vishti (Bhadra)"]

WEEKDAYS = [
    ("Sunday", "Ravivara", "Sun"),
    ("Monday", "Somavara", "Moon"),
    ("Tuesday", "Mangalavara", "Mars"),
    ("Wednesday", "Budhavara", "Mercury"),
    ("Thursday", "Guruvara", "Jupiter"),
    ("Friday", "Shukravara", "Venus"),
    ("Saturday", "Shanivara", "Saturn")
]

# Avakahada Tables based on Nakshatra index (0..26)
# Gana: 0=Deva, 1=Manushya, 2=Rakshasa
NAKSHATRA_GANA = [
    "Deva", "Manushya", "Rakshasa", "Manushya", "Deva", "Manushya",
    "Deva", "Deva", "Rakshasa", "Rakshasa", "Manushya", "Manushya",
    "Deva", "Rakshasa", "Deva", "Rakshasa", "Deva", "Rakshasa",
    "Rakshasa", "Manushya", "Manushya", "Deva", "Rakshasa", "Rakshasa",
    "Manushya", "Manushya", "Deva"
]

# Yoni (Animal representation)
NAKSHATRA_YONI = [
    "Ashwa (Horse)", "Gaja (Elephant)", "Mesha (Sheep)", "Sarpa (Serpent)", "Sarpa (Serpent)",
    "Shwan (Dog)", "Marjara (Cat)", "Mesha (Goat)", "Marjara (Cat/Bilav)", "Mushaka (Rat)",
    "Mushaka (Rat)", "Gau (Cow)", "Mahisha (Buffalo)", "Vyaghra (Tiger)", "Mahisha (Buffalo)",
    "Vyaghra (Tiger)", "Mriga (Deer)", "Mriga (Deer)", "Shwan (Dog)", "Vanara (Monkey)",
    "Nakula (Mongoose)", "Vanara (Monkey)", "Simha (Lion)", "Ashwa (Horse)", "Simha (Lion)",
    "Gau (Cow)", "Gaja (Elephant)"
]

# Nadi: 0=Adi (Vata), 1=Madhya (Pitta), 2=Antya (Kapha)
NAKSHATRA_NADI = [
    "Adi (Vata)", "Madhya (Pitta)", "Antya (Kapha)",
    "Antya (Kapha)", "Madhya (Pitta)", "Adi (Vata)",
    "Adi (Vata)", "Madhya (Pitta)", "Antya (Kapha)",
    "Antya (Kapha)", "Madhya (Pitta)", "Adi (Vata)",
    "Adi (Vata)", "Madhya (Pitta)", "Antya (Kapha)",
    "Antya (Kapha)", "Madhya (Pitta)", "Adi (Vata)",
    "Adi (Vata)", "Madhya (Pitta)", "Antya (Kapha)",
    "Antya (Kapha)", "Madhya (Pitta)", "Adi (Vata)",
    "Adi (Vata)", "Madhya (Pitta)", "Antya (Kapha)"
]

# Varna based on Moon sign index (0=Aries .. 11=Pisces)
SIGN_VARNA = [
    "Kshatriya", "Vaishya", "Shudra", "Brahmin",
    "Kshatriya", "Vaishya", "Shudra", "Brahmin",
    "Kshatriya", "Vaishya", "Shudra", "Brahmin"
]

# Vashya based on Moon sign index
SIGN_VASHYA = [
    "Chatushpada (Quadruped)", "Chatushpada (Quadruped)", "Dvipada (Human)", "Jalachara (Watery)",
    "Vanachara (Wild/Lion)", "Dvipada (Human)", "Dvipada (Human)", "Keeta (Insect)",
    "Chatushpada / Dvipada", "Jalachara (Watery/Goat)", "Dvipada (Human)", "Jalachara (Watery)"
]

# Favourable points by Moon Sign
SIGN_FAVOURABLE = {
    0: {"lucky_num": "9, 1, 4", "lucky_days": "Tuesday, Sunday", "friendly": "Leo, Sagittarius"},
    1: {"lucky_num": "6, 5, 8", "lucky_days": "Friday, Wednesday", "friendly": "Virgo, Capricorn"},
    2: {"lucky_num": "5, 6, 1", "lucky_days": "Wednesday, Friday", "friendly": "Libra, Aquarius"},
    3: {"lucky_num": "2, 7, 9", "lucky_days": "Monday, Tuesday", "friendly": "Scorpio, Pisces"},
    4: {"lucky_num": "1, 4, 9", "lucky_days": "Sunday, Tuesday", "friendly": "Aries, Sagittarius"},
    5: {"lucky_num": "5, 6, 2", "lucky_days": "Wednesday, Friday", "friendly": "Taurus, Capricorn"},
    6: {"lucky_num": "6, 7, 1", "lucky_days": "Friday, Saturday", "friendly": "Gemini, Aquarius"},
    7: {"lucky_num": "9, 2, 3", "lucky_days": "Tuesday, Thursday", "friendly": "Cancer, Pisces"},
    8: {"lucky_num": "3, 5, 9", "lucky_days": "Thursday, Sunday", "friendly": "Aries, Leo"},
    9: {"lucky_num": "8, 5, 6", "lucky_days": "Saturday, Friday", "friendly": "Taurus, Virgo"},
    10: {"lucky_num": "8, 4, 7", "lucky_days": "Saturday, Wednesday", "friendly": "Gemini, Libra"},
    11: {"lucky_num": "3, 9, 1", "lucky_days": "Thursday, Monday", "friendly": "Cancer, Scorpio"}
}


def jd_to_time_tuple(jd_val: float, tz_offset: float):
    """Convert Julian day to local hour, minute, second string."""
    year, month, day, hour_float = sky.revjul(jd_val + tz_offset / 24.0)
    h = int(hour_float)
    m = int((hour_float - h) * 60)
    s = round(((hour_float - h) * 60 - m) * 60)
    if s >= 60:
        s = 0
        m += 1
    if m >= 60:
        m = 0
        h = (h + 1) % 24
    return f"{h:02d}:{m:02d}:{s:02d}", (h + m / 60.0 + s / 3600.0)


def compute_panchang(year: int, month: int, day: int, hour: int, minute: int, second: int,
                     lat: float, lon: float, tz_offset: float,
                     sun_lon: float, moon_lon: float) -> dict:
    """
    Computes complete Vedic Panchanga and Avakahada Chakra attributes.
    """
    # 1. Tithi Calculation
    # Difference: Moon - Sun in degrees
    diff = (moon_lon - sun_lon) % 360.0
    tithi_index = int(diff / 12.0) + 1  # 1 to 30
    tithi_elapsed_pct = ((diff % 12.0) / 12.0) * 100.0

    if tithi_index <= 15:
        paksha = "Shukla"
        tithi_name = TITHI_NAMES[tithi_index - 1]
    else:
        paksha = "Krishna"
        tithi_name = "Amavasya" if tithi_index == 30 else TITHI_NAMES[tithi_index - 16]

    full_tithi_str = f"{tithi_name} ({paksha} Paksha)"

    # 2. Yoga Calculation
    total_lon = (sun_lon + moon_lon) % 360.0
    yoga_span = 360.0 / 27.0
    yoga_idx = int(total_lon / yoga_span)
    yoga_name = YOGA_NAMES[yoga_idx]
    yoga_pct = ((total_lon % yoga_span) / yoga_span) * 100.0

    # 3. Karana Calculation
    # 60 half-tithis in a lunar month
    karana_idx = int(diff / 6.0)
    if karana_idx == 0:
        karana_name = "Kintughna"
    elif karana_idx >= 57:
        fixed_karanas = {57: "Shakuni", 58: "Chatushpada", 59: "Naga"}
        karana_name = fixed_karanas.get(karana_idx, "Naga")
    else:
        karana_name = REPEATING_KARANAS[(karana_idx - 1) % 7]

    # 4. Sunrise & Sunset
    # Julian day for local midnight
    local_birth_dec_hours = hour + minute / 60.0 + second / 3600.0
    jd_local_midnight_ut = sky.julday(year, month, day, 0.0) - (tz_offset / 24.0)

    sunrise_str = "06:00:00"
    sunset_str = "18:00:00"
    day_duration_str = "12:00:00"
    sunrise_dec = 6.0
    sunset_dec = 18.0

    try:
        _, tret_rise = sky.rise_trans(jd_local_midnight_ut, sky.SUN, sky.CALC_RISE, (lon, lat, 0.0))
        _, tret_set = sky.rise_trans(jd_local_midnight_ut, sky.SUN, sky.CALC_SET, (lon, lat, 0.0))
        sunrise_str, sunrise_dec = jd_to_time_tuple(tret_rise[0], tz_offset)
        sunset_str, sunset_dec = jd_to_time_tuple(tret_set[0], tz_offset)

        duration_hours = (sunset_dec - sunrise_dec)
        if duration_hours < 0:
            duration_hours += 24.0
        dur_h = int(duration_hours)
        dur_m = int((duration_hours - dur_h) * 60)
        dur_s = round(((duration_hours - dur_h) * 60 - dur_m) * 60)
        day_duration_str = f"{dur_h:02d}:{dur_m:02d}:{dur_s:02d}"
    except Exception:
        pass

    # 5. Hindu Weekday (Vaar)
    # If birth is before sunrise, Hindu day is previous calendar day
    birth_dt = datetime(year, month, day)
    if local_birth_dec_hours < sunrise_dec:
        birth_dt -= timedelta(days=1)
    # Python weekday(): Monday is 0, Sunday is 6
    py_weekday = birth_dt.weekday()
    # Map to Sunday=0 .. Saturday=6
    weekday_idx = (py_weekday + 1) % 7
    vaar_name, vaar_sanskrit, vaar_lord = WEEKDAYS[weekday_idx]

    # 6. Ishtakaal
    # Time elapsed from local sunrise to birth time (in Ghatis and Palas)
    # 1 Ghati = 24 minutes (2.5 ghatis per hour)
    # 1 Pala = 24 seconds (60 palas per ghati)
    diff_from_sunrise = local_birth_dec_hours - sunrise_dec
    if diff_from_sunrise < 0:
        diff_from_sunrise += 24.0

    total_ghatis = diff_from_sunrise * 2.5
    ghatis = int(total_ghatis)
    palas = int((total_ghatis - ghatis) * 60)
    vipalas = round((((total_ghatis - ghatis) * 60) - palas) * 60)
    ishtakaal_str = f"{ghatis:02d}-{palas:02d}-{vipalas:02d} Ghati"

    # 7. Avakahada Chakra Attributes
    nak_span = 360.0 / 27.0
    nak_idx = int(moon_lon / nak_span)
    moon_sign_idx = int(moon_lon / 30.0)

    # Paya (based on Nakshatra / Moon sign)
    # 1st, 6th, 11th from Lagna: Gold; 2nd, 5th, 9th: Silver; 3rd, 7th, 10th: Copper; 4th, 8th, 12th: Iron
    # In AstroSage traditional avakahada:
    paya_map = {0: "Copper", 1: "Silver", 2: "Gold", 3: "Silver", 4: "Iron", 5: "Copper",
                6: "Silver", 7: "Gold", 8: "Silver", 9: "Iron", 10: "Copper", 11: "Silver"}
    paya = paya_map.get(moon_sign_idx, "Silver")

    fav_info = SIGN_FAVOURABLE.get(moon_sign_idx, {})

    avakahada = {
        "varna": SIGN_VARNA[moon_sign_idx],
        "vashya": SIGN_VASHYA[moon_sign_idx],
        "yoni": NAKSHATRA_YONI[nak_idx],
        "gana": NAKSHATRA_GANA[nak_idx],
        "nadi": NAKSHATRA_NADI[nak_idx],
        "paya": paya,
        "lucky_numbers": fav_info.get("lucky_num", "1, 9"),
        "lucky_days": fav_info.get("lucky_days", "Tuesday"),
        "friendly_signs": fav_info.get("friendly", "Cancer, Scorpio")
    }

    return {
        "tithi": {
            "index": tithi_index,
            "name": tithi_name,
            "paksha": paksha,
            "full_name": full_tithi_str,
            "elapsed_percentage": round(tithi_elapsed_pct, 2)
        },
        "yoga": {
            "index": yoga_idx,
            "name": yoga_name,
            "elapsed_percentage": round(yoga_pct, 2)
        },
        "karana": {
            "index": karana_idx,
            "name": karana_name
        },
        "vaar": {
            "name": vaar_name,
            "sanskrit": vaar_sanskrit,
            "lord": vaar_lord
        },
        "sunrise": sunrise_str,
        "sunset": sunset_str,
        "day_duration": day_duration_str,
        "ishtakaal": ishtakaal_str,
        "avakahada": avakahada
    }
