//
//  ContextHeaderRow.swift
//  DailyFlightPlan
//
import SwiftUI

/// The "Context" row shown above a page while context(s) are selected, with a way to clear them.
/// Shared by Cockpit's focus mode (whose cards already name each context, so `names` is empty)
/// and Maintenance (which echoes the selected names in the row itself).
struct ContextHeaderRow: View {
    /// Selected context names to echo after the label; empty shows just "Context".
    var names: [String] = []
    var matchAll: Bool = false
    /// VoiceOver label for the clear button; defaults to Cockpit focus mode's wording.
    var clearLabel: LocalizedStringKey = "Leave context focus"
    let clearHint: LocalizedStringKey

    @Environment(\.categorySelectionService)
    private var categorySelectionService: CategorySelectionService?

    /// "Health", "Home, Work" (match any) or "Home + Work" (match all), in name order.
    /// Empty when `names` is empty.
    static func summary(names: [String], matchAll: Bool) -> String {
        names
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .joined(separator: matchAll ? " + " : ", ")
    }

    private var summary: String { Self.summary(names: names, matchAll: matchAll) }

    var body: some View {
        HStack(spacing: 8) {
            label
                .font(CockpitStyle.mono(.caption2, weight: .bold))
                .cockpitUppercase()
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                withAnimation(.spring(duration: 0.3)) {
                    categorySelectionService?.clearAllSelections()
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(CockpitStyle.muted)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(clearLabel)
            .accessibilityHint(clearHint)
        }
        .padding(.leading, 16)
        // The row is mostly empty space, so let the cards sit closer underneath it.
        .padding(.bottom, -8)
    }

    private var label: Text {
        let title = Text("Context").foregroundStyle(CockpitStyle.muted)
        guard !summary.isEmpty else { return title }
        return Text("\(title) \(Text("·").foregroundStyle(CockpitStyle.muted)) \(Text(summary).foregroundStyle(CockpitStyle.ink))")
    }
}
