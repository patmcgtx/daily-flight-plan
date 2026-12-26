//
//  RoutineFilter.swift
//  DailyFlightPlan
//
import Foundation

/// The filters narrowing the Maintenance tab (search text, flagged-only, category selection).
/// Pure value type — no SwiftData/environment dependency — so the visibility rules are unit-testable.
struct RoutineFilter {
    var searchText: String = ""
    var showFlaggedOnly: Bool = false
    var hasSelectedCategories: Bool = false

    /// Whether any filter is narrowing the list.
    var isActive: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || showFlaggedOnly
            || hasSelectedCategories
    }

    /// Search and flagged-only applied to `templates`. Category filtering is left to the caller
    /// (it needs the selection service).
    func apply(to templates: [PlanItem]) -> [PlanItem] {
        templates
            .matchingSearchText(searchText)
            .filter { !showFlaggedOnly || $0.isFlagged }
    }

    /// While filtering, a schedule card with no matching routines is hidden; otherwise every card
    /// shows (including empty ones, which keep their "add" affordance).
    func isScheduleVisible(matchingCount: Int) -> Bool {
        !isActive || matchingCount > 0
    }
}
