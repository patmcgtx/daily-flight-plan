//
//  ImportDuplicatesStep.swift
//  DailyFlightPlan
//
// The sort board's first step (shown only when the paste had possible duplicates): each draft that
// looks like an item already in the plan waits here until it is kept or discarded.
import SwiftUI

struct ImportDuplicatesStep: View {
    let viewModel: MarkdownImportViewModel
    let onEdit: (ImportDraft) -> Void

    /// Drafts that look like items already in the plan. Each waits here until the user keeps it
    /// (it joins the board) or discards it; unresolved ones are not saved.
    var body: some View {
        ImportBoardCard(
            title: "Possible duplicates",
            subtitle: "keep or discard each one",
            isCollapsible: false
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
