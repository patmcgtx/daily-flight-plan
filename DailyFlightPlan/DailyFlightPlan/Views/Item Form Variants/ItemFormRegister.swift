//
//  ItemFormRegister.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData
import Flow

// MARK: - Palette

private func dyn(_ light: Int, _ dark: Int) -> Color {
    func color(_ hex: Int) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
    return CockpitStyle.adaptive(light: color(light), dark: color(dark))
}

/// Colors for the Register item form (from the Figma Make concept).
enum RegisterPalette {
    static let page = dyn(0xF1EFE6, 0x0F1417)
    static let card = dyn(0xF7FAF9, 0x15222A)
    static let headerBand = dyn(0xE5EFEE, 0x1B2E37)
    static let segmentBand = dyn(0xEDF3F2, 0x182830)
    static let ink = dyn(0x172F38, 0xE6F0EF)
    static let codeInk = dyn(0x395963, 0x9CC3CC)
    static let secondary = dyn(0x48636B, 0x93AEB5)
    static let border = dyn(0xA4B6BA, 0x2E4650)
    static let divider = dyn(0xDCE6E6, 0x233840)
    static let chipOn = dyn(0x2E5B65, 0x6FD3C7)
    static let chipOnText = dyn(0xFFFFFF, 0x0F1417)
    static let chipOff = dyn(0x405F67, 0x7C9AA2)
    static let danger = dyn(0x863C31, 0xFF8C7A)
    static let field = dyn(0xFFFFFF, 0x0F1A20)
    static let fieldBorder = dyn(0x8A9FA3, 0x3C5560)
    static let selectedFill = dyn(0xD2E5E4, 0x24424A)
    static let disabledAmber = dyn(0xEBE1CD, 0x3A352A)
    static let navy = Color(red: 0x14 / 255, green: 0x2C / 255, blue: 0x36 / 255)
    static let navyLine = Color(red: 0x67 / 255, green: 0x8A / 255, blue: 0x98 / 255)
    static let navyText = Color(red: 0xBC / 255, green: 0xE0 / 255, blue: 0xE5 / 255)
    static let amber = Color(red: 0xF5 / 255, green: 0xBF / 255, blue: 0x62 / 255)
}

/// Variant C — "Register", from the Figma Make concept that pairs with the Register Maintenance
/// style. A plain "form" sheet on the Register palette: a coded header with a close button,
/// labelled bordered fields, schedule presets plus weekday toggles for routines, time + segment
/// side by side, and Delete / Save actions along the bottom.
struct ItemFormRegister: View {

