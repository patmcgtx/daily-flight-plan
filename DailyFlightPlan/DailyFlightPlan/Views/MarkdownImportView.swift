//
//  MarkdownImportView.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData

// MARK: - View

/// Import sheet: paste text, then sort the parsed items on the board (`ImportReviewView`) before
/// anything is saved. Imports one-off items only; routines have their own import (Maintenance).
struct MarkdownImportView: View {

    var selectedDate: Date

    @State private var viewModel = MarkdownImportViewModel()
    @State private var isShowingHelp = false
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \PlanCategory.name) private var contexts: [PlanCategory]
    @Query private var storedItems: [PlanItem]

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isParsed {
                    ImportReviewView(viewModel: viewModel, date: selectedDate) { viewModel.reset() }
                } else {
                    pasteView
                }
            }
            .navigationTitle(viewModel.isParsed ? "" : "Paste Text")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { isShowingHelp = true } label: {
                        Image(systemName: "info.circle")
                    }
                    .accessibilityLabel("How it works")
                }
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isParsed {
                        Button("Add \(viewModel.boardDrafts.count)") {
                            viewModel.commit(to: modelContext)
                            dismiss()
                        }
                        .disabled(viewModel.boardDrafts.isEmpty || !viewModel.duplicateDrafts.isEmpty)
                    } else {
                        Button("Review") {
                            Task {
                                await viewModel.parse(on: selectedDate, contexts: contexts, existing: storedItems)
                            }
                        }
                        .disabled(
                            viewModel.rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || viewModel.isParsing
                        )
                    }
                }
            }
            .sheet(isPresented: $isShowingHelp) { ImportHelpView() }
            .overlay {
                if viewModel.isParsing {
                    ZStack {
                        Color.black.opacity(0.15).ignoresSafeArea()
                        VStack(spacing: 12) {
                            ProgressView().controlSize(.large)
                            Text("Analyzing…").foregroundStyle(.secondary)
                        }
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                    }
                }
            }
            .alert("Import Failed", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("OK") { }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
        .tint(CockpitStyle.ink)
        .onAppear { viewModel.prepopulateFromClipboard() }
        #if os(macOS)
        .frame(minWidth: 500, minHeight: 440)
        #endif
    }

    private var pasteView: some View {
        TextEditor(text: $viewModel.rawText)
            .font(CockpitStyle.mono(.body))
            .foregroundStyle(CockpitStyle.ink)
            .scrollContentBackground(.hidden)
            .padding(12)
            .cockpitCard()
            .padding()
            .background { CockpitStyle.background.ignoresSafeArea() }
    }
}

// MARK: - Help sheet

private struct ImportHelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    helpRow(
                        icon: "doc.text",
                        title: "Paste any task list",
                        detail: "Works with Things exports, plain text, or any markdown checklist (- [ ] format). Tap Review and the AI analyzes it."
                    )
                    helpRow(
                        icon: "brain",
                        title: "What the AI does",
                        detail: "Strips checkboxes and date prefixes, picks the best day segment for each task, and suggests your contexts."
                    )
                    helpRow(
                        icon: "square.grid.2x2",
                        title: "Luggage Check",
                        detail: "Four steps: Security clears duplicates, Schedule drags items between day segments, Baggage Tags assigns contexts, and Boarding is a final read-through. Tap an item to edit it. Nothing is saved until you tap Add."
                    )
                    helpRow(
                        icon: "doc.on.doc",
                        title: "Possible duplicates",
                        detail: "Items that look like ones already in your plan stop at Security. Keep or discard each one, or tap Drop all."
                    )
                    helpRow(
                        icon: "exclamationmark.triangle",
                        title: "No Apple Intelligence?",
                        detail: "The app strips formatting and imports every line as an Open item so you can sort them yourself."
                    )
                }
            }
            .navigationTitle("How it works")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 320)
        #endif
    }

    private func helpRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    MarkdownImportView(selectedDate: .now)
        .modelContainer(try! ModelContainer.inMemorySampleContainer())
}
