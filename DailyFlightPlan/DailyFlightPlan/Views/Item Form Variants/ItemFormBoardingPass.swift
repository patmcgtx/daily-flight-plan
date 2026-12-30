//
//  ItemFormBoardingPass.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData
import Flow

/// Variant B — "Boarding Pass". The item is a ticket: the top half holds the essentials
/// (item, date, departure, priority); below a perforated tear line the stub holds context and
/// remarks. Context uses the MapPlus pattern: your chosen contexts as removable capsules, plus a
/// "+" menu listing only the ones you haven't added yet.
struct ItemFormBoardingPass: View {

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PlanCategory.name) private var allCategories: [PlanCategory]

    @State private var viewModel: ItemFormViewModel
    @State private var saveRequested = false

    init(mode: ItemFormMode) {
        _viewModel = State(initialValue: mode.makeViewModel())
    }

    private var unassignedCategories: [PlanCategory] {
        allCategories.filter { !viewModel.isSelected($0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                ticket
                    .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(CockpitStyle.background)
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
        }
        .itemFormSaveFlow(viewModel: viewModel, saveRequested: $saveRequested)
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 600)
        #endif
    }

    // MARK: Ticket

    private var ticket: some View {
        VStack(spacing: 0) {
            mainSection
            tearLine
            stubSection
        }
        .background(CockpitStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(CockpitStyle.border, lineWidth: 1.5))
        .shadow(color: CockpitStyle.shadow, radius: 5, y: 3)
    }

    private var mainSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "airplane")
                Text(viewModel.isRoutine ? "STANDING ORDERS" : "BOARDING PASS")
                    .font(CockpitStyle.mono(.caption, weight: .bold))
                Spacer()
                flagButton
            }
            .foregroundStyle(CockpitStyle.routeBlue)

            field("ITEM") {
                let isUrgent = viewModel.isFlagged
                TextField("", text: Bindable(viewModel).title,
                          prompt: Text("What needs doing?")
                              .foregroundStyle(isUrgent ? CockpitStyle.inkOnHighlighter.opacity(0.5)
                                                        : CockpitStyle.muted),
                          axis: .vertical)
                    .font(CockpitStyle.mono(.title2, weight: .bold))
                    .foregroundStyle(isUrgent ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                    // Urgent items get the highlighter treatment. The padding is cancelled out
                    // below so the text doesn't shift when the highlight appears.
                    .padding(.horizontal, 6)
                    .background(isUrgent ? CockpitStyle.highlighter : Color.clear)
                    .padding(.horizontal, -6)
                    .lineLimit(1...3)
                    .animation(.snappy, value: isUrgent)
            }

            // A flow layout so fields drop to their own line instead of truncating when the
            // date, segment and a set time together are too wide
            HFlow(itemSpacing: 16, rowSpacing: 16) {
                if viewModel.showsDate {
                    field("DATE") {
                        DatePicker("Date", selection: Bindable(viewModel).date,
                                   displayedComponents: .date)
                            .labelsHidden()
                            .tint(CockpitStyle.routeBlue)
                    }
                }
                field("DEPARTS") { departureControl }
                field("AT") { timeControl }
            }

            if viewModel.isRoutine {
                field("REPEATS ON") { ItemFormWeekdayBoxes(viewModel: viewModel) }
            }
        }
        .padding(18)
    }

    /// Urgent toggle, tucked into the ticket header so the row below has room for "Departs".
    private var flagButton: some View {
        Button {
            viewModel.isFlagged.toggle()
        } label: {
            HStack(spacing: 6) {
                Text("URGENT")
                    .font(CockpitStyle.mono(.caption, weight: .bold))
                    .foregroundStyle(viewModel.isFlagged ? CockpitStyle.ink : CockpitStyle.muted)
                Image(systemName: viewModel.isFlagged ? "flag.fill" : "flag")
                    .font(.title3)
                    .foregroundStyle(viewModel.isFlagged ? Color.red : CockpitStyle.muted)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -10) // keep the 44pt target without making the header taller
        .accessibilityLabel("Urgent")
        .accessibilityAddTraits(viewModel.isFlagged ? .isSelected : [])
    }

    /// Segment menu (Any time / segments). Disabled while a set time is on, since the time places
    /// the item in its segment.
    private var departureControl: some View {
        Menu {
            Button("Any time") { viewModel.daySection = nil }
            ForEach(DaySection.allCases) { section in
                Button(section.displayName) { viewModel.daySection = section }
            }
        } label: {
            HStack(spacing: 4) {
                Text(viewModel.hasDeadline ? "BY TIME" : (viewModel.daySection?.displayName ?? "Any time").uppercased())
                    .font(CockpitStyle.mono(.callout, weight: .bold))
                    .lineLimit(1)
                    .fixedSize()
                Image(systemName: "chevron.up.chevron.down").font(.caption2)
            }
            .foregroundStyle(viewModel.hasDeadline ? CockpitStyle.muted : CockpitStyle.ink)
            .frame(minHeight: 44) // 44pt touch target
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .disabled(viewModel.hasDeadline)
        .padding(.vertical, -5) // keep the layout at 34pt
    }

    /// An always-visible time control: a dashed "Set time" button, or the picker with a clear
    /// button once a time is set.
    private var timeControl: some View {
        Group {
            if viewModel.hasDeadline {
                HStack(spacing: 6) {
                    DatePicker("Time", selection: Bindable(viewModel).deadline,
                               displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .tint(CockpitStyle.routeBlue)
                    Button {
                        viewModel.hasDeadline = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(CockpitStyle.muted)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, -5)
                    .accessibilityLabel("Clear time")
                }
            } else {
                Button {
                    viewModel.hasDeadline = true
                } label: {
                    Label("Set time", systemImage: "clock")
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .foregroundStyle(CockpitStyle.ink)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 34)
                        .overlay(
                            Capsule().strokeBorder(CockpitStyle.border,
                                                   style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        )
                        .frame(minHeight: 44) // 44pt touch target around the 34pt capsule
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, -5)
            }
        }
    }

    private var tearLine: some View {
        ZStack {
            Line()
                .stroke(CockpitStyle.border, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                .frame(height: 1)
                .padding(.horizontal, 14)
            // Notches punched out of the ticket edges, matching the page behind it
            HStack {
                Circle().fill(CockpitStyle.background).frame(width: 22, height: 22).offset(x: -11)
                Spacer()
                Circle().fill(CockpitStyle.background).frame(width: 22, height: 22).offset(x: 11)
            }
        }
        .frame(height: 22)
        .accessibilityHidden(true)
    }

    private var stubSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !allCategories.isEmpty {
                field("CONTEXT") { contextCapsules }
            }
            field("REMARKS") {
                ItemNotesPreviewButton(
                    title: viewModel.title, notes: Bindable(viewModel).notes, emptyPrompt: "Notes"
                )
                .font(CockpitStyle.mono(.callout))
                .foregroundStyle(CockpitStyle.ink)
            }
            barcode
        }
        .padding(18)
    }

    /// Selected contexts as removable capsules, then a "+" menu of the rest — nothing to scroll
    /// past, and the menu never lists a context that's already on the item.
    private var contextCapsules: some View {
        HFlow(itemSpacing: 8, rowSpacing: 8) {
            ForEach(viewModel.selectedCategories) { category in
                Button {
                    withAnimation(.bouncy) { viewModel.toggle(category) }
                } label: {
                    HStack(spacing: 6) {
                        Text(category.name.uppercased())
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .heavy))
                    }
                    .font(CockpitStyle.mono(.caption, weight: .bold))
                    .foregroundStyle(CockpitStyle.inkOnHighlighter)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 34)
                    .background(CockpitStyle.highlighter, in: Capsule())
                    .overlay(Capsule().strokeBorder(CockpitStyle.border, lineWidth: 1.5))
                    .frame(minHeight: 44) // 44pt touch target around the 34pt capsule
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, -5) // keep the layout at the capsule's 34pt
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
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .foregroundStyle(CockpitStyle.ink)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 34)
                        .overlay(
                            Capsule().strokeBorder(CockpitStyle.border,
                                                   style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        )
                        .frame(minHeight: 44) // 44pt touch target around the 34pt capsule
                        .contentShape(Rectangle())
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .padding(.vertical, -5) // keep the layout at the capsule's 34pt
            }
        }
    }

    /// Pure decoration: the ticket's barcode.
    private var barcode: some View {
        HStack(spacing: 2) {
            ForEach(Array([3, 1, 2, 1, 4, 1, 1, 3, 2, 1, 3, 1, 2, 4, 1, 2, 1, 3, 1, 1, 4, 2, 1, 3,
                           1, 2, 1, 4, 1, 3, 2, 1, 1, 3, 1, 2].enumerated()), id: \.offset) { _, width in
                Rectangle().frame(width: CGFloat(width))
            }
        }
        .frame(height: 26)
        .foregroundStyle(CockpitStyle.ink.opacity(0.75))
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipped()
        .accessibilityHidden(true)
    }

    private func field<Content: View>(
        _ label: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(CockpitStyle.mono(.caption2, weight: .semibold))
                .foregroundStyle(CockpitStyle.muted)
            content()
        }
    }
}

/// A horizontal line, for dashed strokes.
private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

#if DEBUG

#Preview("Create") {
    previewItemFormEnvironment { ItemFormBoardingPass(mode: .create(date: .now, section: .morning)) }
}

#Preview("Edit urgent") {
    previewItemFormEnvironment {
        ItemFormBoardingPass(mode: .edit(PlanItem(
            title: "Renew passport before the trip",
            notes: "Photos first",
            isFlagged: true,
            date: .now,
            daySection: .midday
        )))
    }
}

#Preview("New routine") {
    previewItemFormEnvironment {
        ItemFormBoardingPass(mode: .newRoutine(weekdays: [.tuesday], section: nil))
    }
}


#Preview("Filled") {
    previewFilledItemForm { ItemFormBoardingPass(mode: .edit($0)) }
}

#Preview("Filled, urgent") {
    previewFilledItemForm(isFlagged: true) { ItemFormBoardingPass(mode: .edit($0)) }
}

#endif
