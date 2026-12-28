//
//  ImportBoardTests.swift
//  DailyFlightPlanTests
//

import Testing
import SwiftData
import Foundation
@testable import DailyFlightPlan

@MainActor
struct ImportBoardTests {

    private let today = Calendar.current.startOfDay(for: .now)

    private func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: today) ?? today
    }

    // MARK: DuplicateDetector

    @Test("normalized ignores case, edge whitespace and repeated spaces",
          arguments: [("Call Mom", "call mom"), ("  call   mom ", "call mom"), ("CALL\tMOM", "call mom")])
    func normalizedTitles(input: String, expected: String) {
        #expect(DuplicateDetector.normalized(input) == expected)
    }

    @Test("match finds a same-titled one-off item within a day either side, and ignores farther days",
          arguments: [(0, true), (1, true), (-1, true), (2, false), (-3, false)])
    func matchDayWindow(offset: Int, isMatch: Bool) {
        let existing = [PlanItem(title: "call mom", date: day(offset), daySection: .evening)]
        let draft = ImportDraft(title: "Call  Mom", date: today, section: .morning)
        #expect((DuplicateDetector.match(for: draft, in: existing) != nil) == isMatch)
    }

    @Test("match ignores routine templates and blank titles")
    func matchSkipsTemplatesAndBlanks() {
        let template = PlanItem(title: "Stretch", date: today, isTemplate: true)
        #expect(DuplicateDetector.match(for: ImportDraft(title: "Stretch", date: today), in: [template]) == nil)
        let plain = PlanItem(title: "", date: today)
        #expect(DuplicateDetector.match(for: ImportDraft(title: "  ", date: today), in: [plain]) == nil)
    }

    // MARK: Duplicates pile

    @Test("flagDuplicates moves matching drafts to the pile, and keep or discard resolves them")
    func duplicatesPile() {
        let viewModel = MarkdownImportViewModel()
        viewModel.drafts = [ImportDraft(title: "Same", date: today), ImportDraft(title: "New", date: today)]
        viewModel.flagDuplicates(in: [PlanItem(title: "same", date: today)])
        #expect(viewModel.duplicateDrafts.map(\.title) == ["Same"])
        #expect(viewModel.boardDrafts.map(\.title) == ["New"])

        viewModel.keep(viewModel.duplicateDrafts[0].id)
        #expect(viewModel.duplicateDrafts.isEmpty)
        #expect(viewModel.boardDrafts.count == 2)

        viewModel.discard(viewModel.drafts[0].id)
        #expect(viewModel.drafts.count == 1)
    }

    // MARK: Board actions

    @Test("move changes the segment and clears any time, so a timed draft behaves like a dropped Cockpit pill")
    func moveClearsTime() {
        let viewModel = MarkdownImportViewModel()
        viewModel.drafts = [ImportDraft(title: "A", date: today, section: .morning, deadline: .now)]
        viewModel.move(viewModel.drafts[0].id, to: .evening)
        #expect(viewModel.drafts[0].section == .evening)
        #expect(viewModel.drafts[0].deadline == nil)
        viewModel.move(viewModel.drafts[0].id, to: nil)
        #expect(viewModel.drafts[0].section == nil)
    }

    @Test("addContext adds without removing others or duplicating, and removeContext removes one")
    func contextsAreManyToMany() {
        let viewModel = MarkdownImportViewModel()
        viewModel.drafts = [ImportDraft(title: "A", date: today)]
        let id = viewModel.drafts[0].id
        let work = PlanCategory(name: "Work")
        let home = PlanCategory(name: "Home")
        viewModel.addContext(work, to: id)
        viewModel.addContext(home, to: id)
        viewModel.addContext(work, to: id)
        #expect(viewModel.drafts[0].categories.map(\.name) == ["Work", "Home"])
        viewModel.removeContext(work, from: id)
        #expect(viewModel.drafts[0].categories.map(\.name) == ["Home"])
        viewModel.clearContexts(of: id)
        #expect(viewModel.drafts[0].categories.isEmpty)
    }

    @Test("toggleFlag flips the flag and replace swaps in an edited copy")
    func flagAndReplace() {
        let viewModel = MarkdownImportViewModel()
        viewModel.drafts = [ImportDraft(title: "A", date: today)]
        let id = viewModel.drafts[0].id
        viewModel.toggleFlag(id)
        #expect(viewModel.drafts[0].isFlagged)
        var edited = viewModel.drafts[0]
        edited.title = "Renamed"
        viewModel.replace(edited)
        #expect(viewModel.drafts[0].title == "Renamed")
    }

    @Test("discardDuplicates drops every draft in the pile and leaves the board alone")
    func discardDuplicatesDropsPile() {
        let viewModel = MarkdownImportViewModel()
        let match = DuplicateMatch(title: "A", date: today, section: nil)
        viewModel.drafts = [
            ImportDraft(title: "A", date: today, possibleDuplicate: match),
            ImportDraft(title: "B", date: today, possibleDuplicate: match),
            ImportDraft(title: "C", date: today),
        ]
        viewModel.discardDuplicates()
        #expect(viewModel.drafts.map(\.title) == ["C"])
    }

    @Test("replace rechecks duplicates when the title or day changed, and leaves them alone otherwise")
    func replaceRechecksDuplicates() {
        let viewModel = MarkdownImportViewModel()
        viewModel.drafts = [ImportDraft(title: "New", date: today)]
        viewModel.flagDuplicates(in: [PlanItem(title: "Call Mom", date: today)])
        #expect(viewModel.duplicateDrafts.isEmpty)

        var edited = viewModel.drafts[0]
        edited.notes = "Just a note"
        viewModel.replace(edited)
        #expect(viewModel.duplicateDrafts.isEmpty)

        edited.title = "call mom"
        viewModel.replace(edited)
        #expect(viewModel.duplicateDrafts.map(\.title) == ["call mom"])

        edited.title = "Something else"
        viewModel.replace(edited)
        #expect(viewModel.duplicateDrafts.isEmpty)
    }

    @Test("homeSection is the draft's own segment, else the one containing its time, else Open")
    func homeSectionResolution() {
        let nineThirty = Calendar.current.date(bySettingHour: 9, minute: 30, second: 0, of: today)
        #expect(ImportDraft(title: "A", date: today, section: .evening).homeSection == .evening)
        #expect(ImportDraft(title: "B", date: today, deadline: nineThirty).homeSection == .morning)
        #expect(ImportDraft(title: "C", date: today).homeSection == nil)
    }

    // MARK: Select mode

    @Test("Moving the selection moves only the selected drafts, clears it, and stays in select mode")
    func moveSelection() {
        let viewModel = MarkdownImportViewModel()
        viewModel.drafts = [
            ImportDraft(title: "A", date: today, section: .morning),
            ImportDraft(title: "B", date: today, section: .morning),
            ImportDraft(title: "C", date: today, section: .morning),
        ]
        viewModel.isSelecting = true
        viewModel.toggleSelection(viewModel.drafts[0].id)
        viewModel.toggleSelection(viewModel.drafts[2].id)
        viewModel.moveSelection(to: .evening)
        #expect(viewModel.drafts.map(\.section) == [.evening, .morning, .evening])
        #expect(viewModel.selection.isEmpty)
        #expect(viewModel.isSelecting)
    }

    @Test("Select all, toggle, discard and end selecting keep the selection consistent")
    func selectionLifecycle() {
        let viewModel = MarkdownImportViewModel()
        viewModel.drafts = [ImportDraft(title: "A", date: today), ImportDraft(title: "B", date: today)]
        viewModel.selectAll()
        #expect(viewModel.selection.count == 2)
        viewModel.toggleSelection(viewModel.drafts[0].id)
        #expect(viewModel.selection.count == 1)
        viewModel.discard(viewModel.drafts[1].id)
        #expect(viewModel.selection.isEmpty)
        viewModel.isSelecting = true
        viewModel.selectAll()
        viewModel.endSelecting()
        #expect(!viewModel.isSelecting && viewModel.selection.isEmpty)
    }

    // MARK: Draft mode in the item form

    @Test("Saving the item form in draft mode hands back the edited draft and stores nothing")
    func draftFormSaveDoesNotStore() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: PlanItem.self, PlanCategory.self, configurations: config)
        let context = ModelContext(container)

        var saved: ImportDraft?
        let draft = ImportDraft(title: "Original", date: today, section: .morning)
        let form = ItemFormViewModel(draft: draft) { saved = $0 }
        #expect(form.isDraft)
        #expect(form.title == "Original")
        #expect(form.daySection == .morning)

        form.title = "  Edited "
        form.notes = "A note"
        form.isFlagged = true
        form.daySection = .evening
        form.save(in: context)

        #expect(saved?.id == draft.id)
        #expect(saved?.title == "Edited")
        #expect(saved?.notes == "A note")
        #expect(saved?.isFlagged == true)
        #expect(saved?.section == .evening)
        #expect(try context.fetch(FetchDescriptor<PlanItem>()).isEmpty)
    }
}
