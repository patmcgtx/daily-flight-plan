//
//  Day.swift
//  DailyFlightPlan
//
import SwiftData
import Foundation

/// Per-calendar-day details the user can customize: the day's flight name and its intention.
///
/// Rows are created lazily the first time the user edits either field, so most days have no
/// `Day` at all. Items are matched to a day by date, not by a relationship, which keeps this
/// model free of CloudKit's relationship/inverse requirements. CloudKit also forbids unique
/// constraints, so two devices can each create a row for the same date — see
/// `ModelContainer.deduplicateDays(in:)`.
@Model
class Day {

    /// Start-of-day of the calendar day this row describes. Always normalized via `normalized(_:)`.
    var date: Date = Date()

    /// The user's custom flight name. Empty means "use the default `<WEEKDAY> YYYYMMDD` number".
    var flightName: String = ""

    /// The day's intention / "destination" note. Empty means none has been written.
    var intention: String = ""

    /// Last edit time, used to pick a winner when merging duplicate rows.
    var modifiedAt: Date = Date()

    init(date: Date, flightName: String = "", intention: String = "") {
        self.date = Day.normalized(date)
        self.flightName = flightName
        self.intention = intention
    }

    static let maxFlightNameLength = 24

    /// Updates the flight name (capped at `maxFlightNameLength`) and stamps `modifiedAt`.
    func setFlightName(_ name: String) {
        flightName = String(name.prefix(Day.maxFlightNameLength))
        modifiedAt = Date()
    }

    /// Updates the intention and stamps `modifiedAt`.
    func setIntention(_ text: String) {
        intention = text
        modifiedAt = Date()
    }

    /// True when the user hasn't customized anything on this day.
    var isBlank: Bool {
        flightName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && intention.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The lookup key for a day: its start-of-day in the current calendar.
    static func normalized(_ date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
    }

    /// Fixed three-letter weekday abbreviations, indexed by `Calendar` weekday - 1 (Sunday = 1).
    /// Not locale-derived, so the flight number reads the same everywhere.
    private static let weekdayAbbreviations = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]

    /// The auto-generated mock flight number: the three-letter weekday plus the date as YYYYMMDD,
    /// e.g. "SAT 20261219".
    ///
    /// Computed with a fixed Gregorian calendar so a non-Gregorian regional calendar (Buddhist,
    /// Japanese, ...) can't change the year, month or day. `calendar` is injectable for tests;
    /// the live default keeps the user's time zone, so the date is their local day.
    static func defaultFlightNumber(
        for date: Date,
        calendar: Calendar = gregorianCalendar(in: Calendar.current.timeZone)
    ) -> String {
        let comps = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
        let weekday = weekdayAbbreviations[((comps.weekday ?? 1) - 1) % 7]
        return "\(weekday) \(comps.year ?? 0)\(String(format: "%02d", comps.month ?? 0))\(String(format: "%02d", comps.day ?? 0))"
    }

    /// A Gregorian calendar fixed to the given time zone.
    static func gregorianCalendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    /// The flight name to display: the user's entry if it isn't blank, else the default number.
    var displayFlightNumber: String {
        let trimmed = flightName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Day.defaultFlightNumber(for: date) : trimmed
    }
}
