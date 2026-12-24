//
//  DayTests.swift
//  DailyFlightPlanTests
//

import Testing
import SwiftData
import Foundation
@testable import DailyFlightPlan

@Suite(.serialized)
@MainActor
struct DayTests {

    private func makeContext() throws -> ModelContext {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: PlanItem.self, PlanCategory.self, Day.self, configurations: config
        )
        return ModelContext(container)
    }

    @Test("A Day can be inserted, saved, and fetched back with its fields intact")
    func insertSaveFetch() throws {
        let context = try makeContext()
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 14))!
        context.insert(Day(date: date, flightName: "Deep Work", intention: "Ship the release"))
        try context.save()

        let days = try context.fetch(FetchDescriptor<Day>())
        #expect(days.count == 1)
        #expect(days.first?.flightName == "Deep Work")
        #expect(days.first?.intention == "Ship the release")
        #expect(days.first?.date == Calendar.current.startOfDay(for: date))
    }

    @Test("displayFlightNumber falls back to weekday + YYYYMMDD until a non-blank name is set",
          arguments: [("", "MON 20260615"), ("   ", "MON 20260615"), ("Deep Work", "Deep Work")])
    func displayFlightNumberFallsBackToDefault(entered: String, expected: String) {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 9))!
        let day = Day(date: date)
        day.setFlightName(entered)

        #expect(day.displayFlightNumber == expected)
    }

    @Test("The default flight number uses the Gregorian calendar and the given time zone's local day",
          arguments: [("UTC", "MON 20260615"), ("America/Los_Angeles", "MON 20260615"),
                      ("Asia/Tokyo", "TUE 20260616")])
    func defaultFlightNumberUsesGregorianInTimeZone(zoneID: String, expected: String) throws {
        // 2026-06-15 23:30 UTC, which is already June 16 in Tokyo.
        let instant = Date(timeIntervalSince1970: 1_781_566_200)
        let zone = try #require(TimeZone(identifier: zoneID))
        let calendar = Day.gregorianCalendar(in: zone)

        #expect(Day.defaultFlightNumber(for: instant, calendar: calendar) == expected)
    }

    @Test("A Buddhist calendar would give a different year, which the fixed Gregorian calendar avoids")
    func gregorianCalendarIgnoresRegionalCalendar() throws {
        let instant = Date(timeIntervalSince1970: 1_781_566_200)
        let zone = try #require(TimeZone(identifier: "UTC"))
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = zone

        #expect(buddhist.component(.year, from: instant) == 2569)
        #expect(Day.gregorianCalendar(in: zone).component(.year, from: instant) == 2026)
    }

    @Test("setFlightName caps the name at the maximum length")
    func flightNameIsCapped() {
        let day = Day(date: .now)
        day.setFlightName(String(repeating: "A", count: 100))

        #expect(day.flightName.count == Day.maxFlightNameLength)
    }

    @Test("Day normalizes its date to the start of the day, so any time of day maps to one row")
    func dateIsNormalized() {
        let morning = Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 8))!
        let evening = Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 21))!

        #expect(Day(date: morning).date == Day(date: evening).date)
    }

    @Test("Setters stamp modifiedAt, and isBlank reflects whether anything is customized",
          arguments: [("", "", true), ("  ", "\n", true), ("Deep Work", "", false), ("", "Ship it", false)])
    func settersAndIsBlank(flight: String, intention: String, expectedBlank: Bool) {
        let day = Day(date: .now)
        day.modifiedAt = Date(timeIntervalSinceReferenceDate: 0)
        day.setFlightName(flight)
        day.setIntention(intention)

        #expect(day.isBlank == expectedBlank)
        #expect(day.modifiedAt > Date(timeIntervalSinceReferenceDate: 0))
    }

    @Test("newest(for:in:) finds the row for the same calendar day, whatever the time of day")
    func newestMatchesSameDay() {
        let cal = Calendar.current
        let morning = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 8))!
        let evening = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 21))!
        let day = Day(date: morning)

        #expect(Day.newest(for: evening, in: [day]) === day)
    }

    @Test("newest(for:in:) is nil when no row is for that day",
          arguments: [[], [16], [14, 16]] as [[Int]])
    func newestIgnoresOtherDays(otherDays: [Int]) {
        let cal = Calendar.current
        let target = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 9))!
        let days = otherDays.map { Day(date: cal.date(from: DateComponents(year: 2026, month: 6, day: $0))!) }

        #expect(Day.newest(for: target, in: days) == nil)
    }

    @Test("newest(for:in:) picks the most recently modified row when a day has duplicates")
    func newestPicksLatestModified() {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 9))!
        let older = Day(date: date, flightName: "Older")
        let newer = Day(date: date, flightName: "Newer")
        older.modifiedAt = Date(timeIntervalSinceReferenceDate: 1_000)
        newer.modifiedAt = Date(timeIntervalSinceReferenceDate: 2_000)

        #expect(Day.newest(for: date, in: [newer, older]) === newer)
        #expect(Day.newest(for: date, in: [older, newer]) === newer)
    }
}
