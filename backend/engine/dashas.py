"""
Vimshottari Dasha calculation engine.
Calculates exact balance at birth, 120-year cycle, Mahadashas,
Antardashas (sub-periods), and Pratyantardashas (sub-sub-periods),
and identifies the current running dasha for any reference date.
"""

from datetime import datetime, timedelta

DASHA_ORDER = ["Ketu", "Venus", "Sun", "Moon", "Mars", "Rahu", "Jupiter", "Saturn", "Mercury"]

DASHA_YEARS = {
    "Ketu": 7,
    "Venus": 20,
    "Sun": 6,
    "Moon": 10,
    "Mars": 7,
    "Rahu": 18,
    "Jupiter": 16,
    "Saturn": 19,
    "Mercury": 17
}

DAYS_PER_YEAR = 365.2425  # Standard astronomical Gregorian average year


def format_date(dt: datetime) -> str:
    """Format datetime into standard DD/MM/YYYY."""
    return dt.strftime("%d/%m/%Y")


def compute_vimshottari_dasha(birth_dt: datetime, moon_longitude: float,
                              ref_date: datetime = None) -> dict:
    """
    Computes complete 120-year Vimshottari Dasha tree.
    """
    if ref_date is None:
        ref_date = datetime.now()

    nak_span = 360.0 / 27.0  # 13° 20'
    moon_lon = moon_longitude % 360.0
    nak_idx = int(moon_lon / nak_span)
    nak_deg = moon_lon % nak_span

    # Starting Mahadasha ruler based on Nakshatra
    start_lord = DASHA_ORDER[nak_idx % 9]
    start_lord_idx = DASHA_ORDER.index(start_lord)
    full_span_years = DASHA_YEARS[start_lord]

    # Balance remaining at birth
    fraction_remaining = (nak_span - nak_deg) / nak_span
    balance_years = fraction_remaining * full_span_years

    # Breakdown balance into Years, Months, Days
    b_y = int(balance_years)
    b_m_float = (balance_years - b_y) * 12.0
    b_m = int(b_m_float)
    b_d = round((b_m_float - b_m) * 30.4375)
    if b_d >= 30:
        b_d = 0
        b_m += 1
    if b_m >= 12:
        b_m = 0
        b_y += 1

    balance_str = f"{start_lord} {b_y}Y {b_m}M {b_d}D"

    # Build 120-year Mahadasha tree
    current_dt = birth_dt
    mahadashas = []
    current_running_dasha = None

    for i in range(9):
        md_lord = DASHA_ORDER[(start_lord_idx + i) % 9]
        if i == 0:
            md_duration_years = balance_years
        else:
            md_duration_years = float(DASHA_YEARS[md_lord])

        md_days = md_duration_years * DAYS_PER_YEAR
        md_start = current_dt
        md_end = md_start + timedelta(days=md_days)

        is_md_active = (md_start <= ref_date < md_end)

        # Calculate Antardashas within this Mahadasha
        # Sequence starts with md_lord
        antardashas = []
        md_lord_idx = DASHA_ORDER.index(md_lord)
        ad_current_dt = md_start

        for j in range(9):
            ad_lord = DASHA_ORDER[(md_lord_idx + j) % 9]
            ad_lord_years = DASHA_YEARS[ad_lord]

            # In full cycle, AD proportion = (MD_years * AD_years) / 120
            # For 1st partial dasha, we scale proportionally
            ad_duration_years = (md_duration_years * ad_lord_years) / float(DASHA_YEARS[md_lord]) * (float(DASHA_YEARS[md_lord]) * ad_lord_years / (120.0 * float(DASHA_YEARS[md_lord]))) if i == 0 else (float(DASHA_YEARS[md_lord]) * ad_lord_years) / 120.0

            # Scale correctly for first partial dasha
            if i == 0:
                fraction_of_full = md_duration_years / float(DASHA_YEARS[md_lord])
                ad_duration_years = ((float(DASHA_YEARS[md_lord]) * ad_lord_years) / 120.0) * fraction_of_full

            ad_days = ad_duration_years * DAYS_PER_YEAR
            ad_start = ad_current_dt
            ad_end = ad_start + timedelta(days=ad_days)
            if j == 8:
                ad_end = md_end  # ensure exact calendar closure

            is_ad_active = (ad_start <= ref_date < ad_end)

            # Calculate Pratyantardashas within active or requested Antardashas
            pratyantardashas = []
            ad_lord_idx = DASHA_ORDER.index(ad_lord)
            pd_current_dt = ad_start

            for k in range(9):
                pd_lord = DASHA_ORDER[(ad_lord_idx + k) % 9]
                pd_lord_years = DASHA_YEARS[pd_lord]
                pd_duration_years = (ad_duration_years * pd_lord_years) / 120.0
                pd_days = pd_duration_years * DAYS_PER_YEAR
                pd_start = pd_current_dt
                pd_end = pd_start + timedelta(days=pd_days)
                if k == 8:
                    pd_end = ad_end

                is_pd_active = (pd_start <= ref_date < pd_end)

                pratyantardashas.append({
                    "lord": pd_lord,
                    "start_date": format_date(pd_start),
                    "end_date": format_date(pd_end),
                    "is_active": is_pd_active
                })

                if is_pd_active and is_ad_active and is_md_active:
                    current_running_dasha = {
                        "mahadasha": md_lord,
                        "antardasha": ad_lord,
                        "pratyantardasha": pd_lord,
                        "summary": f"{md_lord} - {ad_lord} - {pd_lord}",
                        "md_end": format_date(md_end),
                        "ad_end": format_date(ad_end),
                        "pd_end": format_date(pd_end)
                    }

                pd_current_dt = pd_end

            antardashas.append({
                "lord": ad_lord,
                "duration_years": round(ad_duration_years, 3),
                "start_date": format_date(ad_start),
                "end_date": format_date(ad_end),
                "is_active": is_ad_active,
                "pratyantardashas": pratyantardashas
            })

            ad_current_dt = ad_end

        mahadashas.append({
            "lord": md_lord,
            "duration_years": round(md_duration_years, 2),
            "start_date": format_date(md_start),
            "end_date": format_date(md_end),
            "is_active": is_md_active,
            "antardashas": antardashas
        })

        current_dt = md_end

    return {
        "balance_at_birth": balance_str,
        "balance_years": round(balance_years, 3),
        "starting_lord": start_lord,
        "current_running": current_running_dasha,
        "mahadashas": mahadashas
    }
