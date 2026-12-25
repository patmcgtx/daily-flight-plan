//
//  PlanItemFilteringTests.swift
//  DailyFlightPlanTests
//

import Testing
import Foundation
@testable import DailyFlightPlan

struct PlanItemFilteringTests {

    private func item(
        title: String = "Item",
        notes: String = "",
        isFlagged: Bool = false,
        status: ItemStatus = .pending,
        isTemplate: Bool = false,
        template: PlanItem? = nil
    ) -> PlanItem {
        let item = PlanItem(title: title, notes: notes, isFlagged: isFlagged, isTemplate: isTemplate, status: status)
        item.template = template
        return item
    }

    // MARK: matchingSearchText

    @Test("matchingSearchText with an empty or whitespace-only query returns every item unchanged", arguments: [
        "", "   ",
    ])
    func matchingSearchTextEmptyQueryIsNoOp(query: String) {
        let items = [item(title: "Buy milk"), item(title: "Walk the dog")]
        #expect(items.matchingSearchText(query).map(\.uuid) == items.map(\.uuid))
    }

    @Test("matchingSearchText matches against title or notes, case-insensitively", arguments: [
        (title: "Buy milk", notes: "", query: "milk", matches: true),
        (title: "Buy milk", notes: "", query: "MILK", matches: true),
        (title: "Buy milk", notes: "", query: "eggs", matches: false),
        (title: "Errand", notes: "pick up dry cleaning", query: "cleaning", matches: true),
        (title: "Errand", notes: "pick up dry cleaning", query: "milk", matches: false),
    ])
    func matchingSearchTextMatchesTitleOrNotes(title: String, notes: String, query: String, matches: Bool) {
        let subject = item(title: title, notes: notes)
        let result = [subject].matchingSearchText(query)
        #expect(result.contains(subject) == matches)
    }

    // MARK: matchingDayStatusFilters

    @Test(
        "matchingDayStatusFilters reveals completed/canceled items alongside everything else when showCompleted is on",
        arguments: [
            (status: ItemStatus.pending, showCompleted: false, included: true),
            (status: ItemStatus.completed, showCompleted: false, included: false),
            (status: ItemStatus.canceled, showCompleted: false, included: false),
            (status: ItemStatus.completed, showCompleted: true, included: true),
            (status: ItemStatus.canceled, showCompleted: true, included: true),
        ]
    )
    func matchingDayStatusFiltersRevealSemantics(status: ItemStatus, showCompleted: Bool, included: Bool) {
        let subject = item(status: status)
        let result = [subject].matchingDayStatusFilters(
            showFlaggedOnly: false, showCompleted: showCompleted, showRecurring: true
        )
        #expect(result.contains(subject) == included)
    }

    @Test("matchingDayStatusFilters requires isFlagged when showFlaggedOnly is on")
    func matchingDayStatusFiltersFlaggedOnly() {
        let flagged = item(isFlagged: true)
        let unflagged = item(isFlagged: false)
        let result = [flagged, unflagged].matchingDayStatusFilters(
            showFlaggedOnly: true, showCompleted: true, showRecurring: true
        )
        #expect(result.map(\.uuid) == [flagged.uuid])
    }

    @Test("matchingDayStatusFilters excludes recurring items when showRecurring is off")
    func matchingDayStatusFiltersRecurring() {
        let template = item(isTemplate: true)
        let recurringInstance = item(template: template)
        let oneOff = item()
        let result = [recurringInstance, oneOff].matchingDayStatusFilters(
            showFlaggedOnly: false, showCompleted: true, showRecurring: false
        )
        #expect(result.map(\.uuid) == [oneOff.uuid])
    }

    // MARK: matchingTimelineFilters

    @Test(
        "matchingTimelineFilters lists a status unless its display option is off",
        arguments: [
            (status: ItemStatus.pending, completed: true, upcoming: true, canceled: true, included: true),
            (status: ItemStatus.pending, completed: true, upcoming: false, canceled: true, included: false),
            (status: ItemStatus.completed, completed: false, upcoming: true, canceled: true, included: false),
            (status: ItemStatus.completed, completed: true, upcoming: false, canceled: false, included: true),
            (status: ItemStatus.canceled, completed: true, upcoming: true, canceled: false, included: false),
            (status: ItemStatus.canceled, completed: false, upcoming: false, canceled: true, included: true),
        ]
    )
    func matchingTimelineFiltersStatusOptions(
        status: ItemStatus, completed: Bool, upcoming: Bool, canceled: Bool, included: Bool
    ) {
        let subject = item(status: status)
        let result = [subject].matchingTimelineFilters(
            showFlaggedOnly: false, showMissedOnly: false, showCompleted: completed,
            showUpcoming: upcoming, showCanceled: canceled, isMissed: { _ in false }
        )
        #expect(result.contains(subject) == included)
    }

