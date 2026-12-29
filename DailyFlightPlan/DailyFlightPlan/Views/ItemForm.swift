//
//  ItemForm.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData

struct ItemForm: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.recurringTemplatesChanged) private var recurringTemplatesChanged

    @Query(sort: \PlanCategory.name) private var allCategories: [PlanCategory]

    @State private var viewModel: ItemFormViewModel
    @State private var showDemoteAlert = false
    private let isCreate: Bool
    private let isNewRoutine: Bool

    init(date: Date, section: DaySection? = nil) {
        isCreate = true
        isNewRoutine = false
        _viewModel = State(initialValue: ItemFormViewModel(date: date, section: section))
    }

    init(item: PlanItem) {
        isCreate = false
        isNewRoutine = false
        _viewModel = State(initialValue: ItemFormViewModel(item: item))
    }

    init(templateWeekdays: Set<Locale.Weekday>, section: DaySection? = nil) {
        isCreate = true
        isNewRoutine = true
        _viewModel = State(initialValue: ItemFormViewModel(templateWeekdays: templateWeekdays, section: section))
    }

    /// Edit an import draft: Save hands the edited copy to `onSave` instead of storing it.
    init(draft: ImportDraft, onSave: @escaping (ImportDraft) -> Void) {
        isCreate = false
        isNewRoutine = false
        _viewModel = State(initialValue: ItemFormViewModel(draft: draft, onSave: onSave))
    }

    var body: some View {
        NavigationStack {
            Form {
                titleAndNotesSection
                detailsSection
                scheduleSection
                if !viewModel.isEditingInstance && !viewModel.isDraft {
                    recurringSection
                }
                if !allCategories.isEmpty {
                    categoriesSection
                }
            }
            .navigationTitle(
                !isCreate ? (viewModel.isEditingTemplate ? "Edit Routine" : "Edit Item") :
                isNewRoutine ? "New Routine" : "New Item"
            )
            .inlineNavigationTitle()
            .alert("Stop Repeating?", isPresented: $showDemoteAlert) {
                Button("Stop Routine", role: .destructive) {
                    viewModel.save(in: modelContext)
                    if !viewModel.isDraft { recurringTemplatesChanged?() }
                    dismiss()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This routine will no longer repeat. Past completions will be kept as standalone items.")
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if viewModel.willDemoteTemplate {
                            showDemoteAlert = true
                        } else {
                            viewModel.save(in: modelContext)
                            // A draft edit never touches the store, so there is nothing to refresh.
                            if !viewModel.isDraft { recurringTemplatesChanged?() }
                            dismiss()
                        }
                    }
                    .disabled(!viewModel.isValid)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 400, minHeight: 480)
        #endif
    }

    // MARK: Sections

    @ViewBuilder
    private var titleAndNotesSection: some View {
        Section {
            TextField("Title", text: Bindable(viewModel).title)
            ItemNotesPreviewButton(title: viewModel.title, notes: Bindable(viewModel).notes, emptyPrompt: "Notes")
        }
    }

    @ViewBuilder
    private var detailsSection: some View {
        Section("Details") {
            if !viewModel.isEditingInstance {
                DatePicker("Date", selection: Bindable(viewModel).date, displayedComponents: .date)
            }
            Toggle(isOn: Bindable(viewModel).isFlagged) {
                Label("Flagged", systemImage: "flag.fill")
            }
            .tint(.red)
        }
    }

    @ViewBuilder
    private var scheduleSection: some View {
        Section("Schedule") {
            Toggle("Specific Time", isOn: Bindable(viewModel).hasDeadline)
            if viewModel.hasDeadline {
                DatePicker("Time", selection: Bindable(viewModel).deadline, displayedComponents: .hourAndMinute)
            } else {
                Picker("Segment", selection: Bindable(viewModel).daySection) {
                    Text("Open").tag(Optional<DaySection>.none)
                    ForEach(DaySection.allCases) { section in
                        Text(section.displayName).tag(Optional(section))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var recurringSection: some View {
        Section("Recurring") {
            Text("Make it a routine")
            weekdayPicker
        }
    }

    @ViewBuilder
    private var categoriesSection: some View {
        Section("Context") {
            #if os(macOS)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(allCategories) { category in
                        categoryRow(for: category)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 7)
                        if category.persistentModelID != allCategories.last?.persistentModelID {
                            Divider()
                        }
                    }
                }
            }
            .frame(maxHeight: 200)
            #else
            ForEach(allCategories) { category in
                categoryRow(for: category)
            }
            #endif
        }
    }

    @ViewBuilder
    private func categoryRow(for category: PlanCategory) -> some View {
        let isSelected = viewModel.selectedCategories.contains {
            $0.persistentModelID == category.persistentModelID
        }
        Button {
            if isSelected {
                viewModel.selectedCategories.removeAll {
                    $0.persistentModelID == category.persistentModelID
                }
            } else {
                viewModel.selectedCategories.append(category)
            }
        } label: {
            HStack {
                Text(category.name)
                    .foregroundStyle(.primary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Weekday picker

    private static let weekdays: [(Locale.Weekday, String)] = [
        (.sunday, "Su"), (.monday, "M"), (.tuesday, "T"),
        (.wednesday, "W"), (.thursday, "Th"), (.friday, "F"), (.saturday, "Sa")
    ]

    private var weekdayPicker: some View {
        HStack(spacing: 6) {
            ForEach(0..<Self.weekdays.count, id: \.self) { i in
                let (weekday, label) = Self.weekdays[i]
                let isOn = viewModel.recurringWeekdays.contains(weekday)
                Button {
                    if isOn {
                        viewModel.recurringWeekdays.removeAll { $0 == weekday }
                    } else {
                        viewModel.recurringWeekdays.append(weekday)
                    }
                } label: {
                    Text(label)
                        .font(.caption.bold())
                        .frame(width: 36, height: 36)
                        .background(
                            isOn ? Color.accentColor : Color.secondary.opacity(0.15),
                            in: Circle()
                        )
                        .foregroundStyle(isOn ? .white : .primary)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }
}

#if DEBUG

#Preview("Create") {
    ItemForm(date: .now)
        .injectMockServices()
        .modelContainer(try! ModelContainer.inMemorySampleContainer())
}

#Preview("Edit") {
    let item = PlanItem(
        title: "Team standup",
        notes: "Check in with the team",
        isFlagged: true,
        deadline: Calendar.current.date(bySettingHour: 9, minute: 30, second: 0, of: .now),
        recurringWeekdays: [.monday, .wednesday, .friday]
    )
    ItemForm(item: item)
        .injectMockServices()
        .modelContainer(try! ModelContainer.inMemorySampleContainer())
}

#endif
