//
//  CockpitPill.swift
//  DailyFlightPlan
//
// The Cockpit's two plan-item row styles: a bordered pill for the flow layouts (segments, Open,
// Passed, focus mode), and a full-width row for Up Next.
import SwiftUI
import SwiftData
import Flow

/// A flagged item is called out with a highlighter-yellow background behind its title
/// instead of a flag icon — the one deliberate behavior swap for this design sprint.
struct CockpitPill: View {
    let item: PlanItem
    var showRecurringBadge: Bool = true
    var isPassed: Bool = false
    /// Offered in the context menu of a passed item. Gives the item back to the current segment.
    var onMoveToNow: ((PlanItem) -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(\.editItem) private var editItem

    var body: some View {
        HStack(spacing: 5) {
            if item.status == .pending {
                Button {
                    withAnimation(.spring(duration: 0.2)) {
                        item.status = .completed
                    }
                } label: {
                    Image(systemName: "circle")
                        .foregroundStyle(CockpitStyle.muted)
                        .font(.subheadline)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Complete \(item.title)")
            }

            // A timed item's pill shows its time, in its segment and in Passed alike.
            if let deadline = item.deadline {
                Text(deadline, format: .dateTime.hour().minute())
                    .font(CockpitStyle.mono(.caption2))
                    .foregroundStyle(CockpitStyle.muted)
            }

            Text(item.title)
                .font(CockpitStyle.mono(.subheadline, weight: .semibold))
                .cockpitUppercase()
                .lineLimit(1)
                .foregroundStyle(
                    item.isFlagged
                        ? CockpitStyle.inkOnHighlighter
                        : (item.status == .pending ? CockpitStyle.ink : CockpitStyle.muted)
                )
                .strikethrough(item.status != .pending, color: CockpitStyle.muted)
                .padding(.horizontal, item.isFlagged ? 3 : 0)
                .background(item.isFlagged ? CockpitStyle.highlighter.opacity(0.8) : Color.clear)

            if !item.notes.isEmpty {
                ItemNotesButton(item: item) {
                    Image(systemName: "note.text")
                        .font(.caption2)
                        .foregroundStyle(CockpitStyle.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                // The glyph is ~12pt, so pull in 16pt per side: a 44pt hit area without growing the pill.
                .padding(-16)
            }
            if item.isRecurring && showRecurringBadge {
                Image(systemName: "wrench")
                    .font(.caption2)
                    .foregroundStyle(CockpitStyle.muted)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background {
            Rectangle().stroke(CockpitStyle.border, lineWidth: 1)
        }
        .italic(isPassed)
        .onTapGesture { editItem?(item) }
        .contextMenu {
            if isPassed, let onMoveToNow {
                Button { onMoveToNow(item) } label: {
                    Label("Move to Now", systemImage: "arrow.uturn.forward")
                }
            }
            Button {
                item.isFlagged.toggle()
                try? modelContext.save()
            } label: {
                Label(item.isFlagged ? "Remove Flag" : "Flag Item", systemImage: item.isFlagged ? "flag.slash" : "flag")
            }
            Button(role: .destructive) {
                withAnimation { item.status = .canceled }
            } label: {
                Label("Cancel Item", systemImage: "xmark.circle")
            }
            if !item.isRecurring {
                Button {
                    let cal = Calendar.current
                    let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: item.date))!
                    item.date = tomorrow
                    if let deadline = item.deadline {
                        item.deadline = cal.date(byAdding: .day, value: 1, to: deadline)
                    }
                } label: {
                    Label("Defer to Tomorrow", systemImage: "arrow.right.circle")
                }
            }
        }
    }
}

/// A full-width plan item row with a completion toggle, used by Up Next.
struct CockpitDeadlineRow: View {
    let item: PlanItem

    @Environment(\.modelContext) private var modelContext
    @Environment(\.editItem) private var editItem

    var body: some View {
        HStack(spacing: 14) {
            Button {
                withAnimation(.spring(duration: 0.2)) {
                    item.status = item.status == .completed ? .pending : .completed
                    try? modelContext.save()
                }
            } label: {
                ZStack {
                    Circle()
                        .stroke(
                            item.status == .completed ? CockpitStyle.routeBlue : CockpitStyle.border.opacity(0.5),
                            lineWidth: 1.5
                        )
                        .frame(width: 26, height: 26)
                    if item.status == .completed {
                        Image(systemName: "checkmark")
                            .font(.caption.bold())
                            .foregroundStyle(CockpitStyle.routeBlue)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                item.status == .completed ? "Mark \(item.title) as not complete" : "Complete \(item.title)"
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(CockpitStyle.mono(.body, weight: .semibold))
                    .cockpitUppercase()
                    .strikethrough(item.status == .completed)
                    .foregroundStyle(
                        item.isFlagged
                            ? CockpitStyle.inkOnHighlighter
                            : (item.status == .completed ? CockpitStyle.muted : CockpitStyle.ink)
                    )
                    .padding(.horizontal, item.isFlagged ? 3 : 0)
                    .background(item.isFlagged ? CockpitStyle.highlighter.opacity(0.8) : Color.clear)
                if let dl = item.deadline {
                    HStack(spacing: 3) {
                        Image(systemName: "clock").font(.caption2)
                        Text(dl, format: .dateTime.hour().minute())
                            .font(CockpitStyle.mono(.caption2))
                    }
                    .foregroundStyle(CockpitStyle.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .contextMenu {
            Button { editItem?(item) } label: { Label("Edit", systemImage: "pencil") }
            Button {
                item.isFlagged.toggle()
                try? modelContext.save()
            } label: {
                Label(item.isFlagged ? "Remove Flag" : "Flag Item", systemImage: item.isFlagged ? "flag.slash" : "flag")
            }
            Divider()
            Button(role: .destructive) {
                item.status = .canceled
                try? modelContext.save()
            } label: { Label("Cancel", systemImage: "xmark.circle") }
        }
    }
}

#if DEBUG

#Preview("Pills") {
    let items = CockpitPreviewData.items()
    CockpitPreviewCanvas {
        HFlow(spacing: 8) {
            CockpitPill(item: items[1])                       // flagged
            CockpitPill(item: items[2])                       // timed, with notes
            CockpitPill(item: items[3])                       // recurring
            CockpitPill(item: items[0])                       // completed
            CockpitPill(item: items[4], isPassed: true)       // passed
        }
        CockpitDeadlineRow(item: items[2])
        CockpitDeadlineRow(item: items[0])
    }
}

#endif
