//
//  ImportSegmentBoard.swift
//  DailyFlightPlan
//
// The sort board's Segments view: a duplicates pile (only while it has entries) above one card per
// day segment and Open, laid out like the Cockpit. Drafts start in the segment the AI guessed;
// drag a pill to another card (or use its menu) to move it.
import SwiftUI
import Flow

struct ImportSegmentBoard: View {
    let viewModel: MarkdownImportViewModel
    let onEdit: (ImportDraft) -> Void

    var body: some View {
        VStack(spacing: 16) {
            if !viewModel.duplicateDrafts.isEmpty {
                duplicatesPile
            }
            ForEach(DaySection.allCases) { section in
                segmentCard(section)
            }
            segmentCard(nil)
        }
    }

    // MARK: Segment cards

    private func segmentCard(_ section: DaySection?) -> some View {
        let drafts = viewModel.boardDrafts.filter { $0.section == section }
        return ImportBoardCard(
            title: section?.displayName ?? "Open",
            subtitle: section?.timeRangeLabel ?? "no specific time",
            count: drafts.count,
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

    // MARK: Duplicates pile

    /// Drafts that look like items already in the plan. Each waits here until the user keeps it
    /// (it joins the board) or discards it; unresolved ones are not saved.
    private var duplicatesPile: some View {
        ImportBoardCard(
            title: "Possible duplicates",
            subtitle: "keep or discard each one",
            count: viewModel.duplicateDrafts.count
        ) {
            VStack(spacing: 0) {
                ForEach(viewModel.duplicateDrafts) { draft in
                    duplicateRow(draft)
                    if draft.id != viewModel.duplicateDrafts.last?.id {
                        Rectangle().fill(CockpitStyle.border.opacity(0.25)).frame(height: 1)
                    }
                }
            }
        }
    }

    private func duplicateRow(_ draft: ImportDraft) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ImportDraftPill(draft: draft, onEdit: { onEdit(draft) })
            if let match = draft.possibleDuplicate {
                // The existing item the draft matched, so the user can judge.
                Text("Already in plan: \(match.title) · "
                     + match.date.formatted(.dateTime.weekday(.abbreviated).month().day())
                     + " · \(match.section?.displayName ?? "Open")")
                    .font(CockpitStyle.mono(.caption))
                    .foregroundStyle(CockpitStyle.muted)
            }
            HStack(spacing: 8) {
                Button { withAnimation { viewModel.keep(draft.id) } } label: {
                    Label("Keep", systemImage: "checkmark")
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .foregroundStyle(CockpitStyle.inkOnHighlighter)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(CockpitStyle.highlighter)
                        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
                }
                Button { withAnimation { viewModel.discard(draft.id) } } label: {
                    Label("Discard", systemImage: "xmark")
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .foregroundStyle(CockpitStyle.ink)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
                }
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
