"""Loopback-only HTTP transport for the Swift chart executable. Python 3.9+."""

import argparse
import json
import subprocess
import unicodedata
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit
from zoneinfo import ZoneInfo

from backend.swift import ENGINE, ROOT, InputError, calculate

TYPES = {".js": "text/javascript", ".html": "text/html", ".css": "text/css",
         ".woff2": "font/woff2", ".png": "image/png", ".txt": "text/plain"}
STATIC = {"/" + str(path.relative_to(ROOT / "frontend")): path
          for path in (ROOT / "frontend").rglob("*") if path.suffix in TYPES and path.is_file()}
STATIC["/"] = STATIC["/index.html"]
STATIC["/chart"] = STATIC["/chart.html"]
STATIC["/logo.png"] = ROOT / "website/assets/icon-180.png"
STATIC["/favicon.ico"] = ROOT / "website/assets/favicon.png"
OPERATIONS = {"transit-snapshot", "reading", "solar-return", "almanac", "birth-chart", "calculate", "daily", "transits", "alerts", "sensitivity", "matching", "strength", "pdf", "offset"}


def fold(name):
    return "".join(c for c in unicodedata.normalize("NFD", name.casefold())
                   if not unicodedata.combining(c))


def places():
    # Same population-ordered offline GeoNames list as iOS.
    path = ROOT / "ios/AstralJourney/Resources/places.tsv"
    for line in path.read_text(encoding="utf-8").splitlines():
        name, alias, region, country, lat, lon, zone = line.split("\t")
        yield (fold(name), fold(alias)), dict(name=name, state=region, country=country,
                                              lat=float(lat), lon=float(lon), time_zone=zone)


PLACES = list(places())
ZONES = {city["time_zone"] for _, city in PLACES}


def cities(query):
    name, _, region = fold(query).partition(",")
    name, region = name.strip(), region.strip()
    matches = []
    if len(name) >= 2:
        for (key, alias), city in PLACES:
            if not (key.startswith(name) or alias.startswith(name)):
                continue
            if region and not any(fold(city[k]).startswith(region) for k in ("state", "country")):
                continue
            matches.append(city)
            if len(matches) == 8:
                break
    return matches


def resolve_offset(birth):
    # An explicit historical offset also disambiguates a repeated local hour.
    if "tz_offset" in birth:
        return
    if birth.get("time_zone") not in ZONES:
        raise InputError("Select a city or enter the UTC offset at birth.")
    zone = ZoneInfo(birth["time_zone"])
    local = datetime(birth["year"], birth["month"], birth["day"], birth["hour"],
                     birth["minute"], birth.get("second", 0))
    offsets = set()
    for fold_index in (0, 1):
        instant = local.replace(tzinfo=zone, fold=fold_index)
        back = instant.astimezone(timezone.utc).astimezone(zone)
        if back.replace(tzinfo=None) == local:
            offsets.add(instant.utcoffset())
    if not offsets:
        raise InputError("The clocks skipped this time. Check the local birth time.")
    if len(offsets) > 1:
        raise InputError("The clocks repeated this hour. Enter the UTC offset at birth in settings.")
    birth["tz_offset"] = offsets.pop().total_seconds() / 3600


