//
//  IntakeReviewTests.swift
//  DailyFlightPlanTests
//

import Testing
import SwiftData
import Foundation
@testable import DailyFlightPlan

@MainActor
struct IntakeReviewTests {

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

    @Test("match finds a same-titled one-off item within one day, and ignores farther days",
          arguments: [(0, true), (1, true), (-1, true), (2, false), (-3, false)])
    func matchDayWindow(offset: Int, isMatch: Bool) {
        let existing = [PlanItem(title: "call mom", date: day(offset), daySection: .evening)]
        let candidate = IntakeCandidate(title: "Call  Mom", section: .morning)
        let found = DuplicateDetector.match(for: candidate, in: existing, near: today)
        #expect((found != nil) == isMatch)
    }

    @Test("match ignores routine templates and blank titles")
    func matchSkipsTemplatesAndBlanks() {
        let template = PlanItem(title: "Stretch", date: today, isTemplate: true)
        #expect(DuplicateDetector.match(for: IntakeCandidate(title: "Stretch", section: nil), in: [template], near: today) == nil)
        let plain = PlanItem(title: "", date: today)
        #expect(DuplicateDetector.match(for: IntakeCandidate(title: "  ", section: nil), in: [plain], near: today) == nil)
    }

    // MARK: Bulk actions

    private func makeModel() -> IntakeReviewViewModel {
        let model = IntakeReviewViewModel()
        model.candidates = [
            IntakeCandidate(title: "A", section: nil),
            IntakeCandidate(title: "B", section: nil),
        ]
        return model
    }

    @Test("Bulk actions apply to every candidate when nothing is selected")
    func bulkAppliesToAll() {
        let model = makeModel()
        model.setSection(.morning)
        model.setFlagged(true)
        #expect(model.candidates.allSatisfy { $0.section == .morning && $0.isFlagged })
    }

    @Test("Bulk actions apply only to the selection when there is one")
    func bulkAppliesToSelection() {
        let model = makeModel()
        model.toggleSelected(model.candidates[1].id)
        model.setSection(.evening)
        #expect(model.candidates.map(\.section) == [nil, .evening])
    }

    @Test("addCategory tags candidates once and removeCategory untags one")
    func categoryTagging() {
        let model = makeModel()
        let work = PlanCategory(name: "Work")
        model.addCategory(work)
        model.addCategory(work)
        #expect(model.candidates.allSatisfy { $0.categories.count == 1 })
        model.removeCategory(work, from: model.candidates[0].id)
        #expect(model.candidates.map(\.categories.count) == [0, 1])
    }

    @Test("delete removes the candidate and its selection")
    func deleteDropsSelection() {
        let model = makeModel()
        let id = model.candidates[0].id
        model.toggleSelected(id)
        model.delete(id)
        #expect(model.candidates.count == 1)
        #expect(model.selection.isEmpty)
    }

    // MARK: Commit

    @Test("commit carries notes, flag and contexts onto the created item")
    func commitCarriesNewFields() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: PlanItem.self, PlanCategory.self, configurations: config)
        let context = ModelContext(container)
        let work = PlanCategory(name: "Work")
        context.insert(work)

        let viewModel = MarkdownImportViewModel()
        viewModel.proposedItems = [
            IntakeCandidate(title: "Ship it", section: .morning, notes: "Before lunch",
                            isFlagged: true, categories: [work])
        ]
        viewModel.commit(to: context, on: today)

        let saved = try #require(try context.fetch(FetchDescriptor<PlanItem>()).first)
        #expect(saved.notes == "Before lunch")
        #expect(saved.isFlagged)
        #expect(saved.categories?.map(\.name) == ["Work"])
    }
}
