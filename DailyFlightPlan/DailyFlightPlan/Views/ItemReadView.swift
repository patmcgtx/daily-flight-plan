//
//  ItemReadView.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData

/// The read mode of the item sheet: the item's title, when it's scheduled, and its Markdown
/// notes rendered with tappable links and checklists. "Edit" hands over to the form. The notes
/// can be expanded to a larger view (full screen on iPhone, a large sheet elsewhere).
struct ItemReadView: View {

    let item: PlanItem
    let onEdit: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var showExpandedNotes = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    notes
                }
                .padding()
            }
            .navigationTitle(item.isTemplate ? "Routine" : "Item")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Edit", action: onEdit)
                        .accessibilityIdentifier("edit-item")
                }
            }
        }
        .expandedNotesPresentation(isPresented: $showExpandedNotes) {
            ExpandedNotesView(item: item, onEdit: {
                showExpandedNotes = false
                onEdit()
            }, onToggleChecklist: toggleChecklist)
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 480)
        #endif
    }

    // MARK: Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if item.isFlagged {
                    Image(systemName: "flag.fill").foregroundStyle(.orange)
                        .accessibilityLabel("Flagged")
                }
                Text(item.title).font(.title2.bold())
            }
            if let when = whenText {
                Text(when).font(.subheadline).foregroundStyle(.secondary)
            }
            let contexts = (item.categories ?? []).map(\.name).sorted()
            if !contexts.isEmpty {
                Text(contexts.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private var whenText: String? {
        if let deadline = item.deadline {
            return deadline.formatted(date: .omitted, time: .shortened)
        }
        return item.daySection?.displayName
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Notes").font(.subheadline.weight(.semibold))
                Spacer()
                Button {
                    showExpandedNotes = true
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Expand notes")
            }
            MarkdownNotesView(markdown: item.notes, onToggleChecklist: toggleChecklist)
        }
    }

    private func toggleChecklist(line: Int) {
        item.notes = MarkdownNoteRenderer.togglingChecklist(in: item.notes, line: line)
        try? modelContext.save()
    }
}

/// The notes alone, larger, for reading a long routine or working through a checklist.
private struct ExpandedNotesView: View {

    let item: PlanItem
    let onEdit: () -> Void
    let onToggleChecklist: (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                MarkdownNotesView(
                    markdown: item.notes, onToggleChecklist: onToggleChecklist, isExpanded: true
                )
                .padding()
            }
            .navigationTitle(item.title)
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Edit", action: onEdit)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 640)
        #endif
    }
}

private extension View {
    /// Full screen on iPhone; a large-detent sheet on iPad and Mac, where full screen is too much.
    @ViewBuilder
    func expandedNotesPresentation<Content: View>(
        isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .phone {
            fullScreenCover(isPresented: isPresented, content: content)
        } else {
            sheet(isPresented: isPresented) {
                content().presentationDetents([.large])
            }
        }
        #else
        sheet(isPresented: isPresented, content: content)
        #endif
    }
}

#if DEBUG
#Preview("Read mode") {
    previewFilledItemForm { item in
        let _ = item.notes = """
            # Morning pages
            Write **three pages**. See [the guide](https://example.com/guide).

            - [ ] Open [Things](things:///show?id=today)
            - [x] Fill the kettle
            """
        ItemReadView(item: item, onEdit: {})
    }
}
#endif
