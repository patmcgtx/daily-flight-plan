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
            HStack {
                Text(viewModel.isRoutine ? "STANDING ORDERS" : "BOARDING PASS")
                    .font(CockpitStyle.mono(.caption, weight: .bold))
                Spacer()
                Image(systemName: "airplane")
            }
            .foregroundStyle(CockpitStyle.routeBlue)

            field("ITEM") {
                TextField("", text: Bindable(viewModel).title,
                          prompt: Text("What needs doing?").foregroundStyle(CockpitStyle.muted),
                          axis: .vertical)
                    .font(CockpitStyle.mono(.title2, weight: .bold))
                    .foregroundStyle(CockpitStyle.ink)
                    .lineLimit(1...3)
            }

            HStack(alignment: .top, spacing: 16) {
                if viewModel.showsDate {
                    field("DATE") {
                        DatePicker("Date", selection: Bindable(viewModel).date,
                                   displayedComponents: .date)
                            .labelsHidden()
                            .tint(CockpitStyle.routeBlue)
                    }
                }
                field("DEPARTS") { departureControl }
                Spacer(minLength: 0)
                field("PRIORITY") {
                    Button {
                        viewModel.isFlagged.toggle()
                    } label: {
                        Image(systemName: viewModel.isFlagged ? "flag.fill" : "flag")
                            .font(.title3)
                            .foregroundStyle(viewModel.isFlagged ? Color.red : CockpitStyle.muted)
                            .frame(width: 44, height: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Flagged")
                    .accessibilityAddTraits(viewModel.isFlagged ? .isSelected : [])
                }
            }

            if viewModel.isRoutine {
                field("REPEATS ON") { ItemFormWeekdayBoxes(viewModel: viewModel) }
            }
        }
        .padding(18)
    }

    /// A menu of Open / segments / "At a set time", with a time picker when that's chosen.
    private var departureControl: some View {
        HStack(spacing: 6) {
            Menu {
                Button("Open") {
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
                Button("At a set time…", systemImage: "clock") {
                    viewModel.hasDeadline = true
                }
            } label: {
                HStack(spacing: 4) {
                    Text(viewModel.hasDeadline ? "AT" : (viewModel.daySection?.displayName ?? "Open").uppercased())
                        .font(CockpitStyle.mono(.callout, weight: .bold))
                    Image(systemName: "chevron.up.chevron.down").font(.caption2)
                }
                .foregroundStyle(CockpitStyle.ink)
                .padding(.horizontal, 10)
                .frame(minHeight: 34)
                .background(CockpitStyle.highlighter.opacity(0.55))
            }
            .menuStyle(.button)
            .buttonStyle(.plain)

            if viewModel.hasDeadline {
                DatePicker("Time", selection: Bindable(viewModel).deadline,
                           displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .tint(CockpitStyle.routeBlue)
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
                TextField("", text: Bindable(viewModel).notes,
                          prompt: Text("Notes").foregroundStyle(CockpitStyle.muted),
                          axis: .vertical)
                    .font(CockpitStyle.mono(.callout))
                    .foregroundStyle(CockpitStyle.ink)
                    .lineLimit(2...6)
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
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .foregroundStyle(CockpitStyle.ink)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 34)
                        .overlay(
                            Capsule().strokeBorder(CockpitStyle.border,
                                                   style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        )
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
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

#Preview("New routine") {
    previewItemFormEnvironment {
        ItemFormBoardingPass(mode: .newRoutine(weekdays: [.tuesday], section: nil))
    }
}

#endif