class ChartHandler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass  # Do not log birth details or place searches.

    def reply(self, status, body, mime="application/json"):
        self.send_response(status)
        if mime.startswith("text/") or mime == "application/json":
            mime += "; charset=utf-8"
        self.send_header("Content-Type", mime)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Security-Policy", "default-src 'self'; img-src 'self' data:; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; "
                         "base-uri 'none'; frame-ancestors 'none'; form-action 'self'")
        self.end_headers()
        self.wfile.write(body)

    def error(self, status, message):
        self.reply(status, json.dumps({"error": message}).encode())

    def do_GET(self):
        url = urlsplit(self.path)
        if url.path == "/api/health":
            info = {"status": "ok", "engine_version": 3, "ephemeris": "Nirayana",
                    "timestamp": datetime.now(timezone.utc).isoformat()}
            self.reply(200, json.dumps(info).encode())
        elif url.path == "/api/transits":
            now = datetime.now(timezone.utc)
            moment = dict(year=now.year, month=now.month, day=now.day, hour=now.hour, minute=now.minute,
                          second=now.second, lat=28.6139, lon=77.209, tz_offset=0)
            self.reply(200, json.dumps(calculate("birth-chart", moment)).encode())
        elif url.path == "/api/cities":
            query = parse_qs(url.query).get("q", [""])[0]
            self.reply(200, json.dumps(cities(query)).encode())
        elif url.path in STATIC:
            path = STATIC[url.path]
            self.reply(200, path.read_bytes(), TYPES[path.suffix])
        else:
            self.error(404, "Unknown page.")

    def do_POST(self):
        operation = self.path.removeprefix("/api/")
        if operation not in OPERATIONS or not self.path.startswith("/api/"):
            return self.error(404, "Unknown endpoint.")
        if self.headers.get_content_type() != "application/json":
            return self.error(415, "Expected JSON.")
        invalid = "Check the birth date (1850–2049), time, coordinates and calculation settings."
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if not 0 < length <= 4096:
                return self.error(413, "Expected a small birth record.")
            birth = json.loads(self.rfile.read(length))
            if not isinstance(birth, dict):
                raise InputError(invalid)
            if operation == "matching":
                for key in ("boy", "girl"):
                    if not isinstance(birth.get(key), dict):
                        raise InputError(invalid)
                    resolve_offset(birth[key])
            else:
                resolve_offset(birth)
            if operation == "offset":
                return self.reply(200, json.dumps({"tz_offset": birth["tz_offset"]}).encode())
            if operation == "daily":
                start = datetime.strptime(birth["start"], "%Y-%m-%d") if "start" in birth else None
                if birth.get("time_zone") in ZONES:
                    zone = ZoneInfo(birth["time_zone"])
                    local = start.replace(hour=12, tzinfo=zone) if start else datetime.now(zone)
                    birth["tz_offset"] = local.utcoffset().total_seconds() / 3600
            if operation == "transit-snapshot" and "transit_tz_offset" not in birth and birth.get("transit_time_zone") in ZONES:
                zone = ZoneInfo(birth["transit_time_zone"])
                stamp = datetime.fromtimestamp(float(birth["as_of"]), tz=zone) if "as_of" in birth else datetime.now(zone)
                birth["transit_tz_offset"] = stamp.utcoffset().total_seconds() / 3600
            if operation == "pdf":
                from backend.engine import generate_kundli_pdf
                pdf = generate_kundli_pdf(calculate("calculate", birth))
                return self.reply(200, pdf.getvalue(), "application/pdf")
            result = calculate(operation, birth)
            if operation == "solar-return" and "return_tz_offset" not in birth and birth.get("return_time_zone") in ZONES:
                # Resolve the relocated clock at the return itself, including DST.
                zone = ZoneInfo(birth["return_time_zone"])
                local = datetime.fromtimestamp(result["instant"], tz=zone)
                offset = local.utcoffset().total_seconds() / 3600
                if offset != birth["tz_offset"]:
                    result = calculate(operation, dict(birth, return_tz_offset=offset))
        except InputError as exc:
            return self.error(400, str(exc))
        except (ValueError, TypeError, OverflowError, KeyError, RecursionError):
            return self.error(400, invalid)
        except ModuleNotFoundError:
            return self.error(503, "PDF export requires ReportLab.")
        except (OSError, RuntimeError, subprocess.TimeoutExpired):
            return self.error(503, "The local chart engine is unavailable.")
        self.reply(200, json.dumps(result).encode())


def run_server(port=8766):
    with ThreadingHTTPServer(("127.0.0.1", port), ChartHandler) as server:
        print(f"Astral Journey · http://127.0.0.1:{server.server_port}/", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8766)
    args = parser.parse_args()
    if not ENGINE.is_file():
        parser.error("Build the engine with swift build --package-path web --scratch-path build/web -c release")
    run_server(args.port)


if __name__ == "__main__":
    main()
