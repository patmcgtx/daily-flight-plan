//
//  CockpitCardHeaders.swift
//  DailyFlightPlan
//
// Headers shared by the Cockpit's segment cards and Open card.
import SwiftUI

/// The expanded header: title, subtitle (with a NOW marker for the current segment) and a
/// progress ring.
struct CockpitCardHeader: View {
    let title: String
    let subtitle: String
    let completed: Int
    let total: Int
    let pct: Double
    let isCurrent: Bool
    let allDone: Bool
    var hasOverdue: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(CockpitStyle.mono(.title2, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(isCurrent ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink.opacity(0.85))
                        .padding(.horizontal, isCurrent ? 4 : 0)
                        .background(isCurrent ? CockpitStyle.highlighter : Color.clear)
                    Spacer()
                }

                HStack(spacing: 5) {
                    if isCurrent {
                        Circle().fill(.red).frame(width: 6, height: 6)
                        Text("NOW  ·")
                            .font(CockpitStyle.mono(.caption, weight: .bold))
                            .foregroundStyle(.red)
                    }
                    Text(subtitle)
                        .font(CockpitStyle.mono(.caption))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.muted)
                }
            }

            Spacer()

            ZStack {
                Circle()
                    .stroke(CockpitStyle.border.opacity(0.25), lineWidth: 6)
                if total > 0 {
                    Circle()
                        .trim(from: 0, to: pct)
                        .stroke(
                            allDone ? Color.green : CockpitStyle.ink,
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(duration: 0.4), value: completed)
                }
                Text(hasOverdue ? "! \(completed)/\(total)" : "\(completed)/\(total)")
                    .font(CockpitStyle.mono(.caption2, weight: .bold))
                    .foregroundStyle(allDone && total > 0 ? Color.green : hasOverdue ? Color.orange : CockpitStyle.muted)
            }
            .frame(width: 56, height: 56)
        }
        .padding(16)
        .contentShape(Rectangle())
    }
}

/// The collapsed segment header: name, time range, and a one-line summary or remaining count.
struct CockpitCollapsedSegmentHeader: View {
    let viewModel: DayViewModel
    let section: DaySection
    let completed: Int
    let total: Int
    let isCurrent: Bool
    let allDone: Bool
    var hasOverdue: Bool = false
    var hasFlagged: Bool = false

    var body: some View {
        let summary = viewModel.sectionSummaries[section]
        let isLoading = viewModel.loadingSummarySections.contains(section)

        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text(section.displayName)
                        .font(CockpitStyle.mono(.headline, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(isCurrent ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                        .padding(.horizontal, isCurrent ? 4 : 0)
                        .background(isCurrent ? CockpitStyle.highlighter : Color.clear)
                    Text("·")
                        .font(CockpitStyle.mono(.caption))
                        .foregroundStyle(CockpitStyle.muted)
                    Text(section.timeRangeLabel)
                        .font(CockpitStyle.mono(.caption))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.muted)
                    if isCurrent {
                        Circle().fill(.red).frame(width: 5, height: 5)
                        Text("NOW")
                            .font(CockpitStyle.mono(.caption, weight: .bold))
                            .foregroundStyle(.red)
                    }
                }

                if let summary {
                    Text(summary)
                        .font(CockpitStyle.mono(.caption))
                        .foregroundStyle(CockpitStyle.muted)
                        .lineLimit(2)
                } else if isLoading {
                    CockpitLoadingDots()
                } else if allDone && total > 0 {
                    Text("All done ✓")
                        .font(CockpitStyle.mono(.caption))
                        .foregroundStyle(.green)
                } else if total > 0 {
                    Text("\(total - completed) remaining")
                        .font(CockpitStyle.mono(.caption))
                        .foregroundStyle(CockpitStyle.muted)
                } else {
                    Text("Nothing scheduled")
                        .font(CockpitStyle.mono(.caption))
                        .foregroundStyle(CockpitStyle.muted)
                }
            }

            Spacer()

            if total > 0 {
                Text(allDone ? "✓ \(completed)/\(total)" : hasOverdue ? "! \(completed)/\(total)" : "\(completed)/\(total)")
                    .font(CockpitStyle.mono(.caption2, weight: .bold))
                    .foregroundStyle(
                        hasFlagged
                            ? CockpitStyle.inkOnHighlighter
                            : (allDone ? .green : hasOverdue ? Color.orange : CockpitStyle.muted)
                    )
                    .padding(.horizontal, hasFlagged ? 4 : 0)
                    .background(hasFlagged ? CockpitStyle.highlighter : Color.clear)
            }
        }
        .padding(16)
        .contentShape(Rectangle())
        .frame(maxWidth: .infinity)
    }
}

/// Pulsing dots shown while an AI summary loads.
struct CockpitLoadingDots: View {
    var body: some View {
        Text("···")
            .font(CockpitStyle.mono(.caption))
            .foregroundStyle(CockpitStyle.muted)
            .phaseAnimator([1.0, 0.3]) { view, opacity in
                view.opacity(opacity)
            } animation: { _ in
                .easeInOut(duration: 0.7)
            }
    }
}

#if DEBUG

#Preview("Card headers") {
    CockpitPreviewCanvas {
        CockpitCardHeader(
            title: "Morning", subtitle: "9:00 AM – 12:00 PM", completed: 2, total: 5,
            pct: 0.4, isCurrent: true, allDone: false
        )
        CockpitCardHeader(
            title: "Afternoon", subtitle: "12:00 PM – 5:00 PM", completed: 1, total: 4,
            pct: 0.25, isCurrent: false, allDone: false, hasOverdue: true
        )
        CockpitCardHeader(
            title: "Evening", subtitle: "5:00 PM – 9:00 PM", completed: 3, total: 3,
            pct: 1, isCurrent: false, allDone: true
        )
        CockpitCollapsedSegmentHeader(
            viewModel: DayViewModel(), section: .morning, completed: 2, total: 5,
            isCurrent: true, allDone: false, hasFlagged: true
        )
        CockpitLoadingDots()
    }
}

#endif
