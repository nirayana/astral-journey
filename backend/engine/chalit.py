"""
Bhava Chalit (Sripati House System) engine.
Computes Bhava Madhyas (midpoints), Bhava Sandhis (boundaries/cusps),
and determines whether planets have shifted houses relative to the Rashi chart.
"""

from .ephemeris import ZODIAC_SIGNS, format_dms, to_dms


def circular_diff(deg1: float, deg2: float) -> float:
    """Returns the forward distance from deg1 to deg2 along the zodiac (0..360)."""
    return (deg2 - deg1) % 360.0


def circular_midpoint(deg1: float, deg2: float) -> float:
    """Returns the midpoint between deg1 and deg2 moving forward from deg1 to deg2."""
    diff = circular_diff(deg1, deg2)
    return (deg1 + diff / 2.0) % 360.0


def compute_bhava_chalit(lagna_deg: float, mc_deg: float, planets: dict) -> dict:
    """
    Computes Sripati Bhava Madhyas (midpoints) and Bhava Sandhis (boundaries).
    House 1 Madhya = Lagna
    House 10 Madhya = MC
    House 4 Madhya = MC + 180°
    House 7 Madhya = Lagna + 180°
    """
    lagna = lagna_deg % 360.0
    mc = mc_deg % 360.0
    ic = (mc + 180.0) % 360.0
    desc = (lagna + 180.0) % 360.0

    madhyas = [0.0] * 12

    # House 10 is MC, House 1 is Lagna
    madhyas[9] = mc       # House 10 (0-indexed: 9)
    madhyas[0] = lagna    # House 1 (0-indexed: 0)
    madhyas[3] = ic       # House 4
    madhyas[6] = desc     # House 7

    # Arc from MC (H10) to Lagna (H1) covers H10 -> H11, H11 -> H12, H12 -> H1
    arc_10_to_1 = circular_diff(mc, lagna)
    step_10_to_1 = arc_10_to_1 / 3.0
    madhyas[10] = (mc + step_10_to_1) % 360.0       # House 11
    madhyas[11] = (mc + 2.0 * step_10_to_1) % 360.0 # House 12

    # Arc from Lagna (H1) to IC (H4) covers H1 -> H2, H2 -> H3, H3 -> H4
    arc_1_to_4 = circular_diff(lagna, ic)
    step_1_to_4 = arc_1_to_4 / 3.0
    madhyas[1] = (lagna + step_1_to_4) % 360.0       # House 2
    madhyas[2] = (lagna + 2.0 * step_1_to_4) % 360.0 # House 3

    # Opposites
    madhyas[4] = (madhyas[10] + 180.0) % 360.0 # House 5 opposite H11
    madhyas[5] = (madhyas[11] + 180.0) % 360.0 # House 6 opposite H12
    madhyas[7] = (madhyas[1] + 180.0) % 360.0  # House 8 opposite H2
    madhyas[8] = (madhyas[2] + 180.0) % 360.0  # House 9 opposite H3

    # Sandhis (cusps/boundaries): Sandhi i is midpoint between Madhya i-1 and Madhya i
    sandhis = [0.0] * 12
    for i in range(12):
        prev_i = (i - 1) % 12
        sandhis[i] = circular_midpoint(madhyas[prev_i], madhyas[i])

    # Build house structures
    bhavas = []
    for i in range(12):
        h_num = i + 1
        start_deg = sandhis[i]
        mid_deg = madhyas[i]
        end_deg = sandhis[(i + 1) % 12]

        start_s = int(start_deg / 30)
        mid_s = int(mid_deg / 30)
        end_s = int(end_deg / 30)

        bhavas.append({
            "house": h_num,
            "start_deg": start_deg,
            "start_sign": ZODIAC_SIGNS[start_s],
            "start_dms": format_dms(start_deg % 30),
            "mid_deg": mid_deg,
            "mid_sign": ZODIAC_SIGNS[mid_s],
            "mid_dms": format_dms(mid_deg % 30),
            "end_deg": end_deg,
            "end_sign": ZODIAC_SIGNS[end_s],
            "end_dms": format_dms(end_deg % 30),
            "planets": []
        })

    # Place planets in Bhavas
    planet_bhavas = {}
    for p_name, p_info in planets.items():
        p_lon = p_info["longitude"]
        assigned_house = 1
        for i in range(12):
            start_deg = sandhis[i]
            end_deg = sandhis[(i + 1) % 12]
            # Check if p_lon falls in [start_deg, end_deg) along the circle
            arc_to_planet = circular_diff(start_deg, p_lon)
            arc_to_end = circular_diff(start_deg, end_deg)
            if arc_to_planet < arc_to_end:
                assigned_house = i + 1
                break

        rashi_house = p_info.get("house", assigned_house)
        shifted = (assigned_house != rashi_house)

        bhavas[assigned_house - 1]["planets"].append(p_name)
        planet_bhavas[p_name] = {
            "chalit_house": assigned_house,
            "rashi_house": rashi_house,
            "is_shifted": shifted
        }

    return {
        "bhavas": bhavas,
        "planet_chalit": planet_bhavas
    }
