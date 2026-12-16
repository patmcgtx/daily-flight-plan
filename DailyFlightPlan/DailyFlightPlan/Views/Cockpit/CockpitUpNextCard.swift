//
//  CockpitUpNextCard.swift
//  DailyFlightPlan
//
// "Up Next" (titled "Scheduled" on other days): the day's timed schedule in one list.
import SwiftUI

/// The day's schedule in one list: all-day calendar events first (no time), then every
/// timed commitment in chronological order. On today the soonest timed entry is flagged with
/// a highlighter bar and a countdown; other days just list the day's schedule. Drawn straight
/// on the page, with no card, border or shadow, so it doesn't read as another day segment.
struct CockpitUpNextCard: View {
    let viewModel: DayViewModel
    let allDay: [CalendarEvent]
    let timed: [DayEntry]
    @Binding var isExpanded: Bool

    var body: some View {
        let isToday = viewModel.isToday
        let title = isToday ? "Up Next" : "Scheduled"
        let count = allDay.count + timed.count
        let countdown = isToday ? timed.first.map { viewModel.countdownLabel(for: $0) } : nil
        VStack(alignment: .leading, spacing: 0) {
            // Tap the header to collapse both groups. The countdown chip (or, with no timed
            // entry coming up, the entry count) stays visible while collapsed, so the next
            // commitment is still one glance away.
            Button {
                withAnimation(.spring(duration: 0.3)) { isExpanded.toggle() }
            } label: {
                // A small caption line, styled like the Flight card's FLIGHT / DESTINATION
                // labels, so it doesn't compete with the day segments' headers.
                HStack(spacing: 6) {
                    Text(title)
                        .font(CockpitStyle.mono(.caption2, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.muted)
                    Spacer()
                    if let countdown {
                        headerChip(countdown)
                    } else if !isExpanded {
                        headerChip("\(count)")
                    }
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption2.bold())
                        .foregroundStyle(CockpitStyle.muted)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                // The header is drawn short (about 28 pt) to save space, but its tap area reaches
                // up into the page's 16 pt gap above, so it's still a 44 pt touch target.
                .contentShape(ExtendedHitArea(top: 16))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                [title, countdown, "\(count) \(count == 1 ? "entry" : "entries")"]
                    .compactMap { $0 }.joined(separator: ", ")
            )
            .accessibilityHint(isExpanded ? "Collapse" : "Expand")

            if isExpanded {
                ForEach(allDay) { event in
                    Rectangle().fill(CockpitStyle.border.opacity(0.4)).frame(height: 1)
                    CalendarEventRow(event: event)
                }
                ForEach(timed) { entry in
                    Rectangle().fill(CockpitStyle.border.opacity(0.4)).frame(height: 1)
                    row(entry)
                        .overlay(alignment: .leading) {
                            if isToday && entry.id == timed.first?.id {
                                Rectangle().fill(CockpitStyle.highlighter).frame(width: 4)
                            }
                        }
                }
            }
        }
    }

    /// One row of Up Next, in each source's existing row style.
    @ViewBuilder
    private func row(_ entry: DayEntry) -> some View {
        switch entry {
        case .planItem(let item):
            CockpitDeadlineRow(item: item)
        case .calendarEvent(let event):
            CalendarEventRow(event: event)
        case .reminder(let reminder):
            ReminderItemRow(item: reminder)
        }
    }

    /// A highlighter chip in the header (the countdown, or the entry count).
    private func headerChip(_ text: String) -> some View {
        Text(text)
            .font(CockpitStyle.mono(.caption2, weight: .bold))
            .cockpitUppercase()
            .foregroundStyle(CockpitStyle.inkOnHighlighter)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(CockpitStyle.highlighter)
    }
}

/// A rectangle hit area that extends past the top of its view, so a visually short control can
/// still be a full-size touch target by borrowing empty space above it. Use only where that space
/// is a plain gap, or the extended area would steal taps from the view above.
private struct ExtendedHitArea: Shape {
    var top: CGFloat

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY - top, width: rect.width, height: rect.height + top))
    }
}

#if DEBUG

#Preview("Up Next") {
    @Previewable @State var isExpanded = true
    let items = CockpitPreviewData.items()
    CockpitPreviewCanvas {
        CockpitUpNextCard(
            viewModel: DayViewModel(),
            allDay: [CockpitPreviewData.allDayEvent],
            timed: [
                .calendarEvent(CockpitPreviewData.event),
                .planItem(items[4]),
            ],
            isExpanded: $isExpanded
        )
    }
}

#endif