    let mode: ItemFormMode

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.recurringTemplatesChanged) private var recurringTemplatesChanged
    @Query(sort: \PlanCategory.name) private var allCategories: [PlanCategory]

    @State private var viewModel: ItemFormViewModel
    @State private var saveRequested = false
    @State private var showDeleteConfirmation = false
    @FocusState private var isTitleFocused: Bool

    private typealias P = RegisterPalette

    private static let everyDay: Set<Locale.Weekday> = [
        .monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday
    ]
    private static let weekdaySet: Set<Locale.Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
    private static let weekendSet: Set<Locale.Weekday> = [.saturday, .sunday]
    private static let presets: [(String, Set<Locale.Weekday>)] = [
        ("Every Day", everyDay), ("Weekdays", weekdaySet), ("Weekends", weekendSet)
    ]
    private static let days: [(Locale.Weekday, String)] = [
        (.monday, "Mon"), (.tuesday, "Tue"), (.wednesday, "Wed"), (.thursday, "Thu"),
        (.friday, "Fri"), (.saturday, "Sat"), (.sunday, "Sun")
    ]

    init(mode: ItemFormMode) {
        self.mode = mode
        _viewModel = State(initialValue: mode.makeViewModel())
    }

    // MARK: Derived state

    private var editingItem: PlanItem? {
        if case .edit(let item) = mode { return item }
        return nil
    }

    private var isNewRoutine: Bool {
        if case .newRoutine = mode { return true }
        return false
    }

    /// A brand-new routine needs at least one day; editing one with none stops it repeating
    /// (the shared save flow confirms that first).
    private var canSave: Bool {
        viewModel.isValid && !(isNewRoutine && viewModel.recurringWeekdays.isEmpty)
    }

    private var noun: String { viewModel.isRoutine ? "routine" : "item" }

    private var formCode: String {
        if viewModel.isRoutine { return "MAINTENANCE / TEMPLATE" }
        if viewModel.isEditingInstance { return "MAINTENANCE / OCCURRENCE" }
        return "FLIGHT PLAN / ITEM"
    }

    private var selectedWeekdays: Set<Locale.Weekday> { Set(viewModel.recurringWeekdays) }

    private var scheduleName: String {
        let selected = selectedWeekdays
        if selected.isEmpty { return "Select at least one day." }
        if let preset = Self.presets.first(where: { $0.1 == selected }) { return preset.0 }
        return Self.days.filter { selected.contains($0.0) }.map(\.1).joined(separator: " · ")
    }

    private var unassignedCategories: [PlanCategory] {
        allCategories.filter { !viewModel.isSelected($0) }
    }

    // MARK: Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                nameField
                if viewModel.isRoutine { repeatsField }
                if viewModel.showsDate { dateField }
                timeAndSegment
                urgentToggle
                if !allCategories.isEmpty { contextField }
                notesField
                footer
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(P.card.ignoresSafeArea())
        .tint(P.ink)
        .itemFormSaveFlow(viewModel: viewModel, saveRequested: $saveRequested)
        .confirmationDialog(
            "Delete \(viewModel.title.isEmpty ? "this \(noun)" : "\"\(viewModel.title)\"")?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { deleteItem() }
            Button("Keep", role: .cancel) { }
        } message: {
            Text("Completed and canceled entries stay in the log.")
        }
        .task {
            if editingItem == nil { isTitleFocused = true }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 600)
        #endif
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(formCode)
                    .font(CockpitStyle.mono(.caption, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(P.codeInk)
                Text(editingItem == nil && !viewModel.isDraft ? "New \(noun)" : "Edit \(noun)")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(P.ink)
            }
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.medium))
                    .frame(width: 44, height: 44)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(P.fieldBorder, lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(P.ink)
            .accessibilityLabel("Close")
        }
    }

    private var nameField: some View {
        labeled(viewModel.isRoutine ? "Routine name" : "Item name") {
            TextField("", text: Bindable(viewModel).title,
                      prompt: Text(viewModel.isRoutine ? "e.g. Morning pages" : "What needs doing?")
                          .foregroundStyle(P.secondary),
                      axis: .vertical)
                .font(.body.weight(.semibold))
                .foregroundStyle(P.ink)
                .lineLimit(1...3)
                .focused($isTitleFocused)
                .inputBox()
        }
    }

    private var repeatsField: some View {
        labeled("Repeats on") {
            VStack(alignment: .leading, spacing: 8) {
                HFlow(itemSpacing: 8, rowSpacing: 8) {
                    ForEach(Self.presets, id: \.0) { name, set in
                        toggleChip(name, isOn: selectedWeekdays == set) {
                            viewModel.recurringWeekdays = Array(set)
                        }
                    }
                }
                // Seven across when they fit; wraps to a grid at large Dynamic Type sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) { dayButtons }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 4), count: 4), spacing: 4) {
                        dayButtons
                    }
                }
                Text(scheduleName)
                    .font(.subheadline)
                    .foregroundStyle(P.secondary)
            }
        }
    }

    @ViewBuilder
    private var dayButtons: some View {
        ForEach(Self.days, id: \.0) { day, label in
            toggleChip(label, isOn: selectedWeekdays.contains(day), minWidth: 44) {
                viewModel.toggle(day)
            }
        }
    }

    private var dateField: some View {
        labeled("Date") {
            DatePicker("Date", selection: Bindable(viewModel).date, displayedComponents: .date)
                .labelsHidden()
                .tint(P.chipOn)
        }
    }

    private var timeAndSegment: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 12) {
                labeled("Time (optional)") {
                    if viewModel.hasDeadline {
                        HStack(spacing: 4) {
                            DatePicker("Time", selection: Bindable(viewModel).deadline,
                                       displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .tint(P.chipOn)
                            Button {
                                viewModel.hasDeadline = false
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(P.secondary)
                            .accessibilityLabel("Clear time")
                        }
                        .frame(minHeight: 44)
                    } else {
                        Button {
                            viewModel.hasDeadline = true
                        } label: {
                            Label("Set time", systemImage: "clock")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(P.ink)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .padding(.horizontal, 10)
                                .background(P.field, in: RoundedRectangle(cornerRadius: 6))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(P.fieldBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                labeled("Day segment") {
                    segmentMenu
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if viewModel.hasDeadline {
                Text("The clock time sets the segment.")
                    .font(.subheadline)
                    .foregroundStyle(P.secondary)
            }
        }
    }

    private var segmentMenu: some View {
        let current = viewModel.hasDeadline
            ? DaySection.containing(viewModel.deadline)
            : viewModel.daySection
        return Menu {
            Button("Any time") { viewModel.daySection = nil }
            ForEach(DaySection.allCases) { section in
                Button(section.displayName) { viewModel.daySection = section }
            }
        } label: {
            HStack {
                Text(current?.displayName ?? "Any time")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down").font(.caption2)
            }
            .foregroundStyle(P.ink)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(P.headerBand, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(P.fieldBorder, lineWidth: 1))
            .contentShape(Rectangle())
            .opacity(viewModel.hasDeadline ? 0.6 : 1)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .disabled(viewModel.hasDeadline)
    }

    private var urgentToggle: some View {
        Toggle(isOn: Bindable(viewModel).isFlagged) {
            Label("Flagged", systemImage: viewModel.isFlagged ? "flag.fill" : "flag")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(P.ink)
        }
        .tint(P.chipOn)
        .frame(minHeight: 44)
    }

    private var contextField: some View {
        labeled("Context") {
            HFlow(itemSpacing: 8, rowSpacing: 8) {
                ForEach(viewModel.selectedCategories) { category in
                    Button {
                        withAnimation(.bouncy) { viewModel.toggle(category) }
                    } label: {
                        HStack(spacing: 6) {
                            Text(category.name)
                            Image(systemName: "xmark").font(.system(size: 10, weight: .heavy))
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(P.chipOnText)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(P.chipOn, in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(category.name)")
                }
                if !unassignedCategories.isEmpty {
                    Menu {
                        ForEach(unassignedCategories) { category in
                            Button(category.name) {
                                withAnimation(.bouncy) { viewModel.toggle(category) }
                            }
                        }
                    } label: {
                        Label(viewModel.selectedCategories.isEmpty ? "Add context" : "Add", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(P.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(P.fieldBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            )
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var notesField: some View {
        labeled("Notes (optional)") {
            TextField("", text: Bindable(viewModel).notes, axis: .vertical)
                .font(.body)
                .foregroundStyle(P.ink)
                .lineLimit(2...6)
                .frame(minHeight: 44, alignment: .topLeading)
                .inputBox()
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if let item = editingItem, !viewModel.isEditingInstance {
                Button { showDeleteConfirmation = true } label: {
                    Label("Delete \(noun)", systemImage: "trash")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(P.danger)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(P.fieldBorder, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("delete-\(item.uuid.uuidString)")
            }
            Spacer(minLength: 0)
            Button { saveRequested = true } label: {
                Text("Save \(noun)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(canSave ? Color(red: 0.14, green: 0.13, blue: 0.08) : P.secondary)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .background(canSave ? P.amber : P.disabledAmber, in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
        }
        .padding(.top, 4)
    }

    // MARK: Helpers

    private func labeled<Content: View>(
        _ label: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(P.ink)
            content()
        }
    }

    private func toggleChip(
        _ label: String, isOn: Bool, minWidth: CGFloat = 0, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(isOn ? .semibold : .regular))
                .foregroundStyle(P.ink)
                .padding(.horizontal, 10)
                .frame(minWidth: minWidth, maxWidth: minWidth > 0 ? .infinity : nil, minHeight: 44)
                .background(isOn ? P.selectedFill : P.card, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(isOn ? P.chipOn : P.border, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// Removes a template or one-off item; a routine's past occurrences become standalone records.
    private func deleteItem() {
        guard let item = editingItem else { return }
        for instance in item.instances ?? [] {
            instance.template = nil
        }
        modelContext.delete(item)
        try? modelContext.save()
        recurringTemplatesChanged?()
        dismiss()
    }
}

private extension View {
    /// The white bordered input box from the mockup.
    func inputBox() -> some View {
        self
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RegisterPalette.field, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(RegisterPalette.fieldBorder, lineWidth: 1))
    }
}

#if DEBUG

#Preview("Edit routine") {
    previewFilledItemForm { ItemFormRegister(mode: .edit($0)) }
}

#Preview("New routine") {
    previewItemFormEnvironment {
        ItemFormRegister(mode: .newRoutine(weekdays: [.monday, .tuesday, .wednesday, .thursday, .friday], section: .morning))
    }
}

#Preview("New item") {
    previewItemFormEnvironment { ItemFormRegister(mode: .create(date: .now, section: .morning)) }
}

#endif
