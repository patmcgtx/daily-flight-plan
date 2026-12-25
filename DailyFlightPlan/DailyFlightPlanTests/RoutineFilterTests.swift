//
//  RoutineFilterTests.swift
//  DailyFlightPlanTests
//

import Testing
import Foundation
@testable import DailyFlightPlan

struct RoutineFilterTests {

    @Test("isActive is true only when search text, flagged-only, or a category selection is set", arguments: [
        (search: "", flagged: false, categories: false, active: false),
        (search: "   ", flagged: false, categories: false, active: false),
        (search: "milk", flagged: false, categories: false, active: true),
        (search: "", flagged: true, categories: false, active: true),
        (search: "", flagged: false, categories: true, active: true),
        (search: "milk", flagged: true, categories: true, active: true),
    ])
    func isActiveReflectsAnyFilter(search: String, flagged: Bool, categories: Bool, active: Bool) {
        let filter = RoutineFilter(
            searchText: search, showFlaggedOnly: flagged, hasSelectedCategories: categories
        )
        #expect(filter.isActive == active)
    }

    @Test("A schedule is hidden only when filtering and nothing matches", arguments: [
        (search: "", count: 0, visible: true),
        (search: "", count: 3, visible: true),
        (search: "milk", count: 0, visible: false),
        (search: "milk", count: 2, visible: true),
    ])
    func scheduleVisibility(search: String, count: Int, visible: Bool) {
        let filter = RoutineFilter(searchText: search)
        #expect(filter.isScheduleVisible(matchingCount: count) == visible)
    }

    @Test("apply combines search text and flagged-only")
    func applyCombinesSearchAndFlagged() {
        let plain = PlanItem(title: "Buy milk", isTemplate: true)
        let flagged = PlanItem(title: "Buy milk and eggs", isFlagged: true, isTemplate: true)
        let other = PlanItem(title: "Walk the dog", isFlagged: true, isTemplate: true)
        let all = [plain, flagged, other]

        #expect(RoutineFilter(searchText: "milk").apply(to: all).map(\.uuid) == [plain.uuid, flagged.uuid])
        #expect(RoutineFilter(showFlaggedOnly: true).apply(to: all).map(\.uuid) == [flagged.uuid, other.uuid])
        #expect(RoutineFilter(searchText: "milk", showFlaggedOnly: true).apply(to: all).map(\.uuid) == [flagged.uuid])
        #expect(RoutineFilter().apply(to: all).map(\.uuid) == all.map(\.uuid))
    }
}
