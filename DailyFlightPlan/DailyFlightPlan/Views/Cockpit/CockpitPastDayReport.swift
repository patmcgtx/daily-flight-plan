//
//  CockpitPastDayReport.swift
//  DailyFlightPlan
//
// The Flight Report: what a past day looked like, read-only.
import SwiftUI

/// The report for a day that's over, in the same on-the-page style as Up Next and All Day.
/// Read-only: rows can't be completed, edited, or dragged.
struct CockpitPastDayReport: View {
    let report: PastDayReport
    /// True when the day had no items at all, rather than the filters hiding them.
    let isDayEmpty: Bool

    // Each section is collapsible like Up Next.
    @State private var isCompletedExpanded = true
    @State private var isMissedExpanded = true
    @State private var isCanceledExpanded = true

    private enum Tone {
        case standard, missed, canceled
    }

    var body: some View {
        if report.isEmpty {
            // An empty report is either an empty day or a day whose items the filters (search,
            // categories, Flagged Only, Maintenance) hide, so say which.
            Text(isDayEmpty ? "Nothing was planned for this day." : "No items match the current filters.")
                .font(CockpitStyle.mono(.caption))
                .foregroundStyle(CockpitStyle.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        }

        if !report.completed.isEmpty {
            section("Completed", count: report.completed.count, isExpanded: $isCompletedExpanded) {
                ForEach(report.completed) { item in
                    Rectangle().fill(CockpitStyle.border.opacity(0.4)).frame(height: 1)
                    row(item)
                }
            }
        }

        if !report.missed.isEmpty {
            section("Missed", count: report.missed.count, isExpanded: $isMissedExpanded, tone: .missed) {
                ForEach(report.missed) { item in
                    Rectangle().fill(Color.orange.opacity(0.6)).frame(height: 1)
                    row(item)
                }
            }
        }

        if !report.canceled.isEmpty {
            section("Canceled", count: report.canceled.count, isExpanded: $isCanceledExpanded, tone: .canceled) {
                ForEach(report.canceled) { item in
                    Rectangle().fill(CockpitStyle.border.opacity(0.4)).frame(height: 1)
                    row(item)
                }
            }
        }
    }

    /// A collapsible report section with the Up Next header look: big uppercase title, a count
    /// while collapsed, and a chevron. Missed borrows Passed's orange italic; Canceled is muted.
    private func section<Rows: View>(
        _ title: String, count: Int, isExpanded: Binding<Bool>, tone: Tone = .standard,
        @ViewBuilder rows: () -> Rows
    ) -> some View {
        let titleColor: Color = switch tone {
        case .standard: CockpitStyle.ink.opacity(0.85)
        case .missed: .orange
        case .canceled: CockpitStyle.muted
        }
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.spring(duration: 0.3)) { isExpanded.wrappedValue.toggle() }
            } label: {
                HStack(spacing: 8) {
                    if tone == .missed {
                        Image(systemName: "clock.badge.exclamationmark")
                            .font(.subheadline.bold())
                            .foregroundStyle(Color.orange)
                    }
                    Text(title)
                        .font(CockpitStyle.mono(.title2, weight: .bold))
                        .italic(tone == .missed)
                        .cockpitUppercase()
                        .foregroundStyle(titleColor)
                    Spacer()
                    // Plain, not highlighted: nothing here is pending any more.
                    if !isExpanded.wrappedValue {
                        Text("\(count)")
                            .font(CockpitStyle.mono(.caption, weight: .bold))
                            .foregroundStyle(CockpitStyle.muted)
                    }
                    Image(systemName: isExpanded.wrappedValue ? "chevron.up" : "chevron.down")
                        .font(.caption.bold())
                        .foregroundStyle(CockpitStyle.muted)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title), \(count) \(count == 1 ? "item" : "items")")
            .accessibilityHint(isExpanded.wrappedValue ? "Collapse" : "Expand")

            if isExpanded.wrappedValue {
                rows()
            }
        }
    }

    /// A read-only plan item row: a status glyph in place of `CockpitDeadlineRow`'s toggle
    /// button, and no context menu.
    private func row(_ item: PlanItem) -> some View {
        let glyph: String? = switch item.status {
        case .completed: "checkmark"
        case .canceled: "xmark"
        case .pending: nil
        }
        let glyphColor: Color = switch item.status {
        case .completed: CockpitStyle.routeBlue
        case .canceled: CockpitStyle.muted
        case .pending: .orange
        }
        let statusLabel: String = switch item.status {
        case .completed: "Completed"
        case .canceled: "Canceled"
        case .pending: "Missed"
        }
        return HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(glyphColor.opacity(item.status == .pending ? 0.6 : 1), lineWidth: 1.5)
                    .frame(width: 26, height: 26)
                if let glyph {
                    Image(systemName: glyph)
                        .font(.caption.bold())
                        .foregroundStyle(glyphColor)
                }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(CockpitStyle.mono(.body, weight: .semibold))
                    .cockpitUppercase()
                    .strikethrough(item.status != .pending)
                    .foregroundStyle(
                        item.isFlagged
                            ? CockpitStyle.inkOnHighlighter
                            : (item.status == .pending ? CockpitStyle.ink : CockpitStyle.muted)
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
        .accessibilityElement(children: .combine)
        .accessibilityValue(statusLabel)
    }
}

#if DEBUG

#Preview("Report") {
    let items = CockpitPreviewData.items()
    CockpitPreviewCanvas {
        CockpitPastDayReport(
            report: PastDayReport(
                completed: [items[0]], missed: [items[1], items[4]], canceled: [items[5]]
            ),
            isDayEmpty: false
        )
    }
}

#endif
