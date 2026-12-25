//
//  NavLogSegmentTests.swift
//  DailyFlightPlanTests
//

import Testing
import Foundation
@testable import DailyFlightPlan

@Suite(.serialized)
@MainActor
struct NavLogSegmentTests {

    private func time(_ hour: Int, _ minute: Int = 0) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now)!
    }

    private func item(_ title: String, section: DaySection? = nil, deadline: Date? = nil) -> PlanItem {
        PlanItem(title: title, date: .now, deadline: deadline, daySection: section)
    }

    @Test("group leaves out segments with no items and puts Open last")
    func omitsEmptySegmentsAndOrdersOpenLast() {
        let groups = NavLogSegment.group([
            item("Open task"),
            item("Evening task", section: .evening),
            item("Morning task", section: .morning),
        ])
        #expect(groups.map(\.section) == [.morning, .evening, nil])
    }

    @Test("group puts a timed item in the segment that contains its time")
    func timedItemUsesContainingSegment() {
        let groups = NavLogSegment.group([item("Stand-up", deadline: time(9))])
        #expect(groups.map(\.section) == [.morning])
    }

    @Test("group lists timed items first by time, then untimed items alphabetically")
    func ordersItemsWithinASegment() {
        let groups = NavLogSegment.group([
            item("Zebra", section: .morning),
            item("Late", section: .morning, deadline: time(10)),
            item("Apple", section: .morning),
            item("Early", section: .morning, deadline: time(8)),
        ])
        #expect(groups.first?.items.map(\.title) == ["Early", "Late", "Apple", "Zebra"])
    }

    @Test("group returns nothing for a day with no items")
    func emptyDay() {
        #expect(NavLogSegment.group([]).isEmpty)
    }
}
