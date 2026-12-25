//
//  PlanItem+Filtering.swift
//  DailyFlightPlan
//
import Foundation

/// Shared filtering predicates used across Day/Timeline/Routine.
/// Pure and stateless — no SwiftData/environment dependency — so it's trivially unit-testable.
extension Sequence where Element == PlanItem {

    /// Matches `title`/`notes` against `text`. An empty (or whitespace-only) `text` is a no-op.
    func matchingSearchText(_ text: String) -> [PlanItem] {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return Array(self) }
        return filter {
            $0.title.localizedStandardContains(query) || $0.notes.localizedStandardContains(query)
        }
    }

    /// FlightPlanView's (Day tab) status predicate — reveal semantics: `showCompleted` shows
    /// completed/canceled items alongside everything else, rather than isolating to just them.
    func matchingDayStatusFilters(
        showFlaggedOnly: Bool, showCompleted: Bool, showRecurring: Bool
    ) -> [PlanItem] {
        filter {
            (showCompleted || ($0.status != .completed && $0.status != .canceled))
            && (!showFlaggedOnly || $0.isFlagged)
            && (showRecurring || !$0.isRecurring)
        }
    }

    /// TimelineView's predicate. The `show…` flags are display options (a row kind is listed
    /// unless its flag is off); `showFlaggedOnly`/`showMissedOnly` isolate to that subset.
    /// "Routine" means an instance generated from a routine. `isMissed` is injected since it
    /// depends on `Date.now`/`Calendar`, which stay view-local.
    func matchingTimelineFilters(
        showFlaggedOnly: Bool,
        showMissedOnly: Bool,
        showCompleted: Bool = true,
        showUpcoming: Bool = true,
        showCanceled: Bool = true,
        showRoutine: Bool = true,
        isMissed: (PlanItem) -> Bool
    ) -> [PlanItem] {
        filter { item in
            let statusShown = switch item.status {
            case .completed: showCompleted
            case .pending: showUpcoming
            case .canceled: showCanceled
            }
            return statusShown
                && (showRoutine || item.template == nil)
                && (!showFlaggedOnly || item.isFlagged)
                && (!showMissedOnly || isMissed(item))
        }
    }
}

extension PlanItem {
    /// A pending item whose deadline, day-section window, or entire day has already passed.
    /// Shared by the Nav Log's Missed filter and its rows' accessibility values.
    func isMissed(now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard status == .pending else { return false }
        let today = calendar.startOfDay(for: now)
        let day = calendar.startOfDay(for: date)
        guard day <= today else { return false }
        if let deadline { return deadline < now }
        if day < today { return true }
        guard let section = daySection,
              let sectionEnd = calendar.date(
                  bySettingHour: section.endMinutes / 60, minute: section.endMinutes % 60, second: 59, of: now
              ) else { return false }
        return sectionEnd < now
    }
}
