"""Application entry points. The separate Python oracle is only for fixture generation."""
from datetime import timezone
from backend.swift import calculate
from .cities import search_cities, CITIES_DB

ENGINE_VERSION = 3


def calculate_full_kundli(params):
    return calculate("calculate", params)


def compute_daily(params, now_utc=None):
    if now_utc is not None:
        params = dict(params, as_of=now_utc.replace(tzinfo=timezone.utc).timestamp())
    return calculate("daily", params)


def compute_sensitivity(params, window_minutes=60):
    return calculate("sensitivity", dict(params, window_minutes=window_minutes))


def compute_alerts(chart, days=365):
    return calculate("alerts", dict(chart["birth_input"], days=days))


def compute_guna_milan(a, b):
    return calculate("matching", {"boy": a["birth_input"], "girl": b["birth_input"]})["matching"]


def generate_kundli_pdf(chart):
    from .pdf_export import generate_kundli_pdf as render
    return render(chart)
