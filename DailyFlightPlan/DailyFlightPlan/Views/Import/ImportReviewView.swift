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

    /// The sequential flow: resolve duplicates (only if the paste had any), sort items into
    /// segments, then tag them with contexts.
    private enum Step: Int, CaseIterable, Identifiable {
        case duplicates, segments, contexts
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .duplicates: "Duplicates"
            case .segments: "Segments"
            case .contexts: "Contexts"
            }
        }
    }

    /// Decided once, so resolving the last duplicate doesn't make the step vanish underneath you.
    private let hasDuplicatesStep: Bool
    @State private var step: Step
    @State private var editing: ImportDraft?

    init(viewModel: MarkdownImportViewModel, date: Date, showsContexts: Bool = false, onBack: @escaping () -> Void) {
        self.viewModel = viewModel
        self.date = date
        self.onBack = onBack
        let hasDuplicates = !viewModel.duplicateDrafts.isEmpty
        hasDuplicatesStep = hasDuplicates
        _step = State(initialValue: hasDuplicates ? .duplicates : (showsContexts ? .contexts : .segments))
    }

    private var steps: [Step] { Step.allCases.filter { hasDuplicatesStep || $0 != .duplicates } }

    /// Duplicates must be resolved before moving on, since unresolved ones are not added.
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
        .sheet(item: $editing) { draft in
            // Edits go back to the board only; nothing is stored until Add.
            ItemFormRouter(draft: draft) { viewModel.replace($0) }
        }
    }

    /// "Step N of M" plus one tab per step. Completed steps can be revisited; later ones unlock
    /// once the duplicates are resolved.
    private var stepIndicator: some View {
        HStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, option in
                let isOn = step == option
                let isReachable = option.rawValue <= step.rawValue || canAdvance
                Button { step = option } label: {
                    Text("\(index + 1) \(option.title)")
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(isOn ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                        .opacity(isReachable ? 1 : 0.4)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? CockpitStyle.highlighter : Color.clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!isReachable)
                .accessibilityLabel("Step \(index + 1) of \(steps.count): \(option.title)")
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .background(CockpitStyle.surface)
        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
    }

    /// Back / Next along the bottom. Back from the first step returns to the pasted text; the
    /// last step has no Next because the toolbar's Add finishes the import.
    private var navigationBar: some View {
        HStack(spacing: 12) {
            Button {
                if let previousStep { step = previousStep } else { onBack() }
            } label: {
                Text(previousStep == nil ? "← Text" : "← \(previousStep?.title ?? "")")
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
                Text("Tap Add to finish")
                    .font(CockpitStyle.mono(.caption, weight: .semibold))
                    .foregroundStyle(CockpitStyle.muted)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .background(CockpitStyle.surface)
        .overlay(alignment: .top) { Rectangle().fill(CockpitStyle.border).frame(height: 1.5) }
    }

    private var header: some View {
        let waiting = viewModel.duplicateDrafts.count
        return VStack(alignment: .leading, spacing: 4) {
            Text("Import")
                .font(CockpitStyle.mono(.caption, weight: .semibold))
                .cockpitUppercase()
                .tracking(1.5)
                .foregroundStyle(CockpitStyle.muted)
            Text(date.formatted(.dateTime.weekday(.wide).month().day()))
                .font(CockpitStyle.mono(.title2, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.ink)
            Text(String(format: "%02d TO ADD", viewModel.boardDrafts.count)
                 + (waiting > 0 ? " · \(waiting) DUPLICATE\(waiting == 1 ? "" : "S") WAITING" : ""))
                .font(CockpitStyle.mono(.caption, weight: .semibold))
                .foregroundStyle(CockpitStyle.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .cockpitCard()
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
private func importPreview(showsContexts: Bool = false, selecting: Bool = false) -> some View {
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
        ImportReviewView(viewModel: model, date: today, showsContexts: showsContexts, onBack: {})
            .navigationTitle("Sort Items")
            .inlineNavigationTitle()
    }
    .modelContainer(container)
    .injectMockServices()
}

#Preview("Sort board") { importPreview() }

#Preview("Sort board (dark)") { importPreview().preferredColorScheme(.dark) }

#Preview("Selecting") { importPreview(selecting: true) }

#Preview("Contexts") { importPreview(showsContexts: true) }

#endif
