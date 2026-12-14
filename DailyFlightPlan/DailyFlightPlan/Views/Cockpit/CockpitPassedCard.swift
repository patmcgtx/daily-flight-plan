//
//  CockpitPassedCard.swift
//  DailyFlightPlan
//
// "Passed": open items whose time or segment is over, drawn straight on the page in orange italic.
import SwiftUI
import SwiftData
import Flow

extension DayViewModel {
    /// Gives passed items back to the current section (untimed) so they're live again.
    func moveToNow(_ items: [PlanItem], in modelContext: ModelContext) {
        withAnimation(.spring(duration: 0.3)) {
            for item in items {
                item.daySection = currentSection
                item.deadline = nil
            }
        }
        try? modelContext.save()
    }
}

/// Expanded by default, shown right before the current segment: open timed items and
/// reminders whose time has gone, plus open items (routines included) left behind once their
/// day section ended. Calendar events never land here. Orange and italic, and drawn straight
/// on the page with no card or border, so it stands apart from the live segments.
struct CockpitPassedCard: View {
    let viewModel: DayViewModel
    let entries: [DayEntry]
    @Binding var isExpanded: Bool

    @Environment(\.modelContext) private var modelContext
    @State private var isConfirmingCancelAll = false

    var body: some View {
        let planItems = entries.compactMap { entry -> PlanItem? in
            if case .planItem(let item) = entry { return item }
            return nil
        }
        let contentSignature = viewModel.passedSummarySignature(entries: entries)
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.spring(duration: 0.3)) { isExpanded.toggle() }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: "clock.badge.exclamationmark")
                            .font(.subheadline.bold())
                            .foregroundStyle(Color.orange)
                        Text("Passed")
                            .font(CockpitStyle.mono(.headline, weight: .bold))
                            .italic()
                            .cockpitUppercase()
                            .foregroundStyle(Color.orange)
                        Spacer()
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption.bold())
                            .foregroundStyle(CockpitStyle.muted)
                    }
                    // Like a collapsed segment, the one-line AI summary stands in for the list.
                    if !isExpanded {
                        if let summary = viewModel.passedSummary {
                            Text(summary)
                                .font(CockpitStyle.mono(.caption))
                                .italic()
                                .foregroundStyle(CockpitStyle.muted)
                                .lineLimit(2)
                        } else if viewModel.isLoadingPassedSummary {
                            CockpitLoadingDots()
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Passed, \(entries.count) \(entries.count == 1 ? "item" : "items")")
            .accessibilityHint(isExpanded ? "Collapse" : "Expand")

            if isExpanded {
                if !planItems.isEmpty {
                    Rectangle().fill(Color.orange.opacity(0.6)).frame(height: 1)
                    HFlow(spacing: 10) {
                        actionButton("Move all to now", systemImage: "arrow.uturn.forward") {
                            viewModel.moveToNow(planItems, in: modelContext)
                        }
                        actionButton("Cancel all", systemImage: "xmark.circle") {
                            isConfirmingCancelAll = true
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
                // Oldest first across both row styles: runs of plan items share a flow layout,
                // and each reminder is its own row.
                ForEach(viewModel.passedRuns(from: entries)) { run in
                    Rectangle().fill(CockpitStyle.border.opacity(0.4)).frame(height: 1)
                    switch run {
                    case .pills(let items):
                        // Same flow layout and drag-and-drop as the segments, so a passed item
                        // can be dropped straight onto the segment it should move to.
                        HFlow(spacing: 8) {
                            ForEach(items) { item in
                                CockpitPill(item: item, isPassed: true) { item in
                                    viewModel.moveToNow([item], in: modelContext)
                                }
                                .draggable(item.uuid.uuidString)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                    case .reminder(let reminder):
                        // Reminders are read-only, so they stay as rows rather than pills.
                        ReminderItemRow(item: reminder)
                    }
                }
            }
        }
        .confirmationDialog(
            "Cancel \(planItems.count) passed \(planItems.count == 1 ? "item" : "items")?",
            isPresented: $isConfirmingCancelAll,
            titleVisibility: .visible
        ) {
            Button("Cancel \(planItems.count) \(planItems.count == 1 ? "Item" : "Items")", role: .destructive) {
                cancel(planItems)
            }
            Button("Keep", role: .cancel) {}
        } message: {
            Text("Reminders in this list aren't affected.")
        }
        .onAppear {
            viewModel.refreshPassedSummaryIfNeeded(entries: entries)
        }
        .onChange(of: contentSignature) { _, _ in
            viewModel.refreshPassedSummaryIfNeeded(entries: entries)
        }
    }

    private func actionButton(
        _ title: String, systemImage: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(CockpitStyle.mono(.caption, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }

    private func cancel(_ items: [PlanItem]) {
        withAnimation(.spring(duration: 0.3)) {
            for item in items { item.status = .canceled }
        }
        try? modelContext.save()
    }
}

#if DEBUG

#Preview("Passed") {
    @Previewable @State var isExpanded = true
    let items = CockpitPreviewData.items()
    CockpitPreviewCanvas {
        CockpitPassedCard(
            viewModel: DayViewModel(),
            entries: [.planItem(items[2]), .planItem(items[3]), .reminder(CockpitPreviewData.reminder)],
            isExpanded: $isExpanded
        )
    }
    .modelContainer(try! ModelContainer.inMemorySampleContainer())
}

#endif
