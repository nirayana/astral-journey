"""
Who a tool call is about: a saved person, or birth details given inline.

People are saved locally (default ~/.astral/people.json, override with the
ASTRAL_DATA_DIR environment variable) so users never have to repeat their
birth details in a chat. Places are resolved against the engine's city list.
"""

import json
import os
import re
from datetime import date
from pathlib import Path
from typing import Literal, Optional

from pydantic import BaseModel, ConfigDict, Field

from backend.engine.cities import search_cities

# Countries in the city list that observe daylight saving somewhere
DST_COUNTRIES = {"USA", "Canada", "Australia", "United Kingdom", "New Zealand", "Germany", "France"}

# Off on a shared public server (--public), where nobody's birth data should be stored
PEOPLE_ENABLED = True

TimeAccuracy = Literal["exact", "approx", "unknown", "rectified"]


class Subject(BaseModel):
    """A chart subject: either `person` (a saved name) or birth details."""

    model_config = ConfigDict(str_strip_whitespace=True, extra="forbid")

    person: Optional[str] = Field(
        default=None,
        description="Name of a saved person (see astral_list_people). When given, the other fields are ignored.",
    )
    name: Optional[str] = Field(default=None, description="Display name for an unsaved chart, e.g. 'Asha'.")
    date: Optional[str] = Field(default=None, description="Birth date as YYYY-MM-DD, e.g. '1991-03-12'.")
    time: Optional[str] = Field(
        default=None,
        description="Local birth time, 24-hour HH:MM or HH:MM:SS, e.g. '06:40'. Use '12:00' if unknown.",
    )
    place: Optional[str] = Field(
        default=None,
        description="Birth city, e.g. 'Pune' or 'Agra, India'. Resolved to coordinates and time zone. "
                    "Use lat/lon/tz_offset instead for places not in the list.",
    )
    lat: Optional[float] = Field(default=None, ge=-90, le=90, description="Birth latitude in degrees (north positive).")
    lon: Optional[float] = Field(default=None, ge=-180, le=180, description="Birth longitude in degrees (east positive).")
    tz_offset: Optional[float] = Field(
        default=None, ge=-14, le=14,
        description="UTC offset in hours in force at the birth date and place, including daylight saving "
                    "(e.g. 5.5 for India, -4 for New York in summer).",
    )
    ayanamsa: Literal["lahiri", "krishnamurti", "raman", "tropical"] = Field(
        default="lahiri", description="Zodiac: 'lahiri' (standard Vedic), 'krishnamurti' (KP), 'raman' or 'tropical'.")
    node_type: Literal["mean", "true"] = Field(default="mean", description="Lunar node calculation.")


class SubjectError(ValueError):
    """Raised with a message the calling model can act on."""


def data_dir() -> Path:
    return Path(os.environ.get("ASTRAL_DATA_DIR", Path.home() / ".astral"))


def _people_file() -> Path:
    return data_dir() / "people.json"


def load_people() -> dict:
    path = _people_file()
    try:
        return json.loads(path.read_text())
    except FileNotFoundError:
        return {}
    except json.JSONDecodeError:
        # Keep an unreadable file aside rather than letting the next save overwrite it.
        path.replace(path.with_suffix(".unreadable.json"))
        return {}


def save_people(people: dict) -> None:
    """Birth details are personal: the folder and file are readable by this user only."""
    path = _people_file()
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        f.write(json.dumps(people, indent=2, sort_keys=True))
    tmp.replace(path)


def _key(name: str) -> str:
    return name.strip().lower()


def find_person(name: str) -> Optional[dict]:
    return load_people().get(_key(name))


def resolve_place(place: str) -> tuple:
    """Best city match for free text; returns (city, note)."""
    first = place.split(",")[0].strip()
    matches = search_cities(first, limit=10) or search_cities(place, limit=10)
    if not matches:
        raise SubjectError(
            f"No city matching '{place}' in the built-in list. Call astral_find_place to browse, "
            "or pass lat, lon and tz_offset directly.")
    exact = [c for c in matches if c["name"].lower() == first.lower()]
    city = (exact or matches)[0]
    note = ""
    if city["country"] in DST_COUNTRIES:
        note = (f"{city['country']} observes daylight saving: the standard offset UTC{city['tz']:+g} was used. "
                "If daylight saving applied on the birth date, pass tz_offset explicitly.")
    return city, note


