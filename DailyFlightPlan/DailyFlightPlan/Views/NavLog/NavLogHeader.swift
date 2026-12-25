//
//  NavLogHeader.swift
//  DailyFlightPlan
//
// The Nav Log's pinned header: form code, title, "Today" button, a one-line summary of what's
// loaded, and the key to the row glyphs. Pinned (rather than a scrolling hero) because the log
// has no top: older days keep loading above it.
import SwiftUI

struct NavLogHeader: View {
    /// First and last day of the loaded window.
    let rangeStart: Date
    let rangeEnd: Date
    let visibleCount: Int
    let openCount: Int
    let isSearching: Bool
    let isTodayDisabled: Bool
    let onToday: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Form DFP-2 · Continuous record")
                        .font(CockpitStyle.mono(.caption2, weight: .semibold))
                        .cockpitUppercase()
                        .tracking(1)
                        .foregroundStyle(CockpitStyle.muted)
                    Text("Nav Log")
                        .font(CockpitStyle.mono(.title, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.ink)
                }
                Spacer()
                Button(action: onToday) {
                    Text("Today")
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.inkOnHighlighter)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(CockpitStyle.highlighter)
                        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
                        .background(Rectangle().fill(CockpitStyle.shadow).offset(x: 2, y: 3))
                        .opacity(isTodayDisabled ? 0.4 : 1)
                }
                .buttonStyle(.plain)
                .disabled(isTodayDisabled)
                .accessibilityLabel("Go to Today")
            }

            Rectangle().fill(CockpitStyle.border).frame(height: 1.5)

            HStack(spacing: 14) {
                stat("Range", isSearching ? "All dates" : "\(rangeStart.formatted(.dateTime.day().month(.abbreviated))) – \(rangeEnd.formatted(.dateTime.day().month(.abbreviated)))")
                stat("Visible", "\(visibleCount)")
                stat("Open", "\(openCount)")
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            legend
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .background(CockpitStyle.background.opacity(0.92))
    }

    private func stat(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(CockpitStyle.mono(.caption2))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.muted)
            Text(value)
                .font(CockpitStyle.mono(.caption, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.ink)
        }
    }

    private var legend: some View {
        HStack(spacing: 12) {
            key("Completed") { NavLogGlyph(status: .completed, size: 12) }
            key("Upcoming") { NavLogGlyph(status: .pending, size: 12) }
            key("Canceled") { NavLogGlyph(status: .canceled, size: 12) }
            key("Routine") {
                Image(systemName: "wrench").font(.caption2).foregroundStyle(CockpitStyle.muted)
            }
            Spacer(minLength: 0)
        }
        .accessibilityHidden(true)
    }

    private func key<Glyph: View>(_ label: String, @ViewBuilder glyph: () -> Glyph) -> some View {
        HStack(spacing: 4) {
            glyph()
            Text(label)
                .font(CockpitStyle.mono(.caption2))
                .foregroundStyle(CockpitStyle.muted)
        }
    }
}

/// A square status box: filled check when completed, empty when upcoming, crossed when canceled.
struct NavLogGlyph: View {
    let status: ItemStatus
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            Rectangle()
                .stroke(status == .canceled ? CockpitStyle.muted : CockpitStyle.border, lineWidth: 1.5)
            switch status {
            case .completed:
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundStyle(CockpitStyle.ink)
            case .canceled:
                Image(systemName: "xmark")
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundStyle(CockpitStyle.muted)
            case .pending:
                EmptyView()
            }
        }
        .frame(width: size, height: size)
    }
}
