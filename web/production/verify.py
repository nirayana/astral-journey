"""Test the public release with a fictional chart, never a private fixture."""
import json
from concurrent.futures import ThreadPoolExecutor
import subprocess
import sys
from urllib.request import Request, urlopen
from urllib.error import HTTPError
from pathlib import Path

root = Path(__file__).resolve().parents[2]
base = sys.argv[1].rstrip("/")
sample = dict(year=1995, month=5, day=12, hour=7, minute=35, second=0,
              lat=18.5196, lon=73.8554, tz_offset=5.5, time_zone="Asia/Kolkata",
              ayanamsa="lahiri", node_type="mean")


def get(path, body=None, expected=200):
    request = Request(base + path)
    if body is not None:
        request.add_header("Content-Type", "application/json")
        request.data = json.dumps(body).encode()
    try:
        with urlopen(request, timeout=42) as response:
            result = response.read()
            status = response.status
            if path.startswith("/api/"):
                assert "no-store" in response.headers.get("Cache-Control", ""), path
    except HTTPError as exc:
        status, result = exc.code, exc.read()
    assert status == expected, (path, status)
    if status == 200 and path.startswith("/api/"):
        return json.loads(result)
    return result


def compare_native(birth, data):
    native = json.loads(subprocess.check_output([root / "build/web/release/BirthChart", "birth-chart"],
                                                input=json.dumps(birth).encode()))
    assert len(data["vargas"]) == 16 and data["vargas"] == native["vargas"]
    assert set(data["planets"]) == set(native["planets"])
    differences = [abs(data["ascendant"]["longitude"] - native["ascendant"]["longitude"])]
    for name, planet in native["planets"].items():
        differences.append(abs(data["planets"][name]["longitude"] - planet["longitude"]))
    assert max(differences) < 1e-7, differences
    print("Native comparison", data["ascendant"]["longitude"], "D9",
          data["vargas"]["D9"]["houses"]["1"]["sign"], "max error (deg)", max(differences), flush=True)


def check_boundaries():
    # High-latitude summer solstice fixture and the two seconds spanning its next D9 change.
    polar = dict(year=2001, month=6, day=21, hour=12, minute=0, second=0, lat=69.6492,
                 lon=18.9553, tz_offset=2, time_zone="Europe/Oslo", ayanamsa="raman", node_type="mean")
    for minute, second, expected in [(0, 0, "Capricorn"), (11, 42, "Capricorn"), (11, 43, "Aquarius")]:
        birth = dict(polar, minute=minute, second=second)
        chart = get("/api/calculate", birth)
        compare_native(birth, chart)
        assert chart["vargas"]["D9"]["houses"]["1"]["sign"] == expected
    diana = dict(year=1961, month=7, day=1, hour=19, minute=45, second=0, lat=52 + 50/60,
                 lon=0.5, time_zone="Europe/London", ayanamsa="lahiri", node_type="mean")
    chart = get("/api/calculate", diana)
    assert chart["birth_input"]["tz_offset"] == 1
    compare_native(dict(diana, tz_offset=1), chart)


def test(item):
    operation, payload, key = item
    data = get("/api/" + operation, payload)
    assert data.get(key), (operation, key)
    if operation == "calculate":
        compare_native(sample, data)
        assert "is_337_valid" in data["ashtakavarga"]["sarvashtakavarga"]
    print(operation, "ok", flush=True)


if __name__ == "__main__":
    for path in ["/", "/chart"]:
        html = get(path)
        assert b"AstralEngine powered by Nirayana" in html and b"1988" not in html
    assert get("/api/health")["ephemeris"] == "Nirayana"
    assert get("/api/cities?q=Pune")[0]["time_zone"] == "Asia/Kolkata"
    assert get("/api/offset", dict(year=2020, month=7, day=2, hour=12, minute=30,
                                  time_zone="Europe/London"))["tz_offset"] == 1
    get("/api/offset", dict(year=2020, month=3, day=29, hour=1, minute=30, time_zone="Europe/London"), 400)
    get("/api/local-default", expected=404)
    get("/api/birth-chart", dict(sample,day=32), 400)
    get("/runtime/BirthChart", expected=404)
    check_boundaries()
    jobs = [
        ("calculate",sample,"vargas"), ("birth-chart",sample,"ascendant"),
        ("reading",sample,"topics"), ("strength",sample,"houses"),
        ("daily",dict(sample,moon_nakshatra_index=1,moon_sign_index=3,days=365),"calendar"),
        ("almanac",sample,"rising"), ("transit-snapshot",sample,"sky_chart"),
        ("solar-return",dict(sample,return_year=2027),"chart"),
        ("alerts",dict(sample,days=365),"alerts"),
        ("sensitivity",dict(sample,window_minutes=30),"factors"),
        ("matching",dict(boy=sample,girl=dict(sample,day=7)),"matching"),
        ("transits",sample,"transits")
    ]
    with ThreadPoolExecutor(max_workers=3) as workers:
        list(workers.map(test,jobs))
    print("Verified", base, flush=True)
