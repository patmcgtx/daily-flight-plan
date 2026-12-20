//
//  ItemFormClipboard.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData
import Flow

/// Variant A — "Clipboard". The item is a paper flight-plan form on a clipboard: numbered,
/// hard-bordered boxes, FAA-style checkboxes you mark with an X, and a "FILE" button.
/// Contexts are all visible as checkboxes, so choosing one is a single tap.
struct ItemFormClipboard: View {

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PlanCategory.name) private var allCategories: [PlanCategory]

    @State private var viewModel: ItemFormViewModel
    @State private var saveRequested = false
    @FocusState private var isTitleFocused: Bool

    init(mode: ItemFormMode) {
        _viewModel = State(initialValue: mode.makeViewModel())
    }

    // The hardboard the paper is clipped to (same in light and dark: it's a physical object)
    private static let board = Color(red: 0.36, green: 0.25, blue: 0.16)

    var body: some View {
        ZStack {
            Self.board.ignoresSafeArea()
            ScrollView {
                paper
                    .padding(.top, 26) // room for the clip to overlap the paper's top edge
                    .overlay(alignment: .top) { clip }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .itemFormSaveFlow(viewModel: viewModel, saveRequested: $saveRequested)
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 680)
        #endif
    }

    // MARK: Clipboard hardware

    private var clip: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(LinearGradient(
                    colors: [Color(white: 0.82), Color(white: 0.55)],
                    startPoint: .top, endPoint: .bottom))
                .frame(width: 130, height: 40)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.black.opacity(0.5), lineWidth: 1))
            RoundedRectangle(cornerRadius: 3)
                .fill(Color.black.opacity(0.35))
                .frame(width: 70, height: 8)
            Circle()
                .fill(Color(white: 0.3))
                .frame(width: 8, height: 8)
                .offset(y: -13)
        }
        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
        .accessibilityHidden(true)
    }

    // MARK: The form

    private var paper: some View {
        VStack(spacing: 0) {
            header
            VStack(spacing: -1.5) {
                titleCell
                if viewModel.showsDate {
                    HStack(spacing: -1.5) {
                        dateCell
                        priorityCell
                    }
                } else {
                    priorityCell
                }
                departureCell
                if viewModel.isRoutine { routineCell }
                if !allCategories.isEmpty { contextCell }
                remarksCell
            }
            .padding(.horizontal, 12)
            footer
        }
        // Shadow on the background only, so it doesn't bleed onto the text
        .background {
            CockpitStyle.surface.shadow(color: .black.opacity(0.4), radius: 6, y: 3)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("DAILY FLIGHT PLAN")
                    .font(CockpitStyle.mono(.title3, weight: .bold))
                Text(viewModel.formTitle.uppercased())
                    .font(CockpitStyle.mono(.caption, weight: .semibold))
                    .foregroundStyle(CockpitStyle.muted)
            }
            Spacer()
            Text("FORM DFP-1")
                .font(CockpitStyle.mono(.caption2))
                .foregroundStyle(CockpitStyle.muted)
        }
        .foregroundStyle(CockpitStyle.ink)
        .padding(.horizontal, 14)
        .padding(.top, 34) // below the clip
        .padding(.bottom, 10)
    }

    private var titleCell: some View {
        cell(1, "ITEM") {
            TextField("", text: Bindable(viewModel).title,
                      prompt: Text("WHAT NEEDS DOING?").foregroundStyle(CockpitStyle.muted))
                .font(CockpitStyle.mono(.title3, weight: .bold))
                .foregroundStyle(CockpitStyle.ink)
                .focused($isTitleFocused)
                .submitLabel(.done)
        }
    }

    private var dateCell: some View {
        cell(2, "DATE OF DEPARTURE") {
            DatePicker("Date", selection: Bindable(viewModel).date, displayedComponents: .date)
                .labelsHidden()
                .tint(CockpitStyle.routeBlue)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var priorityCell: some View {
        cell(3, "PRIORITY") {
            checkbox("FLAGGED", isOn: viewModel.isFlagged) {
                viewModel.isFlagged.toggle()
            }
        }
    }

    private var departureCell: some View {
        cell(4, "DEPARTURE") {
            VStack(alignment: .leading, spacing: 6) {
                HFlow(itemSpacing: 14, rowSpacing: 2) {
                    checkbox("OPEN", isOn: !viewModel.hasDeadline && viewModel.daySection == nil) {
                        viewModel.hasDeadline = false
                        viewModel.daySection = nil
                    }
                    ForEach(DaySection.allCases) { section in
                        checkbox(section.displayName.uppercased(),
                                 isOn: !viewModel.hasDeadline && viewModel.daySection == section) {
                            viewModel.hasDeadline = false
                            viewModel.daySection = section
                        }
                    }
                    checkbox("AT TIME", isOn: viewModel.hasDeadline) {
                        viewModel.hasDeadline = true
                    }
                }
                if viewModel.hasDeadline {
                    DatePicker("Time", selection: Bindable(viewModel).deadline,
                               displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .tint(CockpitStyle.routeBlue)
                }
            }
        }
    }

    private var routineCell: some View {
        cell(5, "ROUTINE · REPEATS ON") {
            ItemFormWeekdayBoxes(viewModel: viewModel)
        }
    }

    private var contextCell: some View {
        cell(6, "CONTEXT · MARK ALL THAT APPLY") {
            HFlow(itemSpacing: 16, rowSpacing: 2) {
                ForEach(allCategories) { category in
                    checkbox(category.name.uppercased(), isOn: viewModel.isSelected(category)) {
                        viewModel.toggle(category)
                    }
                }
            }
        }
    }

    private var remarksCell: some View {
        cell(7, "REMARKS") {
            TextField("", text: Bindable(viewModel).notes,
                      prompt: Text("NOTES").foregroundStyle(CockpitStyle.muted),
                      axis: .vertical)
                .font(CockpitStyle.mono(.callout))
                .foregroundStyle(CockpitStyle.ink)
                .lineLimit(3...8)
                .frame(minHeight: 64, alignment: .topLeading)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Text("SCRATCH")
                    .font(CockpitStyle.mono(.callout, weight: .bold))
                    .foregroundStyle(CockpitStyle.ink)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .paperBorder()
            }
            .buttonStyle(.plain)

            Button { saveRequested = true } label: {
                Text(viewModel.formTitle.hasPrefix("Edit") ? "AMEND PLAN" : "FILE PLAN")
                    .font(CockpitStyle.mono(.callout, weight: .bold))
                    .foregroundStyle(CockpitStyle.inkOnHighlighter)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(CockpitStyle.highlighter)
                    .paperBorder()
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.isValid)
            .opacity(viewModel.isValid ? 1 : 0.4)
        }
        .padding(12)
    }

    // MARK: Form parts

    /// A numbered, bordered form box with a tiny caps label, like the FAA flight plan form.
    private func cell<Content: View>(
        _ number: Int, _ label: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                // Box 2 (date) is absent for routines/instances; keep the numbering contiguous
                Text("\(viewModel.showsDate || number < 3 ? number : number - 1)")
                    .font(CockpitStyle.mono(.caption2, weight: .bold))
                    .foregroundStyle(CockpitStyle.background)
                    .padding(.horizontal, 4)
                    .background(CockpitStyle.ink)
                Text(label)
                    .font(CockpitStyle.mono(.caption2, weight: .semibold))
                    .foregroundStyle(CockpitStyle.muted)
            }
            content()
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperBorder()
    }

    /// An FAA-style checkbox: an empty square that gets an X (and highlighter) when marked.
    private func checkbox(_ label: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                ZStack {
                    Rectangle().fill(isOn ? CockpitStyle.highlighter : Color.clear)
                    Rectangle().strokeBorder(CockpitStyle.border, lineWidth: 1.5)
                    if isOn {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(CockpitStyle.inkOnHighlighter)
                    }
                }
                .frame(width: 20, height: 20)
                Text(label)
                    .font(CockpitStyle.mono(.footnote, weight: .semibold))
                    .foregroundStyle(CockpitStyle.ink)
            }
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label.capitalized)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

#if DEBUG

#Preview("Create") {
    previewItemFormEnvironment { ItemFormClipboard(mode: .create(date: .now, section: nil)) }
}

#Preview("New routine") {
    previewItemFormEnvironment {
        ItemFormClipboard(mode: .newRoutine(weekdays: [.monday, .wednesday], section: .morning))
    }
}


#Preview("Filled") {
    previewFilledItemForm { ItemFormClipboard(mode: .edit($0)) }
}

#endif
