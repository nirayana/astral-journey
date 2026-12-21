"""Nirayana adapter for the independent Python golden fixture generator only."""

from pathlib import Path
import nirayana

# Bodies, as the engine names them
SUN, MOON, MERCURY, VENUS, MARS, JUPITER, SATURN, URANUS, NEPTUNE, PLUTO = range(10)
MEAN_NODE, TRUE_NODE = 10, 11
ECL_NUT = -1

BODY_NAMES = {SUN: "sun", MOON: "moon", MERCURY: "mercury", VENUS: "venus", MARS: "mars",
              JUPITER: "jupiter", SATURN: "saturn", URANUS: "uranus", NEPTUNE: "neptune",
              PLUTO: "pluto", MEAN_NODE: "mean_node", TRUE_NODE: "true_node"}

# Flags
FLG_HELCTR, FLG_TRUEPOS, FLG_J2000, FLG_NONUT = 8, 16, 32, 64
FLG_SPEED, FLG_EQUATORIAL, FLG_SIDEREAL = 256, 2048, 64 * 1024

CALC_RISE, CALC_SET = 1, 2
BIT_DISC_CENTER, BIT_NO_REFRACTION = 256, 512

ECL_CENTRAL, ECL_NONCENTRAL, ECL_TOTAL, ECL_ANNULAR = 1, 2, 4, 8
ECL_PARTIAL, ECL_ANNULAR_TOTAL, ECL_PENUMBRAL = 16, 32, 64

SIDM_FAGAN_BRADLEY, SIDM_LAHIRI, SIDM_RAMAN, SIDM_KRISHNAMURTI, SIDM_YUKTESHWAR = 0, 1, 3, 5, 7
AYANAMSA_NAMES = {SIDM_FAGAN_BRADLEY: "fagan_bradley", SIDM_LAHIRI: "lahiri", SIDM_RAMAN: "raman",
                  SIDM_KRISHNAMURTI: "krishnamurti", SIDM_YUKTESHWAR: "yukteshwar"}

version = "nirayana-shim"

_state = {"ayanamsa": "lahiri", "ephemeris": None, "delta_t": nirayana.DefaultDeltaT()}


def set_kernel(path):
    _state["ephemeris"] = nirayana.Ephemeris(path)


def set_ephe_path(path):        # the engine may call this; the kernel is set separately
    pass


def set_sid_mode(code, t0=0.0, ayan_t0=0.0):
    _state["ayanamsa"] = AYANAMSA_NAMES.get(code, "lahiri")


def _instant(jd):
    return nirayana.Instant(nirayana.JulianDate.from_value(jd), delta_t=_state["delta_t"])


def _zodiac(flags):
    if not flags & FLG_SIDEREAL:
        return None
    return {"kind": "sidereal", "ayanamsa": _state["ayanamsa"], "anchor_mode": "reference_j2000"}


def julday(year, month, day, hour=0.0, calendar=1):
    system = "gregorian" if calendar else "julian"
    return nirayana.CalendarDate(year, month, day, hour, system).to_julian_date().value


def revjul(jd, calendar=1):
    system = "gregorian" if calendar else "julian"
    date = nirayana.JulianDate.from_value(jd).to_calendar(system)
    return (date.year, date.month, date.day, date.hour)


def day_of_week(jd):
    value = nirayana.JulianDate.from_value(jd).day_of_week
    return value() if callable(value) else value


def deltat(jd):
    return _state["delta_t"].seconds(nirayana.JulianDate.from_value(jd)) / 86400.0


def calc_ut(jd, body, flags=0):
    if body == ECL_NUT:
        raise NotImplementedError("obliquity/nutation request is not used by this engine")
    position = _state["ephemeris"].position(
        BODY_NAMES[body], _instant(jd), zodiac=_zodiac(flags),
        origin="heliocentric" if flags & FLG_HELCTR else "geocentric",
        frame="equatorial" if flags & FLG_EQUATORIAL else "ecliptic")
    values = (position.longitude, position.latitude, position.distance,
              position.longitude_speed, position.latitude_speed, position.distance_speed)
    return values, flags


def houses_ex(jd, lat, lon, hsys=b"W", flags=0):
    result = nirayana.angles(_instant(jd), latitude=lat, longitude=lon, zodiac=_zodiac(flags))
    ascendant, mc = result.ascendant, result.mc
    first = (int(ascendant // 30)) * 30.0
    cusps = tuple((first + 30.0 * index) % 360.0 for index in range(12))
    ascmc = (ascendant, mc, result.armc, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
    return cusps, ascmc


def sidtime(jd):
    return nirayana.sidereal_time(_instant(jd), kind="apparent")


def get_ayanamsa_ut(jd):
    definition = nirayana.Ayanamsa(_state["ayanamsa"], anchor_mode="reference_j2000")
    return definition.degrees(_instant(jd))


def rise_trans(jd, body, rsmi, geopos, atpress=0.0, attemp=0.0, flags=0):
    """The engine's calls all use the inherited defaults: upper limb with refraction."""
    longitude, latitude, elevation = geopos[0], geopos[1], geopos[2] if len(geopos) > 2 else 0.0
    options = nirayana.EventOptions(
        disc="center" if rsmi & BIT_DISC_CENTER else "upper_limb",
        refraction="none" if rsmi & BIT_NO_REFRACTION else "bennett",
        pressure_hpa=atpress or 1013.25, temperature_c=attemp)
    observer = nirayana.Observer(latitude, longitude, elevation)
    finder = _state["ephemeris"].next_rise if rsmi & CALC_RISE else _state["ephemeris"].next_set
    result = finder("sun" if body == SUN else BODY_NAMES[body], _instant(jd), observer,
                    window_days=2.0, options=options, delta_t=_state["delta_t"])
    if result.status == "event":
        return 0, (result.time.ut.value,) + (0.0,) * 9
    return -2, (0.0,) * 10       # the engine treats -2 as "does not happen"


def _eclipse(kind, jd):
    """The engine asks for "the next eclipse, whenever it is"; Nirayana requires a bounded
    window of at most 370 days, so step through windows until one turns up. Eclipses come
    at least twice a year, so this almost always resolves on the first step."""
    finder = (_state["ephemeris"].next_solar_eclipse if kind == "solar"
              else _state["ephemeris"].next_lunar_eclipse)
    event, cursor = None, jd
    for _ in range(4):
        event = finder(_instant(cursor), window_days=370.0, delta_t=_state["delta_t"])
        if event is not None:
            break
        cursor += 370.0
    if event is None:
        return 0, (0.0,) * 10
    bits = {"total": ECL_TOTAL, "annular": ECL_ANNULAR, "hybrid": ECL_ANNULAR_TOTAL,
            "partial": ECL_PARTIAL, "penumbral": ECL_PENUMBRAL}[event.kind]
    return bits, (event.time.ut.value,) + (0.0,) * 9


def sol_eclipse_when_glob(jd, flags=0, ecltype=0, backwards=False):
    return _eclipse("solar", jd)


def lun_eclipse_when(jd, flags=0, ecltype=0, backwards=False):
    return _eclipse("lunar", jd)


set_kernel(str(Path(__file__).resolve().parents[2] / "ios/AstralKit/Sources/AstralEngine/Resources/de440s.bsp"))
