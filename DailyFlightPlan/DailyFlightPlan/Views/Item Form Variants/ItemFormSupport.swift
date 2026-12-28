//
//  ItemFormSupport.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData

/// What an item form is being opened for. Replaces the three `ItemForm` initializers so every
/// variant (and the router) can share one entry point.
enum ItemFormMode {
    case create(date: Date, section: DaySection?)
    case edit(PlanItem)
    case newRoutine(weekdays: Set<Locale.Weekday>, section: DaySection?)
    /// An import draft: edits go back through `onSave` and nothing is stored.
    case draft(ImportDraft, onSave: (ImportDraft) -> Void)

    @MainActor
    func makeViewModel() -> ItemFormViewModel {
        switch self {
        case .create(let date, let section):
            ItemFormViewModel(date: date, section: section)
        case .edit(let item):
            ItemFormViewModel(item: item)
        case .newRoutine(let weekdays, let section):
            ItemFormViewModel(templateWeekdays: weekdays, section: section)
        case .draft(let draft, let onSave):
            ItemFormViewModel(draft: draft, onSave: onSave)
        }
    }
}

/// Runs the shared "Save" flow for a form variant: confirm if saving would stop a routine
/// repeating, then save, refresh routine instances and dismiss. A variant just sets
/// `saveRequested = true` from its own save control.
struct ItemFormSaveFlow: ViewModifier {

    let viewModel: ItemFormViewModel
    @Binding var saveRequested: Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.recurringTemplatesChanged) private var recurringTemplatesChanged

    @State private var showDemoteAlert = false

    func body(content: Content) -> some View {
        content
            .onChange(of: saveRequested) { _, requested in
                guard requested else { return }
                saveRequested = false
                if viewModel.willDemoteTemplate {
                    showDemoteAlert = true
                } else {
                    commit()
                }
            }
            .alert("Stop Repeating?", isPresented: $showDemoteAlert) {
                Button("Stop Routine", role: .destructive) { commit() }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This routine will no longer repeat. Past completions will be kept as standalone items.")
            }
    }

    private func commit() {
        viewModel.save(in: modelContext)
        // A draft edit never touches the store, so there is nothing to refresh.
        if !viewModel.isDraft { recurringTemplatesChanged?() }
        dismiss()
    }
}

extension View {
    func itemFormSaveFlow(viewModel: ItemFormViewModel, saveRequested: Binding<Bool>) -> some View {
        modifier(ItemFormSaveFlow(viewModel: viewModel, saveRequested: saveRequested))
    }

    /// A hard 1.5pt ink border in the filed-form style.
    func paperBorder(_ width: CGFloat = 1.5) -> some View {
        overlay(Rectangle().strokeBorder(CockpitStyle.border, lineWidth: width))
    }
}

/// Squared, hard-bordered weekday toggles for a routine's schedule. Shown only for routines.
struct ItemFormWeekdayBoxes: View {

    let viewModel: ItemFormViewModel

    private static let weekdays: [(Locale.Weekday, String)] = [
        (.sunday, "SU"), (.monday, "MO"), (.tuesday, "TU"), (.wednesday, "WE"),
        (.thursday, "TH"), (.friday, "FR"), (.saturday, "SA")
    ]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Self.weekdays, id: \.0) { weekday, label in
                let isOn = viewModel.recurringWeekdays.contains(weekday)
                Button {
                    viewModel.toggle(weekday)
                } label: {
                    Text(label)
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .foregroundStyle(isOn ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(isOn ? CockpitStyle.highlighter : Color.clear)
                        .paperBorder()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(weekday.accessibilityName)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

private extension Locale.Weekday {
    var accessibilityName: String {
        switch self {
        case .sunday: "Sunday"
        case .monday: "Monday"
        case .tuesday: "Tuesday"
        case .wednesday: "Wednesday"
        case .thursday: "Thursday"
        case .friday: "Friday"
        case .saturday: "Saturday"
        @unknown default: "Day"
        }
    }
}

#if DEBUG

/// Preview helper: wraps a form variant with mock services, sample data and a set of contexts
/// (the sample container has none, and context selection is the part worth looking at).
@MainActor
func previewItemFormEnvironment<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
    let container = try! ModelContainer.inMemorySampleContainer()
    for name in ["Health", "Work", "Home", "Personal", "Errands", "Family"] {
        container.mainContext.insert(PlanCategory(name: name))
    }
    return content()
        .injectMockServices()
        .modelContainer(container)
}


/// Preview helper: like `previewItemFormEnvironment`, but also hands the content a realistic
/// item with two contexts selected — the state worth screenshotting for comparisons.
@MainActor
func previewFilledItemForm<Content: View>(
    isFlagged: Bool = false, @ViewBuilder _ content: (PlanItem) -> Content
) -> some View {
    let container = try! ModelContainer.inMemorySampleContainer()
    let context = container.mainContext
    let categories = ["Health", "Work", "Home", "Personal", "Errands", "Family"]
        .map { PlanCategory(name: $0) }
    categories.forEach { context.insert($0) }
    let item = PlanItem(
        title: "Clean the kitchen", notes: "Remember the sink!",
        isFlagged: isFlagged, date: .now, daySection: .afternoon
    )
    context.insert(item)
    item.categories = categories.filter { ["Home", "Errands"].contains($0.name) }
    return content(item)
        .injectMockServices()
        .modelContainer(container)
}

#Preview("Classic — filled") {
    previewFilledItemForm { ItemForm(item: $0) }
}
#endif