def _parse_date(value: str) -> tuple:
    m = re.fullmatch(r"(\d{4})-(\d{1,2})-(\d{1,2})", value or "")
    if not m:
        raise SubjectError(f"Date '{value}' is not YYYY-MM-DD, e.g. '1995-05-12'.")
    y, mo, d = map(int, m.groups())
    if not 1850 <= y <= 2049:
        raise SubjectError(f"Date '{value}' is out of range (years 1850-2049).")
    try:
        date(y, mo, d)
    except ValueError:
        raise SubjectError(f"Date '{value}' does not exist on the calendar.")
    return y, mo, d


def _parse_time(value: str) -> tuple:
    m = re.fullmatch(r"(\d{1,2}):(\d{2})(?::(\d{2}))?", value or "")
    if not m:
        raise SubjectError(f"Time '{value}' is not 24-hour HH:MM, e.g. '10:51'. Use '12:00' if unknown.")
    h, mi, s = int(m.group(1)), int(m.group(2)), int(m.group(3) or 0)
    if not (0 <= h <= 23 and 0 <= mi <= 59 and 0 <= s <= 59):
        raise SubjectError(f"Time '{value}' is out of range.")
    return h, mi, s


def build_birth(name: str, date: str, time: str, place: Optional[str], lat: Optional[float],
                lon: Optional[float], tz_offset: Optional[float], ayanamsa: str, node_type: str) -> tuple:
    """Birth payload for the engine plus any notes about how inputs were resolved."""
    y, mo, d = _parse_date(date)
    h, mi, s = _parse_time(time)
    notes = []
    if lat is not None and lon is not None and tz_offset is not None:
        place_label = place or f"{lat:.2f}, {lon:.2f}"
    elif place:
        city, note = resolve_place(place)
        lat = city["lat"] if lat is None else lat
        lon = city["lon"] if lon is None else lon
        if tz_offset is None:
            tz_offset = city["tz"]
            if note:
                notes.append(note)
        place_label = f"{city['name']}, {city['state']}, {city['country']}"
        notes.append(f"Place resolved to {place_label} ({lat:.2f}°, {lon:.2f}°, UTC{tz_offset:+g}).")
    else:
        raise SubjectError("Give a birth place (city name) or lat, lon and tz_offset.")
    payload = {
        "name": name, "year": y, "month": mo, "day": d, "hour": h, "minute": mi, "second": s,
        "lat": float(lat), "lon": float(lon), "tz_offset": float(tz_offset), "place": place_label,
        "ayanamsa": ayanamsa, "node_type": node_type,
    }
    return payload, notes


def resolve_subject(subject: Subject) -> tuple:
    """Returns (payload, notes, time_accuracy)."""
    if subject.person:
        if not PEOPLE_ENABLED:
            raise SubjectError("Saved people are turned off on this server. Pass date, time and place instead.")
        saved = find_person(subject.person)
        if not saved:
            names = sorted(p["name"] for p in load_people().values())
            hint = f" Saved people: {', '.join(names)}." if names else " Nobody is saved yet."
            raise SubjectError(f"No saved person named '{subject.person}'.{hint} "
                               "Save one with astral_save_person, or pass date, time and place.")
        notes = []
        if saved.get("time_accuracy") in ("approx", "unknown"):
            notes.append(f"{saved['name']}'s birth time is {saved['time_accuracy']}: treat the Ascendant, houses "
                         "and divisional charts as provisional (see astral_get_birth_time_sensitivity).")
        return dict(saved["birth"]), notes, saved.get("time_accuracy", "exact")
    if not subject.date or not subject.time:
        raise SubjectError("Pass `person` (a saved name) or both `date` (YYYY-MM-DD) and `time` (HH:MM).")
    payload, notes = build_birth(subject.name or "Native", subject.date, subject.time, subject.place,
                                 subject.lat, subject.lon, subject.tz_offset, subject.ayanamsa, subject.node_type)
    return payload, notes, "exact"
