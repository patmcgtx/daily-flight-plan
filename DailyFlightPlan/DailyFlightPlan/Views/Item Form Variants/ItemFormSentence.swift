//
//  ItemFormSentence.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData
import Flow

/// Variant C — "Sentence". Type the item, then finish the sentence: "Do it [today] [in the
/// morning] [flag it]". Each highlighted blank is a menu. Contexts live in a one-tap chip strip
/// pinned above the keyboard, so you can name the item and tag it without leaving the keys.
struct ItemFormSentence: View {

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PlanCategory.name) private var allCategories: [PlanCategory]

    @State private var viewModel: ItemFormViewModel
    @State private var saveRequested = false
    @State private var showDatePicker = false
    @State private var showNotes = false
    @FocusState private var isTitleFocused: Bool

    init(mode: ItemFormMode) {
        _viewModel = State(initialValue: mode.makeViewModel())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    titleField
                    sentence
                    if viewModel.isRoutine {
                        VStack(alignment: .leading, spacing: 8) {
                            word("Repeat every")
                            ItemFormWeekdayBoxes(viewModel: viewModel)
                        }
                    }
                    notesArea
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(CockpitStyle.surface)
            .safeAreaInset(edge: .bottom, spacing: 0) { contextStrip }
            .navigationTitle(viewModel.formTitle)
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveRequested = true }
                        .disabled(!viewModel.isValid)
                }
            }
            .sheet(isPresented: $showDatePicker) {
                DatePicker("Date", selection: Bindable(viewModel).date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding()
                    .presentationDetents([.medium])
            }
            .onAppear {
                isTitleFocused = viewModel.title.isEmpty
            }
        }
        .itemFormSaveFlow(viewModel: viewModel, saveRequested: $saveRequested)
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 520)
        #endif
    }

    // MARK: Title and sentence

    private var titleField: some View {
        TextField("", text: Bindable(viewModel).title,
                  prompt: Text("What needs doing?").foregroundStyle(CockpitStyle.muted),
                  axis: .vertical)
            .font(CockpitStyle.mono(.title, weight: .bold))
            .foregroundStyle(CockpitStyle.ink)
            .lineLimit(1...4)
            .focused($isTitleFocused)
    }

    private var sentence: some View {
        HFlow(itemSpacing: 8, rowSpacing: 12) {
            word("Do it")
            if viewModel.showsDate {
                dateMenu
            }
            whenMenu
            if viewModel.hasDeadline {
                DatePicker("Time", selection: Bindable(viewModel).deadline,
                           displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .tint(CockpitStyle.routeBlue)
            }
            word("and")
            Button {
                viewModel.isFlagged.toggle()
            } label: {
                token(viewModel.isFlagged ? "flag it ⚑" : "don't flag it",
                      highlighted: viewModel.isFlagged)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(viewModel.isFlagged ? .isSelected : [])
        }
    }

    private var dateMenu: some View {
        Menu {
            Button("Today") { setDate(daysFromToday: 0) }
            Button("Tomorrow") { setDate(daysFromToday: 1) }
            Button("Next week") { setDate(daysFromToday: 7) }
            Divider()
            Button("Pick a date…", systemImage: "calendar") { showDatePicker = true }
        } label: {
            token(dateLabel)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
    }

    private var whenMenu: some View {
        Menu {
            Button("Anytime") {
                viewModel.hasDeadline = false
                viewModel.daySection = nil
            }
            ForEach(DaySection.allCases) { section in
                Button(section.displayName) {
                    viewModel.hasDeadline = false
                    viewModel.daySection = section
                }
            }
            Divider()
            Button("At a specific time…", systemImage: "clock") {
                viewModel.hasDeadline = true
            }
        } label: {
            token(whenLabel)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
    }

    // MARK: Notes

    @ViewBuilder
    private var notesArea: some View {
        if showNotes || !viewModel.notes.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                word("Notes")
                TextField("", text: Bindable(viewModel).notes,
                          prompt: Text("Anything to remember").foregroundStyle(CockpitStyle.muted),
                          axis: .vertical)
                    .font(CockpitStyle.mono(.callout))
                    .foregroundStyle(CockpitStyle.ink)
                    .lineLimit(2...8)
            }
        } else {
            Button {
                showNotes = true
            } label: {
                Label("Add a note", systemImage: "plus")
                    .font(CockpitStyle.mono(.callout, weight: .semibold))
                    .foregroundStyle(CockpitStyle.routeBlue)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Context strip

    /// Every context as a one-tap toggle chip, pinned above the keyboard.
    @ViewBuilder
    private var contextStrip: some View {
        if !allCategories.isEmpty {
            VStack(spacing: 0) {
                Rectangle().fill(CockpitStyle.border).frame(height: 1.5)
                HStack(spacing: 10) {
                    Text("CONTEXT")
                        .font(CockpitStyle.mono(.caption2, weight: .bold))
                        .foregroundStyle(CockpitStyle.muted)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(allCategories) { category in
                                chip(category)
                            }
                        }
                        .padding(.vertical, 10)
                    }
                }
                .padding(.horizontal, 16)
                .background(CockpitStyle.background)
            }
        }
    }

    private func chip(_ category: PlanCategory) -> some View {
        let isOn = viewModel.isSelected(category)
        return Button {
            withAnimation(.snappy) { viewModel.toggle(category) }
        } label: {
            Text(category.name.uppercased())
                .font(CockpitStyle.mono(.caption, weight: .bold))
                .foregroundStyle(isOn ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                .padding(.horizontal, 12)
                .frame(minHeight: 34)
                .background(isOn ? CockpitStyle.highlighter : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(CockpitStyle.border, lineWidth: isOn ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityLabel(category.name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Pieces

    /// A plain word in the sentence
    private func word(_ text: String) -> some View {
        Text(text)
            .font(CockpitStyle.mono(.title3))
            .foregroundStyle(CockpitStyle.muted)
    }

    /// A fill-in-the-blank: marker-highlighted text
    private func token(_ text: String, highlighted: Bool = true) -> some View {
        Text(text)
            .font(CockpitStyle.mono(.title3, weight: .bold))
            .foregroundStyle(highlighted ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(highlighted ? CockpitStyle.highlighter.opacity(0.85) : Color.clear)
            .overlay(alignment: .bottom) {
                if !highlighted {
                    Rectangle().fill(CockpitStyle.border).frame(height: 1.5)
                }
            }
    }

    private func setDate(daysFromToday days: Int) {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        viewModel.date = cal.date(byAdding: .day, value: days, to: today) ?? today
    }

    private var dateLabel: String {
        let cal = Calendar.current
        if cal.isDateInToday(viewModel.date) { return "today" }
        if cal.isDateInTomorrow(viewModel.date) { return "tomorrow" }
        return viewModel.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    private var whenLabel: String {
        if viewModel.hasDeadline { return "at" }
        switch viewModel.daySection {
        case .none: return "anytime"
        case .firstThing: return "first thing"
        case .morning: return "in the morning"
        case .midday: return "around midday"
        case .afternoon: return "in the afternoon"
        case .evening: return "in the evening"
        case .bedtime: return "at bedtime"
        }
    }
}

#if DEBUG

#Preview("Create") {
    previewItemFormEnvironment { ItemFormSentence(mode: .create(date: .now, section: .afternoon)) }
}

#Preview("New routine") {
    previewItemFormEnvironment {
        ItemFormSentence(mode: .newRoutine(weekdays: [.friday], section: .evening))
    }
}


#Preview("Filled") {
    previewFilledItemForm { ItemFormSentence(mode: .edit($0)) }
}

#endif
