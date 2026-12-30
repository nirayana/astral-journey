"""Exercise the actual HTTP-to-Swift path against the same frozen charts as iOS."""

import json
import threading
import unittest
from http.client import HTTPConnection
from http.server import ThreadingHTTPServer

from serve import ROOT, ChartHandler


class BirthChartTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), ChartHandler)
        cls.worker = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.worker.start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.worker.join()
        cls.server.server_close()

    def request(self, path, data=None, status=200):
        connection = HTTPConnection(*self.server.server_address, timeout=12)
        try:
            if data is None:
                connection.request("GET", path)
            else:
                connection.request("POST", path, json.dumps(data), {"Content-Type": "application/json"})
            result = connection.getresponse()
            body = json.loads(result.read())
            self.assertEqual(result.status, status, body.get("error") if isinstance(body, dict) else None)
            self.assertEqual(result.getheader("Cache-Control"), "no-store")
            return body
        finally:
            connection.close()

    def chart(self, birth, status=200):
        return self.request("/api/birth-chart", birth, status)

    def test_reference_charts(self):
        fixtures = ROOT / "ios/AstralKit/Tests/AstralEngineTests/Fixtures"
        for name in ("delhi_predawn", "kolkata_1905", "london_kp",
                     "new_york_tropical", "sydney", "tromso"):
            with self.subTest(name=name):
                reference = json.loads((fixtures / (name + ".json")).read_bytes())["kundli"]
                actual = self.chart(reference["birth_input"])
                self.assertEqual(actual["ephemeris"], "Nirayana")
                self.assertEqual(actual["vargas"]["D1"], reference["vargas"]["D1"])
                self.assertEqual(actual["vargas"]["D9"], reference["vargas"]["D9"])
                self.assertEqual(set(actual["planets"]), set(reference["planets"]))
                for body in ["ascendant", *actual["planets"]]:
                    a, b = (actual, reference) if body == "ascendant" else (actual["planets"], reference["planets"])
                    self.assertAlmostEqual(a[body]["longitude"], b[body]["longitude"], places=7)
                    for field in ("sign_index", "nakshatra", "pada", "dms"):
                        self.assertEqual(a[body][field], b[body][field])

    def test_cities_and_clock_changes(self):
        london = self.request("/api/cities?q=London%2C%20England")[0]
        self.assertEqual(london["time_zone"], "Europe/London")
        birth = dict(london, year=2020, month=7, day=1, hour=1, minute=30)
        self.assertEqual(self.chart(birth)["tz_offset"], 1)
        self.assertEqual(self.chart(dict(birth, month=1))["tz_offset"], 0)
        self.assertIn("skipped", self.chart(dict(birth, month=3, day=29), 400)["error"])
        repeated = dict(birth, month=10, day=25)
        self.assertIn("repeated", self.chart(repeated, 400)["error"])
        self.assertEqual(self.chart(dict(repeated, tz_offset=0))["tz_offset"], 0)

    def assert_node_aspects(self, chart, houses):
        for planet, offsets in (("Rahu", (5, 7, 9)), ("Ketu", ())):
            occupied = chart["planets"][planet]["house"]
            expected = sorted([(occupied, 0)] + [((occupied + aspect - 2) % 12 + 1, aspect) for aspect in offsets])
            actual = sorted((h["house"], i["aspect"]) for h in houses["houses"]
                            for i in h["influences"] if i["planet"] == planet)
            self.assertEqual(actual, expected, planet)

    def test_full_application_routes(self):
        fixture = ROOT / "ios/AstralKit/Tests/AstralEngineTests/Fixtures/delhi_predawn.json"
        expected = json.loads(fixture.read_bytes())["kundli"]
        b = expected["birth_input"]
        full = self.request("/api/calculate", b)
        self.assertEqual(full["vargas"], expected["vargas"])
        self.assertTrue(full["ashtakavarga"]["sarvashtakavarga"]["is_337_valid"])
        self.assertTrue(full["life_events"]["events"])
        self.assertIn("mahadashas", full["dashas"])
        self.assertIn("Moon", self.request("/api/transits", b)["transits"])
        daily = self.request("/api/daily", dict(b, days=3, start="2026-09-21",
                                             moon_sign_index=7, moon_nakshatra_index=17))
        self.assertEqual(len(daily["calendar"]), 3)
        self.assertEqual(daily["calendar"][0]["date"], "2026-09-21")
        self.assertIn("alerts", self.request("/api/alerts", dict(b, days=30)))
        self.assertTrue(self.request("/api/sensitivity", dict(b, window_minutes=30))["factors"])
        strength = self.request("/api/strength", b)
        self.assertEqual(len(strength["shadbala"]["planets"]), 7)
        self.assertEqual(len(strength["houses"]["houses"]), 12)
        self.assert_node_aspects(full, strength["houses"])
        pair = self.request("/api/matching", {"boy": b, "girl": dict(b, day=8)})
        self.assertEqual(pair["matching"]["max_score"], 36)
        self.assertTrue(pair["insights"]["findings"])
        reading = self.request("/api/reading", dict(b, time_accuracy="exact"))
        self.assertEqual(len(reading["parts"]), 4)
        self.assertTrue(reading["topics"])
        self.assertEqual(len(reading["shadbala"]["planets"]), 7)
        self.assert_node_aspects(full, reading["houses"])
        term = next(t["meaning"] for t in reading["glossary"] if t["term"] == "Aspect (drishti)")
        self.assertIn("5th, 7th and 9th", term)
        self.assertIn("Ketu aspects are not assigned", term)
        almanac = self.request("/api/almanac", dict(b, year=2026, month=12, day=20))
        self.assertEqual(len(almanac["choghadiya"]), 16)
        self.assertGreaterEqual(len(almanac["rising"]), 12)
        sr = self.request("/api/solar-return", dict(b, return_year=2026))
        self.assertEqual(sr["return_year"], 2026)
        self.assertIn(sr["muntha_house"], range(1, 13))
        ts = self.request("/api/transit-snapshot", b)
        self.assertIn("Moon", ts["transits"]["transits"])
        self.assertIn("D1", ts["sky_chart"]["vargas"])
        self.request("/api/matching", {"boy": b, "girl": {}}, 400)
        self.request("/api/alerts", dict(b, days=100000), 400)
        self.request("/api/daily", dict(b, start="2026-02-31"), 400)

    def test_reports_validation_and_time_zones(self):
        b = dict(year=1992, month=7, day=3, hour=8, minute=15, lat=18, lon=73, tz_offset=5.5)
        for change in (dict(return_tz_offset=25), dict(return_lon=45), dict(return_lat=-92)):
            self.request("/api/solar-return", dict(b, return_year=2027, **change), 400)
        solar = self.request("/api/solar-return", dict(b, return_year=2027, return_time_zone="Europe/London",
                                                       return_lat=51.5, return_lon=-0.12))
        self.assertEqual(solar["chart"]["birth_input"]["tz_offset"], 1)
        self.assertAlmostEqual(solar["chart"]["planets"]["Sun"]["longitude"],
                               self.chart(b)["planets"]["Sun"]["longitude"], places=4)
        self.request("/api/almanac", dict(b, lat=75), 400)
        day = self.request("/api/almanac", b)
        intervals = day["rising"]
        self.assertTrue(all(x["end"] == y["start"] for x, y in zip(intervals, intervals[1:])))
        self.assertEqual(len(day["windows"]["horas"]), 24)
        snapshot = self.request("/api/transit-snapshot", dict(b, ayanamsa="raman", node_type="true"))
        self.assertEqual(snapshot["sky_chart"]["ayanamsa_name"].lower(), "lahiri")
        self.request("/api/local-default", status=404)

    def test_invalid_births(self):
        birth = dict(year=2001, month=2, day=28, hour=18, minute=10, lat=20, lon=75, tz_offset=5.5)
        for change in (dict(year=1849), dict(year=2050), dict(day=29), dict(hour=24), dict(second=60),
                       dict(tz_offset=15), dict(tz_offset=None), dict(lat=91), dict(lon=-181),
                       dict(ayanamsa="unknown"), dict(node_type="unknown")):
            with self.subTest(change=change):
                self.assertIn("error", self.chart(dict(birth, **change), 400))
        self.chart({}, 400)
        self.request("/api/unknown", birth, 404)


if __name__ == "__main__":
    unittest.main()
