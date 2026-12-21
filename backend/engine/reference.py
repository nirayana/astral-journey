"""
Vedic Kundli Engine Package.
Exports unified calculation functions for complete Kundli analysis, matching,
transits and personal daily timing.
"""

from datetime import datetime
from .ephemeris import compute_chart
from .panchang import compute_panchang
from .vargas import compute_all_vargas
from .chalit import compute_bhava_chalit
from .dashas import compute_vimshottari_dasha
from .ashtakavarga import compute_ashtakavarga
from .yogas_doshas import (
    check_mangal_dosha, check_sade_sati, check_kaal_sarp_dosha, evaluate_yogas
)
from .matching import compute_guna_milan
from .cities import search_cities, CITIES_DB
from .pdf_export import generate_kundli_pdf
from .signatures import compute_signatures
from .timeline import compute_life_events, compute_heliocentric
from .daily import compute_daily
from .sensitivity import compute_sensitivity
from .strength import compute_strength
from .compatibility import compute_compatibility_insights
from .alerts import compute_alerts

# Bumped whenever the response gains fields the frontend depends on;
# the UI compares it to warn when a long-running server predates the code on disk.
ENGINE_VERSION = 3


def calculate_full_kundli(params: dict) -> dict:
    """
    Main entrypoint that computes complete Vedic Kundli data:
    - Ephemeris positions & Ayanamsa
    - Panchanga & Avakahada Chakra
    - 16 Divisional Charts (Shodashvarga D1-D60)
    - Bhava Chalit (Sripati House Cusps)
    - Vimshottari Dasha (120 years + active running)
    - Ashtakavarga (SAV 337 points + BAV tables)
    - Doshas (Mangal, Sade Sati, Kaal Sarp) & Yogas
    - Narrative, Purusharthas, elemental geometry, Jaimini karakas
    - Hidden signatures (Yogi, Arudha, Bhrigu Bindu, birth star, zodiac shift)
    - Lifetime milestones (planetary returns, Sade Sati windows) and the
      heliocentric positions at birth used by the Cosmic Dance
    - Planetary strength index (strongest and weakest planet)
    """
    name = params.get("name", "Native")
    gender = params.get("gender", "Male")
    year = int(params.get("year", 1990))
    month = int(params.get("month", 1))
    day = int(params.get("day", 1))
    hour = int(params.get("hour", 12))
    minute = int(params.get("minute", 0))
    second = int(params.get("second", 0))
    lat = float(params.get("lat", 28.6139))
    lon = float(params.get("lon", 77.2090))
    tz_offset = float(params.get("tz_offset", 5.5))
    ayanamsa = params.get("ayanamsa", "lahiri")
    node_type = params.get("node_type", "mean")
    place = params.get("place", "New Delhi, India")

    # 1. Astronomical Calculation
    astro = compute_chart(
        year=year, month=month, day=day,
        hour=hour, minute=minute, second=second,
        lat=lat, lon=lon, tz_offset=tz_offset,
        ayanamsa_name=ayanamsa, node_type=node_type
    )

    # 2. Panchanga & Avakahada
    sun_lon = astro["planets"]["Sun"]["longitude"]
    moon_lon = astro["planets"]["Moon"]["longitude"]
    panchang = compute_panchang(
        year=year, month=month, day=day,
        hour=hour, minute=minute, second=second,
        lat=lat, lon=lon, tz_offset=tz_offset,
        sun_lon=sun_lon, moon_lon=moon_lon
    )

    # 3. Shodashvarga (D1 to D60)
    vargas = compute_all_vargas(astro["ascendant"], astro["planets"])

    # 4. Bhava Chalit (Sripati)
    chalit = compute_bhava_chalit(
        astro["ascendant"]["longitude"],
        astro["mc_longitude"],
        astro["planets"]
    )

    # 5. Vimshottari Dasha
    birth_dt = datetime(year, month, day, hour, minute, second)
    dashas = compute_vimshottari_dasha(birth_dt, moon_lon)

    # 6. Ashtakavarga
    ashtakavarga = compute_ashtakavarga(astro["ascendant"]["sign_index"], astro["planets"])

    # 7. Doshas & Yogas
    mangal_dosha = check_mangal_dosha(astro["planets"], astro["ascendant"]["sign_index"])
    sade_sati = check_sade_sati(astro["planets"]["Moon"]["sign_index"])
    kaal_sarp = check_kaal_sarp_dosha(astro["planets"], astro["ascendant"]["sign_index"])
    yogas = evaluate_yogas(astro["planets"], astro["ascendant"]["sign_index"])

    from .narrative import generate_narrative_insights
    narrative = generate_narrative_insights(astro["ascendant"], astro["planets"])

    from .purusharthas import compute_purusharthas, compute_elemental_geometry, compute_jaimini_atmakaraka
    sav_by_house = ashtakavarga["sarvashtakavarga"]["by_house"]
    purusharthas = compute_purusharthas(sav_by_house)
    elemental_geometry = compute_elemental_geometry(astro["planets"], astro["ascendant"])
    jaimini_karakas = compute_jaimini_atmakaraka(astro["planets"])

    # 8. Hidden signatures, lifetime milestones and orbital seed
    signatures = compute_signatures(astro["ascendant"], astro["planets"], vargas,
                                    astro["ayanamsa_value"], year)
    life_events = compute_life_events(
        astro["julian_day"], astro["planets"], astro["planets"]["Moon"]["sign_index"],
        signatures["bhrigu_bindu"]["longitude"], tz_offset,
        ayanamsa_name=ayanamsa, node_type=node_type
    )
    heliocentric = compute_heliocentric(astro["julian_day"])
    strength = compute_strength(astro["planets"], astro["ascendant"], astro["mc_longitude"],
                                vargas, ashtakavarga)

    return {
        "engine_version": ENGINE_VERSION,
        "name": name,
        "gender": gender,
        "birth_input": {
            "year": year, "month": month, "day": day,
            "hour": hour, "minute": minute, "second": second,
            "lat": lat, "lon": lon, "tz_offset": tz_offset,
            "place": place, "ayanamsa": ayanamsa, "node_type": node_type
        },
        "julian_day": astro["julian_day"],
        "ayanamsa_name": astro["ayanamsa_name"],
        "ayanamsa_value": astro["ayanamsa_value"],
        "ayanamsa_dms": astro["ayanamsa_dms"],
        "sidereal_time": astro["sidereal_time"],
        "ascendant": astro["ascendant"],
        "planets": astro["planets"],
        "panchang": panchang,
        "vargas": vargas,
        "chalit": chalit,
        "dashas": dashas,
        "ashtakavarga": ashtakavarga,
        "mangal_dosha": mangal_dosha,
        "sade_sati": sade_sati,
        "kaal_sarp": kaal_sarp,
        "yogas": yogas,
        "narrative": narrative,
        "purusharthas": purusharthas,
        "elemental_geometry": elemental_geometry,
        "jaimini_karakas": jaimini_karakas,
        "signatures": signatures,
        "life_events": life_events,
        "heliocentric": heliocentric,
        "strength": strength
    }
