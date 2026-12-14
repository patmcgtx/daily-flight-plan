//
//  CockpitFocusView.swift
//  DailyFlightPlan
//
// Context focus mode: one card per selected context instead of the day's segments.
import SwiftUI
import SwiftData
import Flow

/// Focus mode's page: a "Context" row with a way out, above one card per selected context
/// (see `DayViewModel.focusSections`), each with its own progress and its items as pills.
struct CockpitFocusView: View {
    let viewModel: DayViewModel
    let sections: [FocusSection]

    @AppStorage(AppStorageKeys.showCompleted.rawValue)
    private var showCompleted: Bool = false

    @Environment(\.categorySelectionService)
    private var categorySelectionService: CategorySelectionService?

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Context")
                    .font(CockpitStyle.mono(.caption2, weight: .bold))
                    .cockpitUppercase()
                    .foregroundStyle(CockpitStyle.muted)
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
                .accessibilityLabel("Leave context focus")
                .accessibilityHint("Shows the whole day again, by segment")
            }
            .padding(.leading, 16)
            // The row is mostly empty space, so let the cards sit closer underneath it.
            .padding(.bottom, -8)

            ForEach(sections) { section in
                card(section)
            }
        }
    }

    /// One context's card: "WORK · 3 OF 7 DONE" (or "WORK · NO ITEMS") over its pills.
    private func card(_ section: FocusSection) -> some View {
        let status = section.total == 0
            ? "No items" : "\(section.done) of \(section.total) done"
        // Items exist but none are showing: all done with completed hidden, or filtered out.
        let emptyNote: String? = switch section.emptyNote(showingCompleted: showCompleted) {
        case .allDone: "All done"
        case .noMatches: "Nothing matches the current filters"
        case nil: nil
        }
        return VStack(alignment: .leading, spacing: 0) {
            Text("\(section.title) · \(status)")
                .font(CockpitStyle.mono(.headline, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(section.total == 0 ? CockpitStyle.muted : CockpitStyle.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .accessibilityLabel("\(section.title), \(status)")
                .accessibilityAddTraits(.isHeader)

            if !section.items.isEmpty {
                Rectangle().fill(CockpitStyle.border).frame(height: 1)
                HFlow(spacing: 8) {
                    ForEach(section.items) { item in
                        CockpitPill(item: item, isPassed: viewModel.isPassed(item)) { item in
                            viewModel.moveToNow([item], in: modelContext)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            } else if let emptyNote {
                Rectangle().fill(CockpitStyle.border).frame(height: 1)
                Text(emptyNote)
                    .font(CockpitStyle.mono(.subheadline))
                    .foregroundStyle(CockpitStyle.muted)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { Rectangle().fill(CockpitStyle.surface) }
        .overlay { Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5) }
    }
}

#if DEBUG

#Preview("Focus") {
    let items = CockpitPreviewData.items()
    CockpitPreviewCanvas {
        CockpitFocusView(
            viewModel: DayViewModel(),
            sections: [
                FocusSection(title: "Home", items: [items[1], items[3], items[4]], done: 1, total: 4),
                FocusSection(title: "Work", items: [], done: 0, total: 0),
            ]
        )
    }
    .modelContainer(try! ModelContainer.inMemorySampleContainer())
}

#endif
