from datetime import datetime, timezone
from backend.engine.ephemeris import compute_chart

def calculate_transits(natal_data: dict = None, current_lat: float = 28.6139, current_lon: float = 77.2090, tz_offset: float = 5.5,
                       asc_sign_index: int = None, moon_sign_index: int = None, now_utc: datetime = None) -> dict:
    """
    Calculates current planetary positions (transits/gochar) and compares them to the natal chart.
    """
    # Work from UTC: the server's own clock zone has nothing to do with the chart's location.
    now_utc = now_utc or datetime.now(timezone.utc).replace(tzinfo=None)
    natal_data = natal_data or {}

    # Calculate current planetary positions
    transit_astro = compute_chart(
        year=now_utc.year, month=now_utc.month, day=now_utc.day,
        hour=now_utc.hour, minute=now_utc.minute, second=now_utc.second,
        lat=current_lat, lon=current_lon, tz_offset=0.0,
        ayanamsa_name="lahiri", node_type="mean"
    )
    
    transit_planets = transit_astro["planets"]
    natal_planets = natal_data.get("planets", {})
    natal_asc = natal_data.get("ascendant", {})
    
    natal_asc_sign = asc_sign_index if asc_sign_index is not None else natal_asc.get("sign_index", 1)
    natal_moon_sign = moon_sign_index if moon_sign_index is not None else natal_planets.get("Moon", {}).get("sign_index", 1)
    
    insights = []
    
    # Common transit checks (Moon-based Gochar is standard in Vedic)
    # 1. Sade Sati Check (Saturn transiting 12th, 1st, or 2nd from natal Moon)
    saturn_transit_sign = transit_planets["Saturn"]["sign_index"]
    moon_relative_saturn = (saturn_transit_sign - natal_moon_sign) % 12
    if moon_relative_saturn in [11, 0, 1]:  # 12th, 1st, 2nd from Moon
        phase = "Rising" if moon_relative_saturn == 11 else "Peak" if moon_relative_saturn == 0 else "Setting"
        insights.append(f"Saturn is in the {phase} phase of Sade Sati, counted from the natal Moon. This reading often favours a slower, steadier rhythm.")
        
    # 2. Jupiter transit from Moon (Benefic in 2, 5, 7, 9, 11)
    jupiter_transit_sign = transit_planets["Jupiter"]["sign_index"]
    moon_relative_jupiter = (jupiter_transit_sign - natal_moon_sign) % 12
    if moon_relative_jupiter in [1, 4, 6, 8, 10]:
        insights.append("Jupiter occupies a supportive house from the natal Moon in this reading. A wider horizon may appeal through learning and exploration.")
    elif moon_relative_jupiter == 7: # 8th house
        insights.append("Jupiter is transiting the 8th house from the natal Moon. This reading may favour looking beneath the surface of familiar assumptions.")
        
    # 3. Mars transit (Benefic in 3, 6, 11)
    mars_transit_sign = transit_planets["Mars"]["sign_index"]
    moon_relative_mars = (mars_transit_sign - natal_moon_sign) % 12
    if moon_relative_mars in [2, 5, 10]:
        insights.append("Mars occupies a supportive house from the natal Moon in this reading. Initiative may have the spark of a first attempt.")
        
    # Formatting the output
    transits = {}
    for p_name, p_data in transit_planets.items():
        if p_name in ["Uranus", "Neptune", "Pluto"]:
            continue
            
        transits[p_name] = {
            "sign": p_data["sign"],
            "sign_index": p_data["sign_index"],
            "dms": p_data["dms"],
            "retrograde": p_data["is_retrograde"],
            "house_from_asc": (p_data["sign_index"] - natal_asc_sign) % 12 + 1,
            "house_from_moon": (p_data["sign_index"] - natal_moon_sign) % 12 + 1
        }
        
    return {
        "timestamp": now_utc.isoformat() + "Z",
        "transits": transits,
        "insights": insights
    }
