//
//  MarkdownImportViewModel.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData
import FoundationModels

// MARK: - Generable types

@Generable
private struct ParsedTaskList {
    var tasks: [ParsedTask]
}

@Generable(description: "A task extracted from imported text")
private struct ParsedTask {
    @Guide(description: "Clean title without leading dashes, checkboxes, date prefixes, or bullets")
    var title: String

    @Guide(description: "Time of day: firstThing, morning, midday, afternoon, evening, bedtime, or open")
    var section: String

    @Guide(description: "Names of matching contexts from the provided list. Empty if none clearly fit.")
    var contexts: [String]
}

// MARK: - ViewModel

/// Paste-import source plus the state of the sort board its drafts are reviewed on. Nothing is
/// saved until `commit(to:)`.
@Observable @MainActor
final class MarkdownImportViewModel {

    var rawText: String = ""
    var drafts: [ImportDraft] = []
    var isParsing = false
    var isParsed = false
    var errorMessage: String? = nil

    /// Select mode on the Segments board: tapping pills selects them, and the selection can be
    /// moved to a segment together.
    var isSelecting = false
    var selection: Set<UUID> = []

    /// The stored items drafts are checked against, kept so an edited draft can be rechecked.
    private var existingItems: [PlanItem] = []

    func prepopulateFromClipboard() {
        #if os(iOS)
        rawText = UIPasteboard.general.string ?? ""
        #elseif os(macOS)
        rawText = NSPasteboard.general.string(forType: .string) ?? ""
        #endif
    }

