//
//  CockpitOpenCard.swift
//  DailyFlightPlan
//
// The "Open" card at the bottom of the live Cockpit layout: items with no segment or time, plus
// any-time Reminders. Also a drop target, to clear an item's segment.
import SwiftUI
import Flow

struct CockpitOpenCard: View {
    let items: [PlanItem]
    let anyTimeReminders: [ReminderItem]
    let onAddItem: () -> Void
    /// Returns false when the drop is refused, so the drag springs back.
    let onDrop: (String) -> Bool

    @State private var isDropTargeted = false

    var body: some View {
        let completed = items.filter { $0.status == .completed }.count
        let total = items.count
        let pct = total > 0 ? Double(completed) / Double(total) : 0

        VStack(alignment: .leading, spacing: 0) {
            CockpitCardHeader(
                title: "Open",
                subtitle: "no specific time",
                completed: completed, total: total, pct: pct,
                isCurrent: false, allDone: total > 0 && completed == total
            )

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

            if !items.isEmpty {
                HFlow(spacing: 8) {
                    ForEach(items) { item in
                        CockpitPill(item: item)
                            .draggable(item.uuid.uuidString)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            if !anyTimeReminders.isEmpty {
                if !items.isEmpty { Rectangle().fill(CockpitStyle.border.opacity(0.4)).frame(height: 1) }
                VStack(spacing: 0) {
                    ForEach(anyTimeReminders) { reminder in
                        ReminderItemRow(item: reminder)
                    }
                }
            }
        }
        .padding(.bottom, 4)
        .background(CockpitStyle.surface)
        .clipShape(Rectangle())
        .overlay {
            Rectangle()
                .stroke(isDropTargeted ? CockpitStyle.highlighter : CockpitStyle.border,
                        lineWidth: isDropTargeted ? 3 : 1.5)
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
    }
}

#if DEBUG

#Preview("Open") {
    let items = CockpitPreviewData.items()
    CockpitPreviewCanvas {
        CockpitOpenCard(
            items: [items[7]], anyTimeReminders: [CockpitPreviewData.reminder],
            onAddItem: {}, onDrop: { _ in true }
        )
    }
}

#endif
