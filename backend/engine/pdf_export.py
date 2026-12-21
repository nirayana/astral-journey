"""
High-quality PDF Kundli report generation using ReportLab.
Produces structured, printable, and downloadable Vedic astrology dossiers.
"""

import io
from html import escape
from datetime import datetime
from reportlab.lib.pagesizes import A4
from reportlab.lib import colors
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.platypus import (
    SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, PageBreak, KeepTogether
)

# Colors
MAROON = colors.HexColor("#687D61")
GOLD = colors.HexColor("#A6B494")
DARK_BLUE = colors.HexColor("#4A5D44")
LIGHT_GOLD = colors.HexColor("#F5F3EF")
ALT_ROW = colors.HexColor("#FAF9F6")
BORDER_COLOR = colors.HexColor("#C6C2B6")


def generate_kundli_pdf(data: dict) -> io.BytesIO:
    """
    Generates a multi-page PDF Kundli report from the calculated chart data.
    Returns a BytesIO stream containing the PDF binary.
    """
    buffer = io.BytesIO()
    doc = SimpleDocTemplate(
        buffer,
        pagesize=A4,
        rightMargin=36,
        leftMargin=36,
        topMargin=36,
        bottomMargin=36
    )

    styles = getSampleStyleSheet()
    
    title_style = ParagraphStyle(
        "VedicTitle",
        parent=styles["Heading1"],
        fontName="Times-Bold",
        fontSize=20,
        leading=24,
        textColor=MAROON,
        alignment=1
    )
    
    subtitle_style = ParagraphStyle(
        "VedicSubtitle",
        parent=styles["Normal"],
        fontName="Helvetica",
        fontSize=10,
        leading=14,
        textColor=DARK_BLUE,
        alignment=1
    )

    section_style = ParagraphStyle(
        "VedicSection",
        parent=styles["Heading2"],
        fontName="Times-Bold",
        fontSize=12,
        leading=16,
        textColor=MAROON,
        spaceBefore=12,
        spaceAfter=6
    )

    cell_style = ParagraphStyle(
        "CellText",
        parent=styles["Normal"],
        fontName="Helvetica",
        fontSize=8.5,
        leading=11,
        textColor=DARK_BLUE
    )

    cell_bold = ParagraphStyle(
        "CellBold",
        parent=styles["Normal"],
        fontName="Times-Bold",
        fontSize=8.5,
        leading=11,
        textColor=DARK_BLUE
    )

    header_cell = ParagraphStyle(
        "HeaderCell",
        parent=styles["Normal"],
        fontName="Times-Bold",
        fontSize=8.5,
        leading=11,
        textColor=colors.white
    )

    story = []

    # Title & Header
    person_name = escape(data.get("name", "Vedic Native").upper())
    birth_info = data.get("birth_input", {})
    dob_str = f"{birth_info.get('day', 1):02d}/{birth_info.get('month', 1):02d}/{birth_info.get('year', 2000)}"
    tob_str = f"{birth_info.get('hour', 12):02d}:{birth_info.get('minute', 0):02d}:{birth_info.get('second', 0):02d}"
    place_str = escape(birth_info.get("place", "Unknown Place"))
    coords_str = f"Lat: {birth_info.get('lat', 0.0):.2f}°, Lon: {birth_info.get('lon', 0.0):.2f}° (UTC{birth_info.get('tz_offset', 5.5):+g})"

    story.append(Paragraph("॥ श्री गणेशाय नमः ॥", subtitle_style))
    story.append(Paragraph(f"JANAM KUNDLI - {person_name}", title_style))
    story.append(Paragraph(f"Birth Details: {dob_str} at {tob_str} | {place_str} | {coords_str}", subtitle_style))
    story.append(Paragraph(f"Ayanamsa: {data.get('ayanamsa_name', 'Lahiri').capitalize()} ({data.get('ayanamsa_dms', '')}) | Sidereal Time: {data.get('sidereal_time', '')}", subtitle_style))
    story.append(Spacer(1, 10))

    # 1. Basic Panchanga & Avakahada
    story.append(Paragraph("1. PANCHANGA & AVAKAHADA CHAKRA", section_style))
    p_info = data.get("panchang", {})
    avak = p_info.get("avakahada", {})
    asc = data.get("ascendant", {})
    moon = data.get("planets", {}).get("Moon", {})

    panchang_rows = [
        [Paragraph("Tithi", cell_bold), Paragraph(p_info.get("tithi", {}).get("full_name", "-"), cell_style),
         Paragraph("Varna", cell_bold), Paragraph(avak.get("varna", "-"), cell_style)],
        [Paragraph("Vaar (Weekday)", cell_bold), Paragraph(f"{p_info.get('vaar', {}).get('name', '-')} ({p_info.get('vaar', {}).get('lord', '-')})", cell_style),
         Paragraph("Yoni", cell_bold), Paragraph(avak.get("yoni", "-"), cell_style)],
        [Paragraph("Nakshatra", cell_bold), Paragraph(f"{moon.get('nakshatra', '-')} (Pada {moon.get('pada', '-')})", cell_style),
         Paragraph("Gana", cell_bold), Paragraph(avak.get("gana", "-"), cell_style)],
        [Paragraph("Yoga", cell_bold), Paragraph(p_info.get("yoga", {}).get("name", "-"), cell_style),
         Paragraph("Nadi", cell_bold), Paragraph(avak.get("nadi", "-"), cell_style)],
        [Paragraph("Karana", cell_bold), Paragraph(p_info.get("karana", {}).get("name", "-"), cell_style),
         Paragraph("Vashya", cell_bold), Paragraph(avak.get("vashya", "-"), cell_style)],
        [Paragraph("Sunrise / Sunset", cell_bold), Paragraph(f"{p_info.get('sunrise', '-')} / {p_info.get('sunset', '-')}", cell_style),
         Paragraph("Paya", cell_bold), Paragraph(avak.get("paya", "-"), cell_style)],
        [Paragraph("Lagna (Ascendant)", cell_bold), Paragraph(f"{asc.get('sign', '-')} {asc.get('dms', '-')}", cell_style),
         Paragraph("Lucky Numbers", cell_bold), Paragraph(str(avak.get("lucky_numbers", "-")), cell_style)],
        [Paragraph("Rasi (Moon Sign)", cell_bold), Paragraph(f"{moon.get('sign', '-')} {moon.get('dms', '-')}", cell_style),
         Paragraph("Lucky Days", cell_bold), Paragraph(str(avak.get("lucky_days", "-")), cell_style)]
    ]

    p_table = Table(panchang_rows, colWidths=[110, 150, 110, 150])
    p_table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), LIGHT_GOLD),
        ("GRID", (0, 0), (-1, -1), 0.5, BORDER_COLOR),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
    ]))
    story.append(p_table)
    story.append(Spacer(1, 10))

    # 2. Planetary Positions Table
    story.append(Paragraph("2. PLANETARY POSITIONS (GRAHA STHITI)", section_style))
    planets_data = data.get("planets", {})

    planet_header = [
        Paragraph("Planet", header_cell),
        Paragraph("Rashi (Sign)", header_cell),
        Paragraph("Degree", header_cell),
        Paragraph("Motion", header_cell),
        Paragraph("Nakshatra", header_cell),
        Paragraph("Pada", header_cell),
        Paragraph("Sub-Lord", header_cell),
        Paragraph("House", header_cell),
        Paragraph("Dignity", header_cell)
    ]

    planet_rows = [planet_header]
    p_keys = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu", "Uranus", "Neptune", "Pluto"]

    for idx, p_key in enumerate(p_keys):
        if p_key not in planets_data:
            continue
        p = planets_data[p_key]
        motion = "Retrograde" if p.get("is_retrograde") else "Direct"
        if p.get("is_combust"):
            motion += " (Combust)"

        row = [
            Paragraph(p_key, cell_bold),
            Paragraph(p.get("sign", "-"), cell_style),
            Paragraph(p.get("dms", "-"), cell_style),
            Paragraph(motion, cell_style),
            Paragraph(p.get("nakshatra", "-"), cell_style),
            Paragraph(str(p.get("pada", "-")), cell_style),
            Paragraph(p.get("sub_lord", "-"), cell_style),
            Paragraph(f"H-{p.get('house', '-')}", cell_style),
            Paragraph(p.get("dignity", "-"), cell_style)
        ]
        planet_rows.append(row)

    pl_table = Table(planet_rows, colWidths=[55, 65, 70, 75, 75, 30, 50, 40, 60])
    pl_style = [
        ("BACKGROUND", (0, 0), (-1, 0), MAROON),
        ("GRID", (0, 0), (-1, -1), 0.5, BORDER_COLOR),
        ("TOPPADDING", (0, 0), (-1, -1), 3),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
    ]
    for r in range(1, len(planet_rows)):
        if r % 2 == 0:
            pl_style.append(("BACKGROUND", (0, r), (-1, r), ALT_ROW))
    pl_table.setStyle(TableStyle(pl_style))
    story.append(pl_table)
    story.append(Spacer(1, 10))

    # 3. Sarvashtakavarga (SAV) Points
    story.append(Paragraph("3. SARVASHTAKAVARGA (SAV) - TOTAL 337 POINTS", section_style))
    sav_data = data.get("ashtakavarga", {}).get("sarvashtakavarga", {})
    by_sign = sav_data.get("by_sign", [0]*12)

    sign_abbr = ["Ari", "Tau", "Gem", "Can", "Leo", "Vir", "Lib", "Sco", "Sag", "Cap", "Aqu", "Pis"]
    sav_h1 = [Paragraph(f"{s}", header_cell) for s in sign_abbr] + [Paragraph("Total", header_cell)]
    sav_r1 = [Paragraph(str(by_sign[i]), cell_bold) for i in range(12)] + [Paragraph(str(sum(by_sign)), cell_bold)]

    sav_table = Table([sav_h1, sav_r1], colWidths=[38]*12 + [44])
    sav_table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), DARK_BLUE),
        ("BACKGROUND", (0, 1), (-1, 1), LIGHT_GOLD),
        ("GRID", (0, 0), (-1, -1), 0.5, BORDER_COLOR),
        ("ALIGN", (0, 0), (-1, -1), "CENTER"),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
    ]))
    story.append(sav_table)
    story.append(Spacer(1, 10))

    # 4. Vimshottari Dasha Overview
    story.append(Paragraph("4. VIMSHOTTARI DASHA TIMELINE", section_style))
    dasha_info = data.get("dashas", {})
    cur_dasha = dasha_info.get("current_running", {})
    cur_str = f"Active Running Dasha: {cur_dasha.get('summary', 'N/A')} (MD ends {cur_dasha.get('md_end', '-')})" if cur_dasha else ""

    story.append(Paragraph(f"Birth Dasha Balance: {dasha_info.get('balance_at_birth', '-')} | {cur_str}", subtitle_style))
    story.append(Spacer(1, 4))

    dasha_header = [
        Paragraph("Mahadasha Lord", header_cell),
        Paragraph("Span (Years)", header_cell),
        Paragraph("Start Date", header_cell),
        Paragraph("End Date", header_cell),
        Paragraph("Status", header_cell)
    ]
    dasha_rows = [dasha_header]
    for md in dasha_info.get("mahadashas", []):
        st = "ACTIVE NOW" if md.get("is_active") else "Completed" if datetime.strptime(md["end_date"], "%d/%m/%Y") < datetime.now() else "Upcoming"
        dasha_rows.append([
            Paragraph(md.get("lord", "-"), cell_bold),
            Paragraph(str(md.get("duration_years", "-")), cell_style),
            Paragraph(md.get("start_date", "-"), cell_style),
            Paragraph(md.get("end_date", "-"), cell_style),
            Paragraph(st, cell_bold if md.get("is_active") else cell_style)
        ])

    d_table = Table(dasha_rows, colWidths=[110, 80, 110, 110, 110])
    d_style = [
        ("BACKGROUND", (0, 0), (-1, 0), MAROON),
        ("GRID", (0, 0), (-1, -1), 0.5, BORDER_COLOR),
        ("TOPPADDING", (0, 0), (-1, -1), 3),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
    ]
    for r in range(1, len(dasha_rows)):
        if "ACTIVE NOW" in dasha_rows[r][4].text:
            d_style.append(("BACKGROUND", (0, r), (-1, r), colors.HexColor("#E7EBE3")))
        elif r % 2 == 0:
            d_style.append(("BACKGROUND", (0, r), (-1, r), ALT_ROW))
    d_table.setStyle(TableStyle(d_style))
    story.append(d_table)
    story.append(Spacer(1, 10))

    # 5. Dosha & Major Yoga Analysis
    story.append(Paragraph("5. DOSHA & MAJOR YOGA ANALYSIS", section_style))
    mangal = data.get("mangal_dosha", {})
    sade = data.get("sade_sati", {})
    kaal = data.get("kaal_sarp", {})
    yogas = data.get("yogas", [])

    dosha_rows = [
        [Paragraph("Mangal (Kuja) Dosha", cell_bold), Paragraph(f"{mangal.get('severity', 'None')} - {mangal.get('summary', '')}", cell_style)],
        [Paragraph("Sade Sati Status", cell_bold), Paragraph(f"{sade.get('status', 'Inactive')} ({sade.get('phase', 'None')}): {sade.get('description', '')}", cell_style)],
        [Paragraph("Kaal Sarp Dosha", cell_bold), Paragraph(f"{kaal.get('type', 'None')}: {kaal.get('description', '')}", cell_style)]
    ]

    for yg in yogas[:4]:
        dosha_rows.append([
            Paragraph(f"Yoga: {yg.get('name', '')}", cell_bold),
            Paragraph(yg.get("description", ""), cell_style)
        ])

    dosha_table = Table(dosha_rows, colWidths=[140, 380])
    dosha_table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), LIGHT_GOLD),
        ("GRID", (0, 0), (-1, -1), 0.5, BORDER_COLOR),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
    ]))
    story.append(dosha_table)

    doc.build(story)
    buffer.seek(0)
    return buffer
