//
//  CockpitSegmentCard.swift
//  DailyFlightPlan
//
// One day segment (Morning, Afternoon, …) in the live Cockpit layout: a collapsible card of
// pills that is also a drop target for moving items between segments.
import SwiftUI
import Flow

struct CockpitSegmentCard: View {
    let viewModel: DayViewModel
    let section: DaySection
    let date: Date
    /// The filtered items to list.
    let items: [PlanItem]
    /// Unfiltered items, so the progress count ignores search and filters.
    let raw: [PlanItem]
    @Binding var isExpanded: Bool
    let onAddItem: () -> Void
    /// Returns false when the drop is refused, so the drag springs back.
    let onDrop: (String) -> Bool

    @State private var isDropTargeted = false

    var body: some View {
        // Every item whose home is this segment, as pills: untimed ones first, then timed ones
        // soonest first (also listed in Up Next or Passed, which only call them out).
        let allSectionItems = viewModel.segmentItems(section, from: items)
        let regularPills = allSectionItems.filter { !$0.isRecurring }
        let routinePills = allSectionItems.filter { $0.isRecurring }
        let hasContent = !allSectionItems.isEmpty
        let contentSignature = viewModel.contentSignature(items: allSectionItems, events: [], reminders: [])
        let isSelectedDate = Calendar.current.isDate(date, inSameDayAs: viewModel.selectedDate)
        let rawAll = viewModel.segmentItems(section, from: raw)
        let completed = rawAll.filter { $0.status == .completed }.count
        let total = rawAll.count
        let pct = total > 0 ? Double(completed) / Double(total) : 0
        let isCurrent = viewModel.currentSection == section && Calendar.current.isDateInToday(date)
        let allDone = total > 0 && completed == total
        let hasOverdue: Bool = {
            guard Calendar.current.isDateInToday(date) else { return false }
            let comps = Calendar.current.dateComponents([.hour, .minute], from: .now)
            let nowMinutes = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return nowMinutes > section.endMinutes && rawAll.contains { $0.status == .pending }
        }()

        VStack(alignment: .leading, spacing: 0) {
            if isExpanded {
                Button {
                    withAnimation(.spring(duration: 0.3)) { isExpanded = false }
                } label: {
                    CockpitCardHeader(
                        title: section.displayName,
                        subtitle: section.timeRangeLabel,
                        completed: completed, total: total, pct: pct,
                        isCurrent: isCurrent, allDone: allDone,
                        hasOverdue: hasOverdue
                    )
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())

                Rectangle().fill(CockpitStyle.border).frame(height: 1)

                Button(action: onAddItem) {
                    Label("Add item", systemImage: "plus")
                        .font(CockpitStyle.mono(.caption, weight: .semibold))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.ink)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 2)
                }
                .buttonStyle(.plain)

                if !hasContent {
                    Text("Nothing scheduled")
                        .font(CockpitStyle.mono(.subheadline))
                        .foregroundStyle(CockpitStyle.muted)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        if !regularPills.isEmpty {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "calendar.day.timeline.left")
                                    .font(.caption)
                                    .foregroundStyle(CockpitStyle.muted)
                                    .frame(width: 16)
                                    .padding(.top, 7)
                                HFlow(spacing: 8) {
                                    ForEach(regularPills) { item in
                                        CockpitPill(item: item)
                                            .draggable(item.uuid.uuidString)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 10)
                            .padding(.bottom, routinePills.isEmpty ? 10 : 6)
                        }
                        if !routinePills.isEmpty {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "wrench")
                                    .font(.caption)
                                    .foregroundStyle(CockpitStyle.muted)
                                    .frame(width: 16)
                                    .padding(.top, 7)
                                HFlow(spacing: 8) {
                                    ForEach(routinePills) { item in
                                        CockpitPill(item: item, showRecurringBadge: false)
                                            .draggable(item.uuid.uuidString)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, regularPills.isEmpty ? 10 : 0)
                            .padding(.bottom, 10)
                        }
                    }
                    .padding(.bottom, 4)
                }
            } else {
                Button {
                    withAnimation(.spring(duration: 0.3)) { isExpanded = true }
                } label: {
                    CockpitCollapsedSegmentHeader(
                        viewModel: viewModel,
                        section: section,
                        completed: completed, total: total,
                        isCurrent: isCurrent, allDone: allDone,
                        hasOverdue: hasOverdue,
                        hasFlagged: rawAll.contains { $0.isFlagged && $0.status == .pending }
                    )
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
            }
        }
        .background { Rectangle().fill(CockpitStyle.surface) }
        .clipShape(Rectangle())
        .overlay {
            Rectangle()
                .stroke(
                    isDropTargeted ? CockpitStyle.highlighter : CockpitStyle.border,
                    lineWidth: isDropTargeted ? 3 : isCurrent ? 2.5 : 1.5
                )
        }
        .background {
            Rectangle().fill(CockpitStyle.shadow).offset(x: 3, y: 4)
        }
        .dropDestination(for: String.self) { dropItems, _ in
            guard let uuidString = dropItems.first else { return false }
            return onDrop(uuidString)
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
        .animation(.easeInOut(duration: 0.15), value: isDropTargeted)
        .onAppear {
            guard isSelectedDate else { return }
            if hasContent {
                viewModel.refreshSummaryIfNeeded(for: section, items: allSectionItems, events: [], reminders: [])
            }
        }
        .onChange(of: contentSignature) { _, _ in
            guard isSelectedDate else { return }
            if hasContent {
                viewModel.refreshSummaryIfNeeded(for: section, items: allSectionItems, events: [], reminders: [])
            } else {
                viewModel.clearSummary(for: section)
            }
        }
    }
}

#if DEBUG

#Preview("Segment") {
    @Previewable @State var isExpanded = true
    @Previewable @State var isCollapsedExpanded = false
    let items = CockpitPreviewData.items()
    CockpitPreviewCanvas {
        CockpitSegmentCard(
            viewModel: DayViewModel(), section: .morning, date: .now,
            items: items, raw: items, isExpanded: $isExpanded,
            onAddItem: {}, onDrop: { _ in true }
        )
        CockpitSegmentCard(
            viewModel: DayViewModel(), section: .afternoon, date: .now,
            items: items, raw: items, isExpanded: $isCollapsedExpanded,
            onAddItem: {}, onDrop: { _ in true }
        )
    }
}

#endif
