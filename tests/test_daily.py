import math
import unittest
from datetime import datetime, timedelta, timezone
from unittest.mock import patch

from tools.nirayana_vectors import reference_sky as sky

from backend.engine.daily import (
    NAK_SPAN, UNIX_EPOCH_JD, _nakshatra_change, _sidereal_flags,
    compute_calendar, compute_daily, tara_for,
)
from backend.engine.ephemeris import NAKSHATRAS


class TestDayVerdict(unittest.TestCase):
    params = {
        "lat": 47.6062, "lon": -122.3321, "tz_offset": -7,
        "moon_nakshatra_index": 8, "moon_sign_index": 3, "days": 1,
    }

    def assert_verdict_matches(self, today, day):
        self.assertEqual(today["date"], day["date"])
        self.assertEqual(today["tara"], tara_for(day["nakshatra_index"], 8))
        self.assertEqual(today["tara"]["number"], day["tara"])
        self.assertEqual(today["tara"]["count"], day["tara_count"])
        self.assertEqual(today["chandra_bala"], {
            "house": day["chandra_house"], "good": day["chandra_good"],
        })
        self.assertEqual(today["level"], day["level"])

    def test_today_agrees_with_calendar_after_star_and_sign_changes(self):
        # Seattle at 22:00: a star change, a star/sign change and a sign-only change.
        for now, star_changed, sign_changed in [
            (datetime(2026, 10, 14, 5), True, False),
            (datetime(2026, 10, 9, 5), True, True),
            (datetime(2026, 10, 21, 5), False, True),
        ]:
            with self.subTest(now=now):
                data = compute_daily(self.params, now)
                today, day = data["today"], data["calendar"][0]
                self.assert_verdict_matches(today, day)
                self.assertEqual(today["moon"]["nakshatra"] != day["nakshatra"], star_changed)
                self.assertEqual(today["moon"]["sign"] != day["moon_sign"], sign_changed)

    def test_predawn_uses_previous_vedic_day(self):
        data = compute_daily(self.params, datetime(2026, 10, 14, 9))  # Seattle 02:00
        self.assertEqual(data["today"]["date"], "2026-10-13")
        self.assert_verdict_matches(data["today"], data["calendar"][0])
        self.assertEqual(data["today"]["moon"]["nakshatra"], "Anuradha")
        self.assertEqual(data["calendar"][0]["nakshatra"], "Vishakha")

    def test_custom_calendar_start_does_not_change_today(self):
        now = datetime(2026, 10, 14, 5)
        expected = compute_daily(self.params, now)["today"]
        for start, days in [("2026-01-01", 3), ("2026-10-12", 3), ("2026-11-01", 1)]:
            with self.subTest(start=start):
                data = compute_daily({**self.params, "start": start, "days": days}, now)
                self.assertEqual(data["calendar"][0]["date"], start)
                self.assertEqual(data["today"], expected)
                day = compute_calendar(
                    datetime.fromisoformat(expected["date"]).date(), 1,
                    47.6062, -122.3321, -7, 8, 3,
                )[0]
                self.assert_verdict_matches(data["today"], day)

    def test_change_time_matches_brute_force_minute_scan(self):
        for now in [datetime(2026, 10, 13, 20), datetime(2026, 8, 31, 20),
                    datetime(2026, 10, 21, 20), datetime(2026, 10, 24, 20)]:
            with self.subTest(now=now):
                data = compute_daily(self.params, now)
                today, day = data["today"], data["calendar"][0]
                flags = _sidereal_flags("lahiri")
                first_minute = math.ceil(today["sunrise"]["start"] / 60000) * 60000
                scanned = None
                for minute in range(first_minute, today["next_sunrise"]["start"], 60000):
                    jd = UNIX_EPOCH_JD + minute / 86400000.0
                    moon = sky.calc_ut(jd, sky.MOON, flags)[0][0] % 360.0
                    nak = int(moon / NAK_SPAN)
                    if nak != day["nakshatra_index"]:
                        scanned = (minute, nak)
                        break
                change = today["nakshatra_change"]
                if scanned is None:
                    self.assertIsNone(change)
                else:
                    minute, nak = scanned
                    self.assertEqual(change["at"], minute)
                    self.assertEqual(change["nakshatra"], NAKSHATRAS[nak])
                    self.assertEqual(change["tara"], tara_for(nak, 8))
                    local = datetime.fromtimestamp(minute / 1000, timezone.utc) + timedelta(hours=-7)
                    self.assertEqual(change["at_label"], local.strftime("%H:%M"))

    def test_change_is_retained_after_it_occurs(self):
        after = compute_daily(self.params, datetime(2026, 10, 14, 5))["today"]
        change = after["nakshatra_change"]
        before_time = datetime.fromtimestamp((change["at"] - 60000) / 1000, timezone.utc)
        before = compute_daily(self.params, before_time.replace(tzinfo=None))["today"]
        self.assertEqual(before["nakshatra_change"], change)
        self.assertEqual(before["tara"], after["tara"])
        self.assertEqual(before["level"], after["level"])
        self.assertNotEqual(before["moon"]["nakshatra"], after["moon"]["nakshatra"])

    def test_two_changes_keep_the_first(self):
        first = compute_daily(self.params, datetime(2026, 10, 24, 20))["today"]
        end = datetime.fromtimestamp((first["next_sunrise"]["start"] - 1000) / 1000, timezone.utc)
        last = compute_daily(self.params, end.replace(tzinfo=None))["today"]
        self.assertEqual(first["nakshatra_change"]["nakshatra"], "Revati")
        self.assertEqual(last["moon"]["nakshatra"], "Ashwini")
        self.assertEqual(first["nakshatra_change"], last["nakshatra_change"])

    def test_change_just_before_sunrise_stays_in_the_day(self):
        sunrise, next_sunrise = UNIX_EPOCH_JD, UNIX_EPOCH_JD + 1
        crossing_seconds = 86400 - 20

        def moon(jd, body, flags):
            longitude = 10 + (jd - sunrise) * 86400 * (NAK_SPAN - 10) / crossing_seconds
            return ([longitude], 0)

        with patch("backend.engine.daily.sky.calc_ut", side_effect=moon):
            change = _nakshatra_change(sunrise, next_sunrise, 0, 8, 0)
        self.assertEqual(change["nakshatra"], "Bharani")
        self.assertAlmostEqual(change["at"], crossing_seconds * 1000, delta=1000)
        self.assertLess(change["at"], 86400000)


if __name__ == "__main__":
    unittest.main()
