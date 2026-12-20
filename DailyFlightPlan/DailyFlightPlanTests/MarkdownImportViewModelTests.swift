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

    // MARK: weekdays(from:)

    @Test("weekdays(from:) maps schedule keywords and abbreviations to weekdays",
          arguments: [
            ("everyday", [Locale.Weekday.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]),
            ("Daily", [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]),
            ("every day", [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]),
            ("weekdays", [.monday, .tuesday, .wednesday, .thursday, .friday]),
            ("WEEKENDS", [.saturday, .sunday]),
            ("mon, wed ,fri", [.monday, .wednesday, .friday]),
            ("tue,xyz", [.tuesday]),
            ("", []),
            ("sometimes", [])
          ])
    func weekdaysFromSchedule(schedule: String, expected: [Locale.Weekday]) {
        #expect(ViewModel.weekdays(from: schedule) == expected)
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

    // MARK: proposedItem(title:section:isRecurring:schedule:)

    @Test("proposedItem drops tasks whose title is blank", arguments: ["", "   ", "\n"])
    func proposedItemRejectsBlankTitle(title: String) {
        #expect(ViewModel.proposedItem(title: title, section: "morning", isRecurring: false, schedule: "") == nil)
    }

    @Test("proposedItem trims the title and maps the section for a one-off task")
    func proposedItemOneOff() throws {
        let item = try #require(
            ViewModel.proposedItem(title: "  Buy milk ", section: "evening", isRecurring: false, schedule: "daily")
        )
        #expect(item.title == "Buy milk")
        #expect(item.section == .evening)
        #expect(!item.isRecurring)
        // A one-off task ignores any schedule the model returned.
        #expect(item.weekdays.isEmpty)
    }

    @Test("proposedItem uses the parsed schedule for a recurring task")
    func proposedItemRecurringWithSchedule() throws {
        let item = try #require(
            ViewModel.proposedItem(title: "Run", section: "morning", isRecurring: true, schedule: "mon,wed")
        )
        #expect(item.isRecurring)
        #expect(item.weekdays == [.monday, .wednesday])
    }

    @Test("proposedItem falls back to every day when a recurring task has no recognized schedule",
          arguments: ["", "whenever"])
    func proposedItemRecurringFallsBackToEveryDay(schedule: String) throws {
        let item = try #require(
            ViewModel.proposedItem(title: "Vitamins", section: "open", isRecurring: true, schedule: schedule)
        )
        #expect(item.isRecurring)
        #expect(item.weekdays == everyDay)
        #expect(item.section == nil)
    }

    // MARK: fallbackParse(_:)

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
        viewModel.fallbackParse(line)
        #expect(viewModel.proposedItems.map(\.title) == [expectedTitle])
    }

    @Test("fallbackParse skips blank lines and proposes Open, one-off items")
    func fallbackParseShape() {
        let viewModel = ViewModel()
        viewModel.fallbackParse("- [ ] One\n\n   \n- Two\n")
        #expect(viewModel.proposedItems.map(\.title) == ["One", "Two"])
        #expect(viewModel.proposedItems.allSatisfy { $0.section == nil && !$0.isRecurring && $0.weekdays.isEmpty })
    }

    // MARK: reset()

    @Test("reset clears proposed items, the parsed flag and any error, but keeps the raw text")
    func resetClearsParseState() {
        let viewModel = ViewModel()
        viewModel.rawText = "- Task"
        viewModel.fallbackParse("- Task")
        viewModel.isParsed = true
        viewModel.errorMessage = "boom"
        viewModel.reset()
        #expect(viewModel.proposedItems.isEmpty)
        #expect(!viewModel.isParsed)
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.rawText == "- Task")
    }

    // MARK: commit(to:on:)

    @Test("commit inserts one-off items and routine templates, dated to the start of the chosen day")
    func commitInsertsItemsAndTemplates() throws {
        let context = try makeContext()
        let viewModel = ViewModel()
        viewModel.proposedItems = [
            .init(title: "One-off", section: .afternoon, isRecurring: false, weekdays: []),
            .init(title: "Routine", section: .morning, isRecurring: true, weekdays: [.monday, .friday]),
            // Recurring with no days can't be a template, so it's saved as a one-off.
            .init(title: "No days", section: nil, isRecurring: true, weekdays: [])
        ]
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: .now) ?? .now
        viewModel.commit(to: context, on: noon)

        let saved = try context.fetch(FetchDescriptor<PlanItem>())
        #expect(saved.count == 3)
        let byTitle = Dictionary(uniqueKeysWithValues: saved.map { ($0.title, $0) })

        #expect(byTitle["One-off"]?.isTemplate == false)
        #expect(byTitle["One-off"]?.daySection == .afternoon)
        #expect(byTitle["Routine"]?.isTemplate == true)
        #expect(byTitle["Routine"]?.recurringWeekdays == [.monday, .friday])
        #expect(byTitle["No days"]?.isTemplate == false)
        #expect(saved.allSatisfy { $0.date == Calendar.current.startOfDay(for: noon) })
    }
}
