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

    private enum Board: String, CaseIterable, Identifiable {
        case segments = "Segments"
        case contexts = "Contexts"
        var id: String { rawValue }
    }

    @State private var board: Board
    @State private var editing: ImportDraft?

    init(viewModel: MarkdownImportViewModel, date: Date, showsContexts: Bool = false, onBack: @escaping () -> Void) {
        self.viewModel = viewModel
        self.date = date
        self.onBack = onBack
        _board = State(initialValue: showsContexts ? .contexts : .segments)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                boardToggle
                if board == .segments { selectRow }
                switch board {
                case .segments:
                    ImportSegmentBoard(viewModel: viewModel, onEdit: { editing = $0 })
                case .contexts:
                    ImportContextBoard(viewModel: viewModel, onEdit: { editing = $0 })
                }
                Button("← Back to text", action: onBack)
                    .font(CockpitStyle.mono(.footnote, weight: .semibold))
                    .foregroundStyle(CockpitStyle.routeBlue)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .background { CockpitStyle.background.ignoresSafeArea() }
        .tint(CockpitStyle.ink)
        .safeAreaInset(edge: .bottom) {
            if viewModel.isSelecting && board == .segments { selectionBar }
        }
        .onChange(of: board) { _, new in
            if new == .contexts { viewModel.endSelecting() }
        }
        .sheet(item: $editing) { draft in
            // Edits go back to the board only; nothing is stored until Add.
            ItemFormRouter(draft: draft) { viewModel.replace($0) }
        }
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

    private var boardToggle: some View {
        HStack(spacing: 0) {
            ForEach(Board.allCases) { option in
                let isOn = board == option
                Button { board = option } label: {
                    Text(option.rawValue)
                        .font(CockpitStyle.mono(.subheadline, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(isOn ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? CockpitStyle.highlighter : Color.clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .background(CockpitStyle.surface)
        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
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
