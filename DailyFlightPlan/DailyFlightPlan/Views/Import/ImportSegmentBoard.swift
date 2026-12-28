//
//  ImportSegmentBoard.swift
//  DailyFlightPlan
//
// The sort board's Segments step: one card per day segment and Open, laid out like the Cockpit.
// Drafts start in the segment the AI guessed; drag a pill to another card (or use its menu) to move it.
import SwiftUI
import Flow

struct ImportSegmentBoard: View {
    let viewModel: MarkdownImportViewModel
    let onEdit: (ImportDraft) -> Void

    var body: some View {
        VStack(spacing: 16) {
            ForEach(DaySection.allCases) { section in
                segmentCard(section)
            }
            segmentCard(nil)
        }
    }

    // MARK: Segment cards

    private func segmentCard(_ section: DaySection?) -> some View {
        let drafts = viewModel.boardDrafts.filter { $0.homeSection == section }
        return ImportBoardCard(
            title: section?.displayName ?? "Open",
            subtitle: section?.timeRangeLabel ?? "no specific time",
            onDrop: { dropped in
                guard let id = UUID(uuidString: dropped) else { return false }
                withAnimation(.spring(duration: 0.3)) { viewModel.move(id, to: section) }
                return true
            },
            accessory: {
                // In select mode, a card offers to take the current selection.
                if viewModel.isSelecting && !viewModel.selection.isEmpty {
                    Button {
                        withAnimation(.spring(duration: 0.3)) { viewModel.moveSelection(to: section) }
                    } label: {
                        Text("Move \(viewModel.selection.count) here")
                            .font(CockpitStyle.mono(.caption, weight: .bold))
                            .foregroundStyle(CockpitStyle.inkOnHighlighter)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 44)
                            .background(CockpitStyle.highlighter)
                            .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                }
            }
        ) {
            if drafts.isEmpty {
                ImportEmptyNote(text: "Drop items here")
            } else {
                HFlow(spacing: 8) {
                    ForEach(drafts) { draft in
                        ImportDraftPill(
                            draft: draft,
                            onEdit: { onEdit(draft) },
                            onMove: { target in
                                withAnimation(.spring(duration: 0.3)) { viewModel.move(draft.id, to: target) }
                            },
                            onToggleFlag: { viewModel.toggleFlag(draft.id) },
                            onDiscard: { withAnimation { viewModel.discard(draft.id) } },
                            selection: viewModel.isSelecting
                                ? (viewModel.selection.contains(draft.id), { viewModel.toggleSelection(draft.id) })
                                : nil
                        )
                        .draggable(draft.id.uuidString)
                    }
                }
                .padding(16)
            }
        }
    }
}