    /// Parses `rawText` into drafts for `date`. `contexts` are the user's existing contexts the
    /// model may pick from; `existing` are the stored items to check for duplicates.
    func parse(on date: Date, contexts: [PlanCategory] = [], existing: [PlanItem] = []) async {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        isParsing = true
        errorMessage = nil
        defer { isParsing = false }

        guard SystemLanguageModel.default.isAvailable else {
            fallbackParse(text, on: date)
            flagDuplicates(in: existing)
            isParsed = true
            return
        }

        do {
            let contextLine = contexts.isEmpty
                ? ""
                : "\nAvailable contexts: \(contexts.map(\.name).joined(separator: ", ")). "
                    + "For contexts, list only names from that list that clearly fit the task."
            let session = LanguageModelSession(instructions: """
                Extract tasks from markdown or plain text. For each line that represents a task:
                Clean the title by stripping "- [ ]", "- [x]", leading bullets (-), and any date \
                prefix in MM/DD/YYYY format (e.g. "08/22/2026").
                Assign a section based on content clues: firstThing (pre-morning health/meds/vitamins), \
                morning (AM habits, breakfast), midday (noon tasks), afternoon (1-5pm), \
                evening (dinner, 5-10pm), bedtime (sleep prep, 10pm+). Use "open" when unsure.
                Ignore empty lines and lines that are not tasks.
                """ + contextLine)
            let response = try await session.respond(to: text, generating: ParsedTaskList.self)
            drafts = response.content.tasks.compactMap { parsed in
                Self.draft(
                    title: parsed.title, section: parsed.section,
                    contexts: parsed.contexts, available: contexts, date: date
                )
            }
            flagDuplicates(in: existing)
            isParsed = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func reset() {
        endSelecting()
        drafts = []
        isParsed = false
        errorMessage = nil
    }

    // MARK: Board actions

    /// Drafts waiting in the duplicates pile, which sits above the segments.
    var duplicateDrafts: [ImportDraft] { drafts.filter { $0.possibleDuplicate != nil } }

    /// Drafts on the board proper (everything not waiting in the duplicates pile).
    var boardDrafts: [ImportDraft] { drafts.filter { $0.possibleDuplicate == nil } }

    func flagDuplicates(in existing: [PlanItem]) {
        existingItems = existing
        for index in drafts.indices {
            drafts[index].possibleDuplicate = DuplicateDetector.match(for: drafts[index], in: existing)
        }
    }

    /// Resolves a pile entry by keeping it: it joins the board at its guessed segment.
    func keep(_ id: UUID) {
        update(id) { $0.possibleDuplicate = nil }
    }

    func discard(_ id: UUID) {
        drafts.removeAll { $0.id == id }
        selection.remove(id)
    }

    /// Drops every draft waiting in the duplicates pile.
    func discardDuplicates() {
        drafts.removeAll { $0.possibleDuplicate != nil }
    }

    // MARK: Selection

    func toggleSelection(_ id: UUID) {
        if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
    }

    func selectAll() {
        selection = Set(boardDrafts.map(\.id))
    }

    /// Leaves select mode and clears the selection.
    func endSelecting() {
        isSelecting = false
        selection = []
    }

    /// Moves every selected draft into a segment (nil = Open), then clears the selection but
    /// stays in select mode so the user can pick the next batch.
    func moveSelection(to section: DaySection?) {
        for id in selection { move(id, to: section) }
        selection = []
    }

    /// Moves a draft into a segment (nil = Open). A timed draft loses its time, matching how a
    /// pill dropped on a Cockpit segment does.
    func move(_ id: UUID, to section: DaySection?) {
        update(id) {
            $0.section = section
            $0.deadline = nil
        }
    }

    func toggleFlag(_ id: UUID) {
        update(id) { $0.isFlagged.toggle() }
    }

    /// Contexts are many-to-many, so this adds the context without removing any others.
    func addContext(_ category: PlanCategory, to id: UUID) {
        update(id) { draft in
            if !draft.hasContext(category) { draft.categories.append(category) }
        }
    }

    func removeContext(_ category: PlanCategory, from id: UUID) {
        update(id) { $0.categories.removeAll { $0 === category } }
    }

    func clearContexts(of id: UUID) {
        update(id) { $0.categories = [] }
    }

    /// Replaces a draft with an edited copy (from the item form). If the edit changed what the
    /// draft duplicates (its title or day), it is checked against the stored items again, so an
    /// edit can neither sneak a duplicate past Security nor leave a stale flag behind.
    func replace(_ edited: ImportDraft) {
        guard let old = drafts.first(where: { $0.id == edited.id }) else { return }
        var updated = edited
        let cal = Calendar.current
        let identityChanged = DuplicateDetector.normalized(old.title) != DuplicateDetector.normalized(edited.title)
            || !cal.isDate(old.date, inSameDayAs: edited.date)
        if identityChanged {
            updated.possibleDuplicate = DuplicateDetector.match(for: updated, in: existingItems, calendar: cal)
        }
        update(edited.id) { $0 = updated }
    }

    private func update(_ id: UUID, _ change: (inout ImportDraft) -> Void) {
        guard let index = drafts.firstIndex(where: { $0.id == id }) else { return }
        change(&drafts[index])
    }

    // MARK: Commit

    /// Saves every draft as a one-off item on its own day. Drafts still in the duplicates pile
    /// are unresolved, so they are not saved.
    func commit(to context: ModelContext) {
        let cal = Calendar.current
        for draft in boardDrafts {
            let day = cal.startOfDay(for: draft.date)
            let deadline = draft.deadline.flatMap { time -> Date? in
                cal.date(
                    bySettingHour: cal.component(.hour, from: time),
                    minute: cal.component(.minute, from: time), second: 0, of: day
                )
            }
            context.insert(PlanItem(
                title: draft.title,
                notes: draft.notes,
                isFlagged: draft.isFlagged,
                date: day,
                deadline: deadline,
                daySection: deadline == nil ? draft.section : nil,
                categories: draft.categories
            ))
        }
        try? context.save()
    }

    // MARK: Parsing helpers

    /// Turns one model-parsed task into a draft, or nil if its title is blank. Context names that
    /// don't match an existing context (case-insensitively) are dropped, so the model can't
    /// invent new ones.
    static func draft(
        title: String, section: String, contexts: [String] = [],
        available: [PlanCategory] = [], date: Date
    ) -> ImportDraft? {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let wanted = Set(contexts.map { $0.trimmingCharacters(in: .whitespaces).lowercased() })
        return ImportDraft(
            title: clean,
            date: date,
            section: DaySection(importing: section),
            categories: available.filter { wanted.contains($0.name.lowercased()) }
        )
    }

    /// Used when the on-device model is unavailable: strips list formatting from each line and
    /// proposes it as an Open item.
    func fallbackParse(_ text: String, on date: Date) {
        drafts = text
            .components(separatedBy: .newlines)
            .compactMap { line -> ImportDraft? in
                let stripped = line
                    .replacingOccurrences(of: #"^-\s*\[[ x]?\]\s*"#, with: "", options: .regularExpression)
                    .replacingOccurrences(of: #"^[-*•]\s+"#, with: "", options: .regularExpression)
                    .replacingOccurrences(of: #"^\d{2}/\d{2}/\d{4}\s*"#, with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !stripped.isEmpty else { return nil }
                return ImportDraft(title: stripped, date: date)
            }
    }
}

// MARK: - DaySection import helper

extension DaySection {
    init?(importing string: String) {
        switch string.lowercased().trimmingCharacters(in: .whitespaces) {
        case "firstthing", "first_thing", "first thing":
            self = .firstThing
        case "morning":
            self = .morning
        case "midday", "noon", "lunch":
            self = .midday
        case "afternoon":
            self = .afternoon
        case "evening":
            self = .evening
        case "bedtime", "night":
            self = .bedtime
        default:
            return nil
        }
    }
}
