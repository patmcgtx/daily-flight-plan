//
//  ImportDraft.swift
//  DailyFlightPlan
//
import Foundation

/// The existing item an import draft looks like a duplicate of.
struct DuplicateMatch: Equatable {
    let title: String
    let date: Date
    let section: DaySection?
}

/// One item proposed by an import, edited on the sort board before anything is saved.
///
/// Deliberately a plain value type rather than an unsaved `PlanItem`: assigning contexts
/// (a relationship to stored `PlanCategory`s) to an unsaved `PlanItem` can insert it into the
/// store, which would leak drafts before the user taps Add.
struct ImportDraft: Identifiable {
    var id = UUID()
    var title: String
    var date: Date
    var notes: String = ""
    var isFlagged: Bool = false
    var section: DaySection?
    /// A specific clock time. When set, the item has no segment of its own.
    var deadline: Date?
    var categories: [PlanCategory] = []
    /// Non-nil while the draft waits in the duplicates pile; cleared when the user keeps it.
    var possibleDuplicate: DuplicateMatch?

    /// The segment the draft will appear under after Add: its own segment, or the one containing
    /// its time (a timed item has no segment of its own). Nil means Open.
    var homeSection: DaySection? {
        section ?? deadline.flatMap(DaySection.containing)
    }

    func hasContext(_ category: PlanCategory) -> Bool {
        categories.contains { $0 === category }
    }
}

// MARK: - Duplicate detection

enum DuplicateDetector {

    /// Lowercased, trimmed and whitespace-collapsed, so "Call  mom " matches "call mom".
    static func normalized(_ title: String) -> String {
        title.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The existing one-off item `draft` probably duplicates, if any. Looks at the draft's day and
    /// the days either side, since deferring an item moves it to the next day before it gets
    /// re-imported. Segment is ignored (a deferred item may have been re-sectioned) and routine
    /// templates never count.
    static func match(
        for draft: ImportDraft, in existing: [PlanItem], calendar: Calendar = .current
    ) -> DuplicateMatch? {
        let key = normalized(draft.title)
        guard !key.isEmpty else { return nil }
        let day = calendar.startOfDay(for: draft.date)
        let found = existing.first { item in
            guard !item.isTemplate, normalized(item.title) == key else { return false }
            let itemDay = calendar.startOfDay(for: item.date)
            let gap = calendar.dateComponents([.day], from: itemDay, to: day).day ?? .max
            return abs(gap) <= 1
        }
        return found.map { DuplicateMatch(title: $0.title, date: $0.date, section: $0.daySection) }
    }
}
