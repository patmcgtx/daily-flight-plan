//
//  ImportReviewView.swift
//  DailyFlightPlan
//
// Step two of import: the sort board. A Segments / Contexts toggle flips between the two views over
// the same drafts; tapping a pill edits it in the normal item form without saving anything.
import SwiftUI
import SwiftData

struct ImportReviewView: View {
    let viewModel: MarkdownImportViewModel
    let date: Date
    let onBack: () -> Void
    /// Commits the board. Only offered on the last step (Boarding).
    let onAdd: () -> Void

    /// Check In: four fixed, ordered steps. Security screens out duplicates, Schedule
    /// sorts items into day segments, and Baggage Tags assigns each item's contexts (a tag says
    /// where a bag belongs, as a context does for an item), and Boarding
    /// is the final read-through of everything before Add.
    private enum Step: Int, CaseIterable, Identifiable {
        case duplicates, segments, contexts, boarding
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .duplicates: "Security"
            case .segments: "Schedule"
            case .contexts: "Baggage Tags"
            case .boarding: "Boarding"
            }
        }
    }

    @State private var step: Step
    @State private var editing: ImportDraft?

    init(viewModel: MarkdownImportViewModel, date: Date, showsContexts: Bool = false, showsBoarding: Bool = false,
         onBack: @escaping () -> Void, onAdd: @escaping () -> Void) {
        self.viewModel = viewModel
        self.date = date
        self.onBack = onBack
        self.onAdd = onAdd
        _step = State(initialValue: showsBoarding ? .boarding : (showsContexts ? .contexts : .duplicates))
    }

    private var steps: [Step] { Step.allCases }

    /// Duplicates must be cleared at security before moving on, since unresolved ones are not added.
    private var canAdvance: Bool { step != .duplicates || viewModel.duplicateDrafts.isEmpty }

    private var previousStep: Step? { steps.firstIndex(of: step).flatMap { $0 > 0 ? steps[$0 - 1] : nil } }
    private var nextStep: Step? {
        steps.firstIndex(of: step).flatMap { $0 + 1 < steps.count ? steps[$0 + 1] : nil }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                stepIndicator
                if step == .segments { selectRow }
                switch step {
                case .duplicates:
                    ImportDuplicatesStep(viewModel: viewModel, onEdit: { editing = $0 })
                case .segments:
                    ImportSegmentBoard(viewModel: viewModel, onEdit: { editing = $0 })
                case .contexts:
                    ImportContextBoard(viewModel: viewModel, onEdit: { editing = $0 })
                case .boarding:
                    ImportBoardingStep(viewModel: viewModel, onEdit: { editing = $0 })
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .background { CockpitStyle.background.ignoresSafeArea() }
        .tint(CockpitStyle.ink)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if viewModel.isSelecting && step == .segments { selectionBar }
                navigationBar
            }
        }
        .onChange(of: step) { _, new in
            if new != .segments { viewModel.endSelecting() }
        }
        // An edit can turn a draft into a possible duplicate; send the user back to Security.
        .onChange(of: viewModel.duplicateDrafts.count) { _, count in
            if count > 0 && step != .duplicates { step = .duplicates }
        }
        .sheet(item: $editing) { draft in
            // Edits go back to the board only; nothing is stored until Add.
            ItemFormRouter(draft: draft) { viewModel.replace($0) }
        }
    }

    /// Progress through the steps. Purely a display: the flow is strictly sequential, so moving
    /// is done with Back and Next. Only the current step shows its name, so four fit on a phone.
    private var stepIndicator: some View {
        HStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, option in
                let isOn = step == option
                Text(isOn ? "\(index + 1) \(option.title)" : "\(index + 1)")
                    .font(CockpitStyle.mono(.caption, weight: .bold))
                    .cockpitUppercase()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(isOn ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink.opacity(0.45))
                    .padding(.horizontal, 8)
                    .frame(maxWidth: isOn ? .infinity : 48, minHeight: 44)
                    .background(isOn ? CockpitStyle.highlighter : Color.clear)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Step \(index + 1) of \(steps.count): \(option.title)")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .background(CockpitStyle.surface)
        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
        .animation(.easeInOut(duration: 0.2), value: step)
    }

    /// Back / Next along the bottom. Back from the first step returns to the pasted text; the
    /// last step has no Next because the toolbar's Add finishes the import.
    private var navigationBar: some View {
        HStack(spacing: 12) {
            Button {
                if let previousStep { step = previousStep } else { onBack() }
            } label: {
                Text(previousStep == nil ? "← Paste" : "← \(previousStep?.title ?? "")")
                    .font(CockpitStyle.mono(.subheadline, weight: .semibold))
                    .foregroundStyle(CockpitStyle.routeBlue)
                    .frame(minHeight: 44)
            }
            Spacer()
            if let nextStep {
                Button { step = nextStep } label: {
                    Text("Next: \(nextStep.title) →")
                        .font(CockpitStyle.mono(.subheadline, weight: .bold))
                        .foregroundStyle(CockpitStyle.inkOnHighlighter)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(CockpitStyle.highlighter, ignoresSafeAreaEdges: [])
                        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
                }
                .disabled(!canAdvance)
                .opacity(canAdvance ? 1 : 0.4)
            } else {
                Button(action: onAdd) {
                    Text("Add \(viewModel.boardDrafts.count)")
                        .font(CockpitStyle.mono(.subheadline, weight: .bold))
                        .foregroundStyle(CockpitStyle.inkOnHighlighter)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(CockpitStyle.highlighter, ignoresSafeAreaEdges: [])
                        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
                }
                .disabled(viewModel.boardDrafts.isEmpty || !viewModel.duplicateDrafts.isEmpty)
                .opacity(viewModel.boardDrafts.isEmpty ? 0.4 : 1)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .background(CockpitStyle.surface)
        .overlay(alignment: .top) { Rectangle().fill(CockpitStyle.border).frame(height: 1.5) }
    }

    private var header: some View {
        Text("Check In")
            .font(CockpitStyle.mono(.title2, weight: .bold))
            .cockpitUppercase()
            .tracking(1.5)
            .foregroundStyle(CockpitStyle.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .cockpitCard()
            .accessibilityAddTraits(.isHeader)
    }

    /// Select / Done control for multi-select (Segments board only).
    private var selectRow: some View {
        HStack {
            Spacer()
            Button(viewModel.isSelecting ? "Done" : "Select") {
                if viewModel.isSelecting { viewModel.endSelecting() } else { viewModel.isSelecting = true }
            }
            .font(CockpitStyle.mono(.subheadline, weight: .bold))
            .cockpitUppercase()
            .foregroundStyle(CockpitStyle.routeBlue)
            .frame(minHeight: 44)
        }
    }

    /// Bottom bar while selecting: count, select all / clear, and a "Move to" menu.
    private var selectionBar: some View {
        HStack(spacing: 12) {
            Text("\(viewModel.selection.count) SELECTED")
                .font(CockpitStyle.mono(.caption, weight: .bold))
                .foregroundStyle(CockpitStyle.ink)
            Spacer()
            Button(viewModel.selection.isEmpty ? "Select all" : "Clear") {
                if viewModel.selection.isEmpty { viewModel.selectAll() } else { viewModel.selection = [] }
            }
            .font(CockpitStyle.mono(.caption, weight: .semibold))
            .foregroundStyle(CockpitStyle.routeBlue)
            Menu {
                Button("Open") { withAnimation { viewModel.moveSelection(to: nil) } }
                ForEach(DaySection.allCases) { section in
                    Button(section.displayName) { withAnimation { viewModel.moveSelection(to: section) } }
                }
            } label: {
                Text("Move to…")
                    .font(CockpitStyle.mono(.caption, weight: .bold))
                    .foregroundStyle(CockpitStyle.inkOnHighlighter)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(CockpitStyle.highlighter)
                    .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
            }
            .disabled(viewModel.selection.isEmpty)
        }
        .padding(.horizontal, 16)
        .background(CockpitStyle.surface)
        .overlay(alignment: .top) { Rectangle().fill(CockpitStyle.border).frame(height: 1.5) }
    }
}

#if DEBUG

/// Sample board: AI-placed drafts across segments, one flagged, one with a note, contexts on a
/// couple, and one waiting in the duplicates pile.
@MainActor
private func importPreview(showsContexts: Bool = false, showsBoarding: Bool = false, selecting: Bool = false) -> some View {
    let container = try! ModelContainer.inMemorySampleContainer()
    let context = container.mainContext
    let work = PlanCategory(name: "Work")
    let home = PlanCategory(name: "Home")
    let health = PlanCategory(name: "Health")
    [work, home, health].forEach { context.insert($0) }

    let model = MarkdownImportViewModel()
    let today = Calendar.current.startOfDay(for: .now)
    model.drafts = [
        ImportDraft(title: "Take vitamins", date: today, section: .firstThing, categories: [health]),
        ImportDraft(title: "Send quarterly report", date: today, notes: "Attach revised numbers",
                    isFlagged: true, section: .morning, categories: [work]),
        ImportDraft(title: "Team standup", date: today, section: .morning,
                    deadline: Calendar.current.date(bySettingHour: 9, minute: 30, second: 0, of: today),
                    categories: [work, home, health]),
        ImportDraft(title: "Buy groceries", date: today, section: .evening, categories: [home]),
        ImportDraft(title: "Call the dentist", date: today),
        ImportDraft(title: "Water the plants", date: today, section: .evening,
                    possibleDuplicate: DuplicateMatch(title: "Water the plants", date: today, section: .afternoon)),
    ]
    if selecting {
        model.isSelecting = true
        model.selection = Set(model.drafts.prefix(2).map(\.id))
    }
    return NavigationStack {
        ImportReviewView(viewModel: model, date: today, showsContexts: showsContexts, showsBoarding: showsBoarding, onBack: {}, onAdd: {})
            .navigationTitle("")
            .inlineNavigationTitle()
    }
    .modelContainer(container)
    .injectMockServices()
}

#Preview("Sort board") { importPreview() }

#Preview("Sort board (dark)") { importPreview().preferredColorScheme(.dark) }

#Preview("Selecting") { importPreview(selecting: true) }

#Preview("Boarding") { importPreview(showsBoarding: true) }

#Preview("Contexts") { importPreview(showsContexts: true) }

#endif