    @Test("matchingTimelineFilters hides routine instances when the Maintenance option is off")
    func matchingTimelineFiltersRoutineOption() {
        let routineInstance = item(title: "Routine", template: item(isTemplate: true))
        let oneOff = item(title: "One-off")
        let result = [routineInstance, oneOff].matchingTimelineFilters(
            showFlaggedOnly: false, showMissedOnly: false, showRoutine: false, isMissed: { _ in false }
        )
        #expect(result.map(\.uuid) == [oneOff.uuid])
    }

    @Test("matchingTimelineFilters requires isFlagged when showFlaggedOnly is on")
    func matchingTimelineFiltersFlaggedOnly() {
        let flagged = item(isFlagged: true)
        let unflagged = item(isFlagged: false)
        let result = [flagged, unflagged].matchingTimelineFilters(
            showFlaggedOnly: true, showMissedOnly: false, isMissed: { _ in false }
        )
        #expect(result.map(\.uuid) == [flagged.uuid])
    }

    @Test("matchingTimelineFilters defers missed-ness to the injected isMissed closure")
    func matchingTimelineFiltersMissedOnly() {
        let missed = item(title: "Missed")
        let notMissed = item(title: "Not missed")
        let result = [missed, notMissed].matchingTimelineFilters(
            showFlaggedOnly: false, showMissedOnly: true,
            isMissed: { $0.title == "Missed" }
        )
        #expect(result.map(\.uuid) == [missed.uuid])
    }
}

struct PlanItemMissedTests {

    private let calendar = Calendar.current
    private var now: Date { calendar.date(bySettingHour: 14, minute: 0, second: 0, of: .now) ?? .now }

    @Test(
        "isMissed is true only for pending items whose time has passed",
        arguments: [
            (status: ItemStatus.pending, dayOffset: -1, deadlineHour: Int?.none, section: DaySection?.none, expected: true),
            (status: ItemStatus.completed, dayOffset: -1, deadlineHour: Int?.none, section: DaySection?.none, expected: false),
            (status: ItemStatus.canceled, dayOffset: -1, deadlineHour: Int?.none, section: DaySection?.none, expected: false),
            (status: ItemStatus.pending, dayOffset: 0, deadlineHour: Int?.some(9), section: DaySection?.none, expected: true),
            (status: ItemStatus.pending, dayOffset: 0, deadlineHour: Int?.some(18), section: DaySection?.none, expected: false),
            (status: ItemStatus.pending, dayOffset: 0, deadlineHour: Int?.none, section: DaySection?.none, expected: false),
            (status: ItemStatus.pending, dayOffset: 1, deadlineHour: Int?.some(9), section: DaySection?.none, expected: false),
        ]
    )
    func isMissed(status: ItemStatus, dayOffset: Int, deadlineHour: Int?, section: DaySection?, expected: Bool) {
        let day = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: now)) ?? now
        let deadline = deadlineHour.flatMap { calendar.date(bySettingHour: $0, minute: 0, second: 0, of: day) }
        let item = PlanItem(title: "Item", date: day, deadline: deadline, daySection: section, status: status)
        #expect(item.isMissed(now: now, calendar: calendar) == expected)
    }

    @Test(
        "isMissed ends a section-only item at the section's own end minute (First Thing ends 7:29)",
        arguments: [
            (hour: 7, minute: 29, expected: false),
            (hour: 7, minute: 30, expected: true),
            (hour: 7, minute: 45, expected: true),
        ]
    )
    func isMissedUsesSectionEndMinute(hour: Int, minute: Int, expected: Bool) {
        let start = calendar.startOfDay(for: .now)
        let at = calendar.date(bySettingHour: hour, minute: minute, second: 30, of: start) ?? start
        let item = PlanItem(title: "Item", date: start, daySection: .firstThing)
        #expect(item.isMissed(now: at, calendar: calendar) == expected)
    }
}
