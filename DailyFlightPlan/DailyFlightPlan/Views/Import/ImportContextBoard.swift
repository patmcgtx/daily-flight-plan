//
//  ImportContextBoard.swift
//  DailyFlightPlan
//
// The sort board's Contexts view: one card per context plus "No context". Contexts are
// many-to-many, so dropping a pill on a card *adds* that context (the pill stays on its other
// cards); the card's "+" picks several items at once. Dropping on "No context" clears an item's
// contexts.
import SwiftUI
import SwiftData
import Flow

struct ImportContextBoard: View {
    let viewModel: MarkdownImportViewModel
    let onEdit: (ImportDraft) -> Void

    @Query(sort: \PlanCategory.name) private var categories: [PlanCategory]

    @State private var pickingFor: PlanCategory?

    var body: some View {
        VStack(spacing: 16) {
            if categories.isEmpty {
                ImportBoardCard(title: "Contexts", subtitle: "none yet", count: 0) {
                    ImportEmptyNote(text: "Create contexts from the Context button on the Cockpit, then import again.")
                }
            }
            ForEach(categories) { category in
                contextCard(category)
            }
            noContextCard
        }
        .sheet(item: $pickingFor) { category in
            ImportContextPicker(category: category, viewModel: viewModel)
        }
    }

    private func contextCard(_ category: PlanCategory) -> some View {
        let drafts = viewModel.boardDrafts.filter { $0.hasContext(category) }
        return ImportBoardCard(
            title: category.name,
            subtitle: "context",
            count: drafts.count,
            onDrop: { dropped in
                guard let id = UUID(uuidString: dropped) else { return false }
                withAnimation(.spring(duration: 0.3)) { viewModel.addContext(category, to: id) }
                return true
            },
            accessory: {
                Button { pickingFor = category } label: {
                    Image(systemName: "plus")
                        .font(.title3)
                        .foregroundStyle(CockpitStyle.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add items to \(category.name)")
            }
        ) {
            if drafts.isEmpty {
                ImportEmptyNote(text: "Drop items here, or tap +")
            } else {
                pills(drafts) { draft in
                    (category.name, { withAnimation { viewModel.removeContext(category, from: draft.id) } })
                }
            }
        }
    }

    private var noContextCard: some View {
        let drafts = viewModel.boardDrafts.filter { $0.categories.isEmpty }
        return ImportBoardCard(
            title: "No context",
            subtitle: "not tagged",
            count: drafts.count,
            onDrop: { dropped in
                guard let id = UUID(uuidString: dropped) else { return false }
                withAnimation(.spring(duration: 0.3)) {
                    viewModel.clearContexts(of: id)
                }
                return true
            }
        ) {
            if drafts.isEmpty {
                ImportEmptyNote(text: "Every item has a context")
            } else {
                pills(drafts) { _ in nil }
            }
        }
    }

    private func pills(
        _ drafts: [ImportDraft],
        removal: @escaping (ImportDraft) -> (name: String, action: () -> Void)?
    ) -> some View {
        HFlow(spacing: 8) {
            ForEach(drafts) { draft in
                ImportDraftPill(
                    draft: draft,
                    onEdit: { onEdit(draft) },
                    onToggleFlag: { viewModel.toggleFlag(draft.id) },
                    removeFromContext: removal(draft)
                )
                .draggable(draft.id.uuidString)
            }
        }
        .padding(16)
    }
}

/// Multi-select of the board's items for one context. Toggling a row adds or removes it.
private struct ImportContextPicker: View {
    let category: PlanCategory
    let viewModel: MarkdownImportViewModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(viewModel.boardDrafts) { draft in
                let isOn = draft.hasContext(category)
                Button {
                    if isOn {
                        viewModel.removeContext(category, from: draft.id)
                    } else {
                        viewModel.addContext(category, to: draft.id)
                    }
                } label: {
                    HStack {
                        Text(draft.title)
                            .font(CockpitStyle.mono(.subheadline, weight: .semibold))
                            .foregroundStyle(CockpitStyle.ink)
                        Spacer()
                        Image(systemName: isOn ? "checkmark.square.fill" : "square")
                            .foregroundStyle(CockpitStyle.ink)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .listRowBackground(CockpitStyle.surface)
            }
            .scrollContentBackground(.hidden)
            .background(CockpitStyle.background)
            .navigationTitle(category.name)
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(CockpitStyle.ink)
        .presentationDetents([.medium, .large])
    }
}
