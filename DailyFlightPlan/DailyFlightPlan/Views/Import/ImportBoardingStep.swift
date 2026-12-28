//
//  ImportBoardingStep.swift
//  DailyFlightPlan
//
// The Luggage Check's last step, "Boarding": everything that is about to be added, as one read-only
// list grouped by day segment, with each item's time, flag, note and tags. Tap a row to fix it
// before approving with Add.
import SwiftUI
import SwiftData

struct ImportBoardingStep: View {
    let viewModel: MarkdownImportViewModel
    let onEdit: (ImportDraft) -> Void

    var body: some View {
        VStack(spacing: 16) {
            summary
            if viewModel.boardDrafts.isEmpty {
                ImportBoardCard(title: "Nothing to board", isCollapsible: false) {
                    ImportEmptyNote(text: "Every item was dropped. Go back to paste more text.")
                }
            }
            ForEach(DaySection.allCases) { section in
                group(section)
            }
            group(nil)
        }
    }

    // MARK: Summary

    private var summary: some View {
        let drafts = viewModel.boardDrafts
        let tagged = drafts.filter { !$0.categories.isEmpty }.count
        let noted = drafts.filter { !$0.notes.isEmpty }.count
        let flagged = drafts.filter(\.isFlagged).count
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(drafts.count) \(drafts.count == 1 ? "item" : "items") ready to board")
                .font(CockpitStyle.mono(.headline, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.ink)
            Text("\(tagged) tagged · \(noted) with notes · \(flagged) flagged")
                .font(CockpitStyle.mono(.caption, weight: .semibold))
                .foregroundStyle(CockpitStyle.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .cockpitCard()
        .accessibilityElement(children: .combine)
    }

    // MARK: Segment groups

    @ViewBuilder
    private func group(_ section: DaySection?) -> some View {
        let drafts = viewModel.boardDrafts.filter { $0.section == section }
        if !drafts.isEmpty {
            ImportBoardCard(
                title: section?.displayName ?? "Open",
                subtitle: section?.timeRangeLabel ?? "no specific time"
            ) {
                VStack(spacing: 0) {
                    ForEach(drafts) { draft in
                        row(draft)
                        if draft.id != drafts.last?.id {
                            Rectangle().fill(CockpitStyle.border.opacity(0.25)).frame(height: 1)
                        }
                    }
                }
            }
        }
    }

    private func row(_ draft: ImportDraft) -> some View {
        Button { onEdit(draft) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if draft.isFlagged {
                        Image(systemName: "flag.fill")
                            .font(.caption)
                            .foregroundStyle(CockpitStyle.ink)
                            .accessibilityLabel("Flagged")
                    }
                    if let deadline = draft.deadline {
                        Text(deadline, format: .dateTime.hour().minute())
                            .font(CockpitStyle.mono(.caption))
                            .foregroundStyle(CockpitStyle.muted)
                    }
                    Text(draft.title)
                        .font(CockpitStyle.mono(.subheadline, weight: .semibold))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.ink)
                        .multilineTextAlignment(.leading)
                }
                if !draft.notes.isEmpty {
                    Label(draft.notes, systemImage: "note.text")
                        .font(CockpitStyle.mono(.caption))
                        .foregroundStyle(CockpitStyle.muted)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                }
                if !draft.categories.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(draft.categories, id: \.persistentModelID) { tag in
                            Text(tag.name)
                                .font(CockpitStyle.mono(.caption2, weight: .semibold))
                                .foregroundStyle(CockpitStyle.routeBlue)
                                .padding(.horizontal, 4)
                                .overlay(Rectangle().stroke(CockpitStyle.routeBlue.opacity(0.7), lineWidth: 1))
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Edit")
    }
}
