//
//  IntakeReviewViewModel.swift
//  DailyFlightPlan
//
import SwiftUI

// MARK: - Candidate

/// The existing item a candidate looks like a duplicate of.
struct DuplicateMatch: Equatable {
    let title: String
    let date: Date
    let section: DaySection?
}

/// One reviewable item in the shared Intake Review. Source-agnostic: paste import, Luggage and
/// the missed-items review each produce candidates, and the review list doesn't know which.
struct IntakeCandidate: Identifiable {
    var id = UUID()
    var title: String
    var section: DaySection?
    var isRecurring: Bool = false
    var weekdays: [Locale.Weekday] = []
    var notes: String = ""
    var isFlagged: Bool = false
    var categories: [PlanCategory] = []
    var possibleDuplicate: DuplicateMatch?
}

// MARK: - Duplicate detection

enum DuplicateDetector {

    /// Lowercased, trimmed and whitespace-collapsed, so "Call  mom " matches "call mom".
    static func normalized(_ title: String) -> String {
        title
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    /// The existing one-off item `candidate` probably duplicates, if any. Looks at `date` and the
    /// days either side, since deferring an item moves it to the next day. Section is ignored:
    /// a deferred item may have been re-sectioned. Routine templates never count.
    static func match(
        for candidate: IntakeCandidate, in existing: [PlanItem], near date: Date,
        calendar: Calendar = .current
    ) -> DuplicateMatch? {
        let key = normalized(candidate.title)
        guard !key.isEmpty else { return nil }
        let day = calendar.startOfDay(for: date)
        let found = existing.first { item in
            guard !item.isTemplate, normalized(item.title) == key else { return false }
            let itemDay = calendar.startOfDay(for: item.date)
            let gap = calendar.dateComponents([.day], from: itemDay, to: day).day ?? .max
            return abs(gap) <= 1
        }
        return found.map { DuplicateMatch(title: $0.title, date: $0.date, section: $0.daySection) }
    }
}

// MARK: - View model

/// State and bulk actions for the review list, independent of where the candidates came from.
@Observable @MainActor
final class IntakeReviewViewModel {

    var candidates: [IntakeCandidate] = []

    /// Selected candidate ids (select mode). Bulk actions apply to these, or to every candidate
    /// when nothing is selected.
    var selection: Set<UUID> = []

    var isSelecting = false

    private var targetIDs: Set<UUID> {
        selection.isEmpty ? Set(candidates.map(\.id)) : selection
    }

    func delete(_ id: UUID) {
        candidates.removeAll { $0.id == id }
        selection.remove(id)
    }

    func toggleSelected(_ id: UUID) {
        if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
    }

    func setSection(_ section: DaySection?, for ids: Set<UUID>? = nil) {
        let ids = ids ?? targetIDs
        for index in candidates.indices where ids.contains(candidates[index].id) {
            candidates[index].section = section
        }
    }

    func setFlagged(_ flagged: Bool) {
        let ids = targetIDs
        for index in candidates.indices where ids.contains(candidates[index].id) {
            candidates[index].isFlagged = flagged
        }
    }

    /// Adds `category` to the selected (or all) candidates that don't have it yet.
    func addCategory(_ category: PlanCategory) {
        let ids = targetIDs
        for index in candidates.indices where ids.contains(candidates[index].id) {
            if !candidates[index].categories.contains(where: { $0 === category }) {
                candidates[index].categories.append(category)
            }
        }
    }

    func removeCategory(_ category: PlanCategory, from id: UUID) {
        guard let index = candidates.firstIndex(where: { $0.id == id }) else { return }
        candidates[index].categories.removeAll { $0 === category }
    }

    /// Re-runs duplicate detection against the store's current items.
    func refreshDuplicates(existing: [PlanItem], near date: Date) {
        for index in candidates.indices {
            candidates[index].possibleDuplicate = DuplicateDetector.match(
                for: candidates[index], in: existing, near: date
            )
        }
    }
}
