//
//  MarkdownNotesView.swift
//  DailyFlightPlan
//
import SwiftUI

/// Renders an item's Markdown notes: headings, lists and checklists, with tappable links.
///
/// Links go through SwiftUI's `openURL`, so any scheme works (web pages open in the browser;
/// deep links like `things:///`, `maps:` or `tel:` hand off to the matching app). When nothing
/// can open a URL a short notice appears instead of nothing happening. Checklist boxes call
/// `onToggleChecklist` with the line to flip; pass nil for a read-only rendering.
struct MarkdownNotesView: View {

    let markdown: String
    var onToggleChecklist: ((Int) -> Void)?
    /// Larger type for the expanded view.
    var isExpanded = false

    @Environment(\.openURL) private var openURL
    @State private var failedURL: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: isExpanded ? 10 : 6) {
            ForEach(Array(MarkdownNoteRenderer.blocks(from: markdown).enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
            if failedURL != nil {
                Label("Can't open link", systemImage: "exclamationmark.triangle")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.openURL, OpenURLAction { url in
            // `openURL` here is the action from outside this modifier, so this doesn't recurse.
            openURL(url) { accepted in
                withAnimation { failedURL = accepted ? nil : url }
                if !accepted { dismissFailureNotice(for: url) }
            }
            return .handled
        })
    }

    /// Hides the notice after a few seconds, unless a later link tap has replaced it.
    private func dismissFailureNotice(for url: URL) {
        Task {
            try? await Task.sleep(for: .seconds(3))
            if failedURL == url { withAnimation { failedURL = nil } }
        }
    }

    // MARK: Blocks

    private var bodyFont: Font { isExpanded ? .title3 : .body }

    @ViewBuilder
    private func view(for block: MarkdownNoteRenderer.Block) -> some View {
        switch block {
        case .heading(let level, let text):
            Text(styled(text))
                .font(headingFont(level))
                .padding(.top, level == 1 ? 0 : 4)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let text):
            Text(styled(text)).font(bodyFont)
        case .bullet(let indent, let text):
            row(indent: indent) {
                Text("•").foregroundStyle(.secondary).accessibilityHidden(true)
            } content: {
                Text(styled(text))
            }
        case .numbered(let indent, let number, let text):
            row(indent: indent) {
                Text("\(number).").foregroundStyle(.secondary).monospacedDigit().accessibilityHidden(true)
            } content: {
                Text(styled(text))
            }
        case .checklist(let line, let indent, let isChecked, let text):
            row(indent: indent, alignment: .center) {
                checkbox(line: line, isChecked: isChecked, text: text)
            } content: {
                Text(styled(text))
                    .strikethrough(isChecked)
                    .foregroundStyle(isChecked ? .secondary : .primary)
            }
        case .spacer:
            Color.clear.frame(height: 2)
        }
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: isExpanded ? .largeTitle.bold() : .title2.bold()
        case 2: isExpanded ? .title.bold() : .title3.bold()
        default: isExpanded ? .title2.weight(.semibold) : .headline
        }
    }

    private func row<Marker: View, Content: View>(
        indent: Int, alignment: VerticalAlignment = .firstTextBaseline,
        @ViewBuilder marker: () -> Marker, @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: alignment, spacing: 8) {
            marker()
            content()
        }
        .font(bodyFont)
        .padding(.leading, CGFloat(indent) * 20)
    }

    /// A separate tap target from the item's text, so tapping a link on the same line opens the
    /// link rather than toggling the box. 44pt minimum hit area per the project's convention.
    @ViewBuilder
    private func checkbox(line: Int, isChecked: Bool, text: AttributedString) -> some View {
        let image = Image(systemName: isChecked ? "checkmark.square.fill" : "square")
        if let onToggleChecklist {
            Button { onToggleChecklist(line) } label: {
                image
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Only the leading edge overlaps the row's margin; the full 44pt width stays in the
            // layout so the hit area can't reach the text (and its links) beside the box.
            .padding(.leading, -12)
            .accessibilityLabel(String(text.characters))
            .accessibilityValue(isChecked ? "Checked" : "Unchecked")
            .accessibilityAddTraits(.isToggle)
        } else {
            image.foregroundStyle(.secondary).accessibilityHidden(true)
        }
    }

    /// Makes links read as links: underlined in the accent color.
    private func styled(_ text: AttributedString) -> AttributedString {
        var result = text
        for run in text.runs where run.link != nil {
            result[run.range].underlineStyle = .single
            result[run.range].foregroundColor = .accentColor
        }
        return result
    }
}

#if DEBUG
#Preview("Notes") {
    ScrollView {
        MarkdownNotesView(markdown: """
            # Morning pages
            Write **three pages** before *anything* else. See [the guide](https://example.com/guide)
            or https://example.com/raw.

            ## Setup
            - Coffee
            - Notebook
              - The *good* pen
            1. Sit down
            2. Set a [timer](shortcuts://run-shortcut?name=Timer)

            ### Checklist
            - [ ] Open [Things](things:///show?id=today)
            - [x] Fill the kettle
            - [ ] Call [Mum](tel:+15555550123)
            """, onToggleChecklist: { _ in })
        .padding()
    }
}
#endif
