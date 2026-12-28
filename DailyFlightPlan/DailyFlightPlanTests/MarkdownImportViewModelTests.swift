//
//  MarkdownImportViewModelTests.swift
//  DailyFlightPlanTests
//

import Testing
import SwiftData
import Foundation
@testable import DailyFlightPlan

@Suite(.serialized)
@MainActor
struct MarkdownImportViewModelTests {

    private typealias ViewModel = MarkdownImportViewModel

    private let everyDay: [Locale.Weekday] =
        [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]

    private func makeContext() throws -> ModelContext {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: PlanItem.self, PlanCategory.self, configurations: config)
        return ModelContext(container)
    }

    // MARK: DaySection(importing:)

    @Test("DaySection(importing:) recognizes section names and aliases, and returns nil otherwise",
          arguments: [
            ("firstThing", DaySection.firstThing), ("first thing", .firstThing),
            ("First_Thing", .firstThing), ("morning", .morning),
            ("midday", .midday), ("noon", .midday), ("lunch", .midday),
            ("afternoon", .afternoon), ("evening", .evening),
            ("bedtime", .bedtime), ("night", .bedtime),
            (" Morning ", .morning)
          ])
    func daySectionImporting(text: String, expected: DaySection) {
        #expect(DaySection(importing: text) == expected)
    }

    @Test("DaySection(importing:) returns nil for open or unrecognized text", arguments: ["open", "", "tomorrow"])
    func daySectionImportingUnknown(text: String) {
        #expect(DaySection(importing: text) == nil)
    }

    // MARK: draft(title:section:contexts:available:date:)

    private let day = Calendar.current.startOfDay(for: .now)

    @Test("draft drops tasks whose title is blank", arguments: ["", "   ", "\n"])
    func draftRejectsBlankTitle(title: String) {
        #expect(ViewModel.draft(title: title, section: "morning", date: day) == nil)
    }

    @Test("draft trims the title and maps the section")
    func draftTrimsAndMapsSection() throws {
        let draft = try #require(ViewModel.draft(title: "  Buy milk ", section: "evening", date: day))
        #expect(draft.title == "Buy milk")
        #expect(draft.section == .evening)
        #expect(draft.date == day)
        #expect(draft.categories.isEmpty)
    }

    @Test("draft keeps only context names that match an existing context, ignoring case")
    func draftMatchesExistingContextsOnly() throws {
        let work = PlanCategory(name: "Work")
        let home = PlanCategory(name: "Home")
        let draft = try #require(ViewModel.draft(
            title: "Email Sam", section: "open", contexts: ["work", "Invented", " HOME "],
            available: [work, home], date: day
        ))
        #expect(draft.categories.map(\.name) == ["Work", "Home"])
    }

    // MARK: fallbackParse(_:on:)

    @Test("fallbackParse strips checkboxes, bullets and date prefixes from each line",
          arguments: [
            ("- [ ] Call Mom", "Call Mom"),
            ("- [x] Call Mom", "Call Mom"),
            ("- [] Call Mom", "Call Mom"),
            ("- Call Mom", "Call Mom"),
            ("* Call Mom", "Call Mom"),
            ("• Call Mom", "Call Mom"),
            ("08/22/2026 Call Mom", "Call Mom"),
            ("  Call Mom  ", "Call Mom")
          ])
    func fallbackParseStripsFormatting(line: String, expectedTitle: String) {
        let viewModel = ViewModel()
        viewModel.fallbackParse(line, on: day)
        #expect(viewModel.drafts.map(\.title) == [expectedTitle])
    }

    @Test("fallbackParse skips blank lines and proposes Open items on the given day")
    func fallbackParseShape() {
        let viewModel = ViewModel()
        viewModel.fallbackParse("- [ ] One\n\n   \n- Two\n", on: day)
        #expect(viewModel.drafts.map(\.title) == ["One", "Two"])
        #expect(viewModel.drafts.allSatisfy { $0.section == nil && $0.date == day })
    }

    // MARK: reset()

    @Test("reset clears drafts, the parsed flag and any error, but keeps the raw text")
    func resetClearsParseState() {
        let viewModel = ViewModel()
        viewModel.rawText = "- Task"
        viewModel.fallbackParse("- Task", on: day)
        viewModel.isParsed = true
        viewModel.errorMessage = "boom"
        viewModel.reset()
        #expect(viewModel.drafts.isEmpty)
        #expect(!viewModel.isParsed)
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.rawText == "- Task")
    }

    // MARK: commit(to:)

    @Test("commit saves one-off items with notes, flag, segment and contexts on each draft's day")
    func commitSavesDrafts() throws {
        let context = try makeContext()
        let work = PlanCategory(name: "Work")
        context.insert(work)
        let viewModel = ViewModel()
        viewModel.drafts = [
            ImportDraft(title: "Ship it", date: day, notes: "Before lunch", isFlagged: true,
                        section: .afternoon, categories: [work]),
            ImportDraft(title: "Plain", date: day),
        ]
        viewModel.commit(to: context)

        let saved = try context.fetch(FetchDescriptor<PlanItem>())
        let byTitle = Dictionary(uniqueKeysWithValues: saved.map { ($0.title, $0) })
        #expect(saved.count == 2)
        #expect(saved.allSatisfy { !$0.isTemplate && $0.date == day })
        #expect(byTitle["Ship it"]?.notes == "Before lunch")
        #expect(byTitle["Ship it"]?.isFlagged == true)
        #expect(byTitle["Ship it"]?.daySection == .afternoon)
        #expect(byTitle["Ship it"]?.categories?.map(\.name) == ["Work"])
        #expect(byTitle["Plain"]?.daySection == nil)
    }

    @Test("commit leaves unresolved possible duplicates unsaved")
    func commitSkipsUnresolvedDuplicates() throws {
        let context = try makeContext()
        let viewModel = ViewModel()
        let match = DuplicateMatch(title: "Same", date: day, section: nil)
        viewModel.drafts = [
            ImportDraft(title: "Same", date: day, possibleDuplicate: match),
            ImportDraft(title: "Other", date: day),
        ]
        viewModel.commit(to: context)
        #expect(try context.fetch(FetchDescriptor<PlanItem>()).map(\.title) == ["Other"])
    }
}
