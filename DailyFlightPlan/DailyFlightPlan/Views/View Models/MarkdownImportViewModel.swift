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

    @Guide(description: "True if this is a recurring habit or regularly repeated task")
    var isRecurring: Bool

    @Guide(description: "Recurring schedule: everyday, weekdays, weekends, or comma-separated abbreviations mon/tue/wed/thu/fri/sat/sun. Empty string if not recurring.")
    var schedule: String
}

// MARK: - ViewModel

@Observable @MainActor
final class MarkdownImportViewModel {

    typealias ProposedItem = IntakeCandidate

    /// The shared review state; paste import is its first source.
    let review = IntakeReviewViewModel()

    var rawText: String = ""
    var proposedItems: [ProposedItem] {
        get { review.candidates }
        set { review.candidates = newValue }
    }
    var isParsing = false
    var isParsed = false
    var errorMessage: String? = nil

    func prepopulateFromClipboard() {
        #if os(iOS)
        rawText = UIPasteboard.general.string ?? ""
        #elseif os(macOS)
        rawText = NSPasteboard.general.string(forType: .string) ?? ""
        #endif
    }

    func parse() async {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        isParsing = true
        errorMessage = nil
        defer { isParsing = false }

        guard SystemLanguageModel.default.isAvailable else {
            fallbackParse(text)
            isParsed = true
            return
        }

        do {
            let session = LanguageModelSession(instructions: """
                Extract tasks from markdown or plain text. For each line that represents a task:
                Clean the title by stripping "- [ ]", "- [x]", leading bullets (-), and any date \
                prefix in MM/DD/YYYY format (e.g. "08/22/2026").
                Assign a section based on content clues: firstThing (pre-morning health/meds/vitamins), \
                morning (AM habits, breakfast), midday (noon tasks), afternoon (1-5pm), \
                evening (dinner, 5-10pm), bedtime (sleep prep, 10pm+). Use "open" when unsure.
                Mark isRecurring=true for habits done regularly (keywords: Regularly, Daily, Every, \
                exercise, vitamins, meds, routine health checks, household chores done on a schedule).
                For schedule: use "everyday", "weekdays", "weekends", or comma-separated abbreviations.
                Ignore empty lines and lines that are not tasks.
                """)
            let response = try await session.respond(to: text, generating: ParsedTaskList.self)
            proposedItems = response.content.tasks.compactMap { parsed in
                Self.proposedItem(
                    title: parsed.title,
                    section: parsed.section,
                    isRecurring: parsed.isRecurring,
                    schedule: parsed.schedule
                )
            }
            isParsed = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func reset() {
        proposedItems = []
        review.selection = []
        review.isSelecting = false
        isParsed = false
        errorMessage = nil
    }

    func commit(to context: ModelContext, on date: Date) {
        let startOfDay = Calendar.current.startOfDay(for: date)
        for item in proposedItems {
            if item.isRecurring && !item.weekdays.isEmpty {
                let template = PlanItem(
                    title: item.title,
                    notes: item.notes,
                    isFlagged: item.isFlagged,
                    date: startOfDay,
                    daySection: item.section,
                    recurringWeekdays: item.weekdays,
                    isTemplate: true,
                    categories: item.categories
                )
                context.insert(template)
            } else {
                let planItem = PlanItem(
                    title: item.title,
                    notes: item.notes,
                    isFlagged: item.isFlagged,
                    date: startOfDay,
                    daySection: item.section,
                    categories: item.categories
                )
                context.insert(planItem)
            }
        }
        try? context.save()
    }

    /// Turns one model-parsed task into a proposed item, or nil if its title is blank.
    /// A recurring task with no recognized schedule falls back to "everyday", so it stays
    /// recurring and the user can adjust the days in the review UI.
    static func proposedItem(
        title: String, section: String, isRecurring: Bool, schedule: String
    ) -> ProposedItem? {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let parsedDays = isRecurring ? weekdays(from: schedule) : []
        let days = isRecurring && parsedDays.isEmpty ? weekdays(from: "everyday") : parsedDays
        return ProposedItem(
            title: clean,
            section: DaySection(importing: section),
            isRecurring: isRecurring,
            weekdays: days
        )
    }

    /// Used when the on-device model is unavailable: strips list formatting from each line and
    /// proposes it as an Open, one-off item.
    func fallbackParse(_ text: String) {
        proposedItems = text
            .components(separatedBy: .newlines)
            .compactMap { line -> ProposedItem? in
                let stripped = line
                    .replacingOccurrences(of: #"^-\s*\[[ x]?\]\s*"#, with: "", options: .regularExpression)
                    .replacingOccurrences(of: #"^[-*•]\s+"#, with: "", options: .regularExpression)
                    .replacingOccurrences(of: #"^\d{2}/\d{2}/\d{4}\s*"#, with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !stripped.isEmpty else { return nil }
                return ProposedItem(title: stripped, section: nil, isRecurring: false, weekdays: [])
            }
    }

    static func weekdays(from schedule: String) -> [Locale.Weekday] {
        let s = schedule.lowercased().trimmingCharacters(in: .whitespaces)
        switch s {
        case "everyday", "daily", "every day":
            return [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
        case "weekdays":
            return [.monday, .tuesday, .wednesday, .thursday, .friday]
        case "weekends":
            return [.saturday, .sunday]
        default:
            let map: [String: Locale.Weekday] = [
                "mon": .monday, "tue": .tuesday, "wed": .wednesday,
                "thu": .thursday, "fri": .friday, "sat": .saturday, "sun": .sunday
            ]
            return s.components(separatedBy: ",").compactMap { map[$0.trimmingCharacters(in: .whitespaces)] }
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
