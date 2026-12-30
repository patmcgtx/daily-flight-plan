//
//  ItemNotesViewer.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData

/// A note indicator (the icon or preview line on a pill or row) that opens the item's note on
/// its own: rendered Markdown with tappable links and checklists, and an Edit mode for the note
/// text itself. It is a shortcut to the note with no access to the rest of the item; tapping
/// anywhere else on the item opens the item form as usual.
struct ItemNotesButton<Label: View>: View {

    let item: PlanItem
    @ViewBuilder let label: () -> Label

    @Environment(\.modelContext) private var modelContext
    @State private var isPresented = false

    var body: some View {
        Button { isPresented = true } label: { label() }
            .buttonStyle(.plain)
            .accessibilityLabel("Show notes")
            .notesPresentation(isPresented: $isPresented) {
                NoteView(
                    title: item.title,
                    notes: Binding(get: { item.notes }, set: { item.notes = $0 }),
                    onCommit: { try? modelContext.save() }
                )
            }
    }
}

/// In an item form: a truncated preview of the note and a button that opens the note view.
/// Edits go to `notes` (the form's working copy) and are stored when the form is saved.
struct ItemNotesPreviewButton: View {

    let title: String
    @Binding var notes: String
    /// Shown when the note is empty.
    var emptyPrompt = "Add a note"

    @State private var isPresented = false

    private var isEmpty: Bool {
        notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Button { isPresented = true } label: {
            HStack(alignment: .top, spacing: 8) {
                Group {
                    if isEmpty {
                        Text(emptyPrompt).foregroundStyle(.secondary)
                    } else {
                        Text(MarkdownNoteRenderer.previewText(from: notes, lines: 3))
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isEmpty ? "square.and.pencil" : "arrow.up.left.and.arrow.down.right")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(minHeight: 44, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isEmpty ? "Add note" : "View or edit note")
        .accessibilityValue(isEmpty ? "" : MarkdownNoteRenderer.previewText(from: notes, lines: 3))
        .notesPresentation(isPresented: $isPresented) {
            NoteView(title: title, notes: $notes)
        }
    }
}

/// A note on its own and large, with a View / Edit toggle at the top and Cancel / Save in the
/// toolbar. View renders the Markdown (links open, checklist boxes toggle); Edit shows the raw
/// text. Changes are held in a draft: Save stores it and closes, Cancel discards it and closes.
/// The toggle shows the draft either way, so an unsaved edit can be previewed before saving.
struct NoteView: View {

    private enum Mode: String, CaseIterable {
        case view = "View"
        case edit = "Edit"
    }

    let title: String
    @Binding var notes: String
    /// Called after every change to `notes`, so a caller that owns stored data can persist it.
    var onCommit: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode
    @State private var draft: String
    @State private var confirmDiscard = false

    /// An empty note opens straight into Edit.
    init(title: String, notes: Binding<String>, onCommit: (() -> Void)? = nil) {
        self.title = title
        _notes = notes
        self.onCommit = onCommit
        let empty = notes.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        _mode = State(initialValue: empty ? .edit : .view)
        _draft = State(initialValue: notes.wrappedValue)
    }

    private var hasUnsavedChanges: Bool { draft != notes }

    var body: some View {
        NavigationStack {
            Group {
                switch mode {
                case .view: reader
                case .edit: editor
                }
            }
            .background { CockpitStyle.background.ignoresSafeArea() }
            .safeAreaInset(edge: .top, spacing: 0) {
                modeToggle
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(CockpitStyle.background.opacity(0.92))
            }
            .navigationTitle(title)
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { cancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .accessibilityIdentifier("save-note")
                }
            }
            .confirmationDialog(
                "Discard your changes to this note?", isPresented: $confirmDiscard,
                titleVisibility: .visible
            ) {
                Button("Discard Changes", role: .destructive) { dismiss() }
                Button("Keep Editing", role: .cancel) { }
            }
        }
        .tint(CockpitStyle.ink)
        // Swiping the sheet down must not silently throw away an edit.
        .interactiveDismissDisabled(hasUnsavedChanges)
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 640)
        #endif
    }

    // MARK: Pieces

    /// A square-cornered View / Edit toggle: the chosen side is a highlighter-yellow stamp.
    private var modeToggle: some View {
        HStack(spacing: 0) {
            ForEach(Mode.allCases, id: \.self) { option in
                let isOn = mode == option
                Button { mode = option } label: {
                    Text(option.rawValue)
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(isOn ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? CockpitStyle.highlighter : Color.clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mode")
    }

    /// The note sits on a paper card, like the cards on the Cockpit.
    private var reader: some View {
        ScrollView {
            Group {
                if draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("No note yet.")
                        .font(CockpitStyle.mono(.callout))
                        .foregroundStyle(CockpitStyle.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    MarkdownNotesView(markdown: draft, onToggleChecklist: toggleChecklist, isExpanded: true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cockpitCard()
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
    }

    private var editor: some View {
        TextEditor(text: $draft)
            .font(CockpitStyle.mono(.body)) // same as the import paste area
            .foregroundStyle(CockpitStyle.ink)
            .autocorrectionDisabled()
            .scrollContentBackground(.hidden)
            .padding(12)
            .cockpitCard()
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 16)
            .accessibilityLabel("Note")
    }

    // MARK: Actions

    private func save() {
        if hasUnsavedChanges {
            notes = draft
            onCommit?()
        }
        dismiss()
    }

    private func cancel() {
        if hasUnsavedChanges {
            confirmDiscard = true
        } else {
            dismiss()
        }
    }

    /// Ticking a box while following a checklist stores straight away when there is nothing else
    /// pending; if the text has unsaved edits, the tick joins them and waits for Save.
    private func toggleChecklist(line: Int) {
        let wasClean = !hasUnsavedChanges
        draft = MarkdownNoteRenderer.togglingChecklist(in: draft, line: line)
        if wasClean {
            notes = draft
            onCommit?()
        }
    }
}

extension View {
    /// Full screen on iPhone; a large-detent sheet on iPad and Mac, where full screen is too much.
    @ViewBuilder
    func notesPresentation<Content: View>(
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
private struct NoteViewPreview: View {
    @State private var notes = """
        # Morning pages
        Write **three pages**. See [the guide](https://example.com/guide).

        - [ ] Open [Things](things:///show?id=today)
        - [x] Fill the kettle
        """

    var body: some View {
        NoteView(title: "Morning pages", notes: $notes)
    }
}

#Preview("Note view") { NoteViewPreview() }
#endif
