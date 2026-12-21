import Testing
@testable import AstralEngine

struct DailyTests {
    static let request = DailyRequest(lat: 47.6062, lon: -122.3321, tzOffset: -7,
                                      moonNakshatraIndex: 8, moonSignIndex: 3, days: 2)

    @Test func verdictStaysAtSunriseAfterTheMoonChanges() throws {
        let morning = AstralEngine.daily(Self.request, nowUTC: NaiveDateTime(2026, 10, 13, 19))
        let evening = AstralEngine.daily(Self.request, nowUTC: NaiveDateTime(2026, 10, 13, 23))
        let predawn = AstralEngine.daily(Self.request, nowUTC: NaiveDateTime(2026, 10, 14, 10))
        #expect(morning.today.moon?.nakshatra == "Vishakha")
        #expect(evening.today.moon?.nakshatra == "Anuradha")
        for daily in [morning, evening, predawn] {
            let day = try #require(daily.calendar.first)
            #expect(daily.today.date == "2026-10-13")
            #expect(daily.today.tara?.name == "Mitra")
            #expect(daily.today.tara?.number == day.tara)
            #expect(daily.today.chandraBala?.house == day.chandraHouse)
            #expect(daily.today.chandraBala?.good == day.chandraGood)
            #expect(daily.today.level == day.level)
            #expect(daily.today.nakshatraChange?.tara.name == "Parama Mitra")
        }
        #expect(morning.today.nakshatraChange == evening.today.nakshatraChange)
        #expect(morning.today.nakshatraChange == predawn.today.nakshatraChange)
        #expect(try #require(morning.today.nakshatraChange).at > morning.today.now)
        #expect(try #require(evening.today.nakshatraChange).at < evening.today.now)
    }

    @Test func calendarStartDoesNotChangeTodaysVerdict() {
        let now = NaiveDateTime(2026, 10, 13, 23)
        let normal = AstralEngine.daily(Self.request, nowUTC: now)
        var shifted = Self.request
        shifted.start = "2026-01-01"
        let past = AstralEngine.daily(shifted, nowUTC: now)
        #expect(past.calendar.first?.date == "2026-01-01")
        #expect(past.today == normal.today)
    }

    @Test("Nakshatra bisection matches a minute scan", arguments: [NaiveDateTime(2026, 10, 13, 23),
                                                                 NaiveDateTime(2026, 10, 21, 23),
                                                                 NaiveDateTime(2026, 8, 31, 23),
                                                                 NaiveDateTime(2026, 10, 24, 23)])
    func changeMatchesMinuteScan(now: NaiveDateTime) {
        Sky.serialized {
            let daily = AstralEngine.daily(Self.request, nowUTC: now)
            let today = daily.today
            let flags = Ayanamsa.flags(Self.request.ayanamsa)
            let rise = DailyTables.unixEpochJD + Double(today.sunrise.start) / 86_400_000
            let original = Int(pyMod(Sky.calc(rise, Sky.moon, flags)[0], 360) / Zodiac.nakshatraSpan)
            var minute = ((today.sunrise.start / 60_000) + 1) * 60_000
            var firstChange: Int?
            while minute < today.nextSunrise.start {
                let jd = DailyTables.unixEpochJD + Double(minute) / 86_400_000
                let nak = Int(pyMod(Sky.calc(jd, Sky.moon, flags)[0], 360) / Zodiac.nakshatraSpan)
                if nak != original { firstChange = minute; break }
                minute += 60_000
            }
            #expect(today.nakshatraChange?.at == firstChange)
            if let change = today.nakshatraChange {
                #expect(change.at > today.sunrise.start)
                #expect(change.at < today.nextSunrise.start)
                #expect(change.nakshatra == Zodiac.nakshatras[(original + 1) % 27])
                #expect(change.tara == taraFor(transit: (original + 1) % 27, natal: Self.request.moonNakshatraIndex))
                #expect(change.atLabel == clockLabel(DailyTables.unixEpochJD + Double(change.at) / 86_400_000,
                                                     tzOffset: Self.request.tzOffset))
                if now.components.month == 8 { #expect(original == 26) }
            } else { #expect(now.components.day == 21) }
        }
    }
}
