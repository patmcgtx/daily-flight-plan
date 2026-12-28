//
//  MarkdownNoteRendererTests.swift
//  DailyFlightPlanTests
//

import Testing
import Foundation
@testable import DailyFlightPlan

struct MarkdownNoteRendererTests {

    typealias Block = MarkdownNoteRenderer.Block

    private func plain(_ text: AttributedString) -> String { String(text.characters) }

    private func links(in text: AttributedString) -> [URL] { text.runs.compactMap(\.link) }

    // MARK: Blocks

    @Test("Plain text passes through as a single paragraph")
    func plainText() {
        #expect(MarkdownNoteRenderer.blocks(from: "Remember the sink!") == [
            .paragraph(AttributedString("Remember the sink!"))
        ])
    }

    @Test("An empty or whitespace-only note renders no blocks", arguments: ["", "  ", "\n\n", " \n \n"])
    func emptyNote(markdown: String) {
        #expect(MarkdownNoteRenderer.blocks(from: markdown).isEmpty)
    }

    @Test("Heading levels one to three are recognised", arguments: [
        ("# Title", 1, "Title"),
        ("## Section", 2, "Section"),
        ("### Step", 3, "Step"),
    ])
    func headings(markdown: String, level: Int, text: String) {
        #expect(MarkdownNoteRenderer.blocks(from: markdown) == [
            .heading(level: level, text: AttributedString(text))
        ])
    }

    @Test("Lines that only look like headings stay paragraphs", arguments: [
        "#hashtag", "#### too deep", "Not # a heading",
    ])
    func notHeadings(markdown: String) {
        let blocks = MarkdownNoteRenderer.blocks(from: markdown)
        #expect(blocks.count == 1)
        if case .paragraph = blocks[0] {} else { Issue.record("Expected a paragraph, got \(blocks[0])") }
    }

    @Test("Bullets, numbered items and indentation are recognised", arguments: [
        ("- Milk", Block.bullet(indent: 0, text: AttributedString("Milk"))),
        ("* Milk", Block.bullet(indent: 0, text: AttributedString("Milk"))),
        ("  - Oat", Block.bullet(indent: 1, text: AttributedString("Oat"))),
        ("3. Third", Block.numbered(indent: 0, number: 3, text: AttributedString("Third"))),
        ("   2. Nested", Block.numbered(indent: 1, number: 2, text: AttributedString("Nested"))),
    ])
    func lists(markdown: String, expected: Block) {
        #expect(MarkdownNoteRenderer.blocks(from: markdown) == [expected])
    }

    @Test("Checklist items report their checked state and source line", arguments: [
        ("- [ ] Pack", false),
        ("- [x] Pack", true),
        ("- [X] Pack", true),
    ])
    func checklists(markdown: String, isChecked: Bool) {
        let blocks = MarkdownNoteRenderer.blocks(from: "Intro\n" + markdown)
        #expect(blocks.last == .checklist(
            line: 1, indent: 0, isChecked: isChecked, text: AttributedString("Pack")
        ))
    }

    @Test("A bullet that merely starts with a bracket is not a checklist")
    func bracketBullet() {
        let block = MarkdownNoteRenderer.blocks(from: "- [link](https://example.com)")[0]
        if case .bullet(_, let text) = block {
            #expect(plain(text) == "link")
        } else {
            Issue.record("Expected a bullet, got \(block)")
        }
    }

    @Test("Blank lines separate blocks but leading, trailing and repeated ones collapse")
    func blankLines() {
        let blocks = MarkdownNoteRenderer.blocks(from: "\n\nOne\n\n\n\nTwo\n\n")
        #expect(blocks == [
            .paragraph(AttributedString("One")), .spacer, .paragraph(AttributedString("Two"))
        ])
    }

    @Test("Windows line endings are tolerated")
    func windowsLineEndings() {
        #expect(MarkdownNoteRenderer.blocks(from: "# A\r\n- [ ] B\r\n") == [
            .heading(level: 1, text: AttributedString("A")),
            .checklist(line: 1, indent: 0, isChecked: false, text: AttributedString("B")),
        ])
    }

    // MARK: Inline and links

    @Test("Markdown links keep their text and destination, including deep-link schemes", arguments: [
        ("[Docs](https://example.com/a?b=1)", "Docs", "https://example.com/a?b=1"),
        ("[Add task](things:///add?title=Hi)", "Add task", "things:///add?title=Hi"),
        ("[Call](tel:+15555550123)", "Call", "tel:+15555550123"),
        ("[Mail](mailto:a@example.com)", "Mail", "mailto:a@example.com"),
        ("[Map](maps://?q=coffee)", "Map", "maps://?q=coffee"),
    ])
    func markdownLinks(markdown: String, text: String, destination: String) {
        let result = MarkdownNoteRenderer.inline(markdown)
        #expect(plain(result) == text)
        #expect(links(in: result) == [URL(string: destination)!])
    }

    @Test("Bare URLs are auto-linked", arguments: [
        ("See https://example.com/page for more", "https://example.com/page"),
        ("Visit www.example.com today", "http://www.example.com"),
        ("Write to someone@example.com", "mailto:someone@example.com"),
    ])
    func bareURLs(markdown: String, destination: String) {
        let result = MarkdownNoteRenderer.inline(markdown)
        #expect(plain(result) == markdown)
        #expect(links(in: result) == [URL(string: destination)!])
    }

    @Test("A Markdown link is not auto-linked a second time")
    func noDoubleLinking() {
        let result = MarkdownNoteRenderer.inline("[https://example.com](https://example.com/real)")
        #expect(links(in: result) == [URL(string: "https://example.com/real")!])
    }

    @Test("Auto-linking covers only the URL, not the text around it")
    func autolinkRange() {
        let result = MarkdownNoteRenderer.inline("Go to https://example.com now")
        let linked = result.runs.filter { $0.link != nil }
        #expect(linked.count == 1)
        #expect(plain(AttributedString(result[linked[0].range])) == "https://example.com")
    }

    @Test("Inline emphasis is parsed and its markers removed")
    func emphasis() {
        let result = MarkdownNoteRenderer.inline("Some **bold**, *italic* and `code`")
        #expect(plain(result) == "Some bold, italic and code")
    }

    @Test("Unclosed markup does not crash and keeps the text readable", arguments: [
        "**never closed", "[broken](", "`tick", "[](x)", "*",
    ])
    func malformedMarkup(markdown: String) {
        #expect(!plain(MarkdownNoteRenderer.inline(markdown)).isEmpty || markdown == "[](x)")
    }

    // MARK: Preview

    @Test("The one-line preview is the first line with its Markdown markers removed", arguments: [
        ("# Morning pages\nmore", "Morning pages"),
        ("\n\n**Bold** start", "Bold start"),
        ("- [ ] Pack the bag", "Pack the bag"),
        ("1. First step", "First step"),
        ("See [the guide](https://example.com)", "See the guide"),
        ("Plain note", "Plain note"),
        ("", ""),
    ])
    func previewText(markdown: String, expected: String) {
        #expect(MarkdownNoteRenderer.previewText(from: markdown) == expected)
    }

    @Test("A multi-line preview keeps the first N non-blank lines", arguments: [
        (1, "One"), (2, "One\nTwo"), (3, "One\nTwo\nThree"), (9, "One\nTwo\nThree"), (0, ""),
    ])
    func multiLinePreview(lines: Int, expected: String) {
        let note = "# One\n\n- Two\n- [ ] Three"
        #expect(MarkdownNoteRenderer.previewText(from: note, lines: lines) == expected)
    }

    // MARK: Checklist toggling

    @Test("Toggling flips the box on the chosen line and leaves the rest alone", arguments: [
        ("- [ ] Pack\n- [ ] Go", 0, "- [x] Pack\n- [ ] Go"),
        ("- [x] Pack\n- [ ] Go", 0, "- [ ] Pack\n- [ ] Go"),
        ("- [ ] Pack\n- [ ] Go", 1, "- [ ] Pack\n- [x] Go"),
        ("# Title\n\n  - [ ] Nested [link](https://e.com)", 2, "# Title\n\n  - [x] Nested [link](https://e.com)"),
        ("* [X] Star\nend", 0, "* [ ] Star\nend"),
    ])
    func toggling(markdown: String, line: Int, expected: String) {
        #expect(MarkdownNoteRenderer.togglingChecklist(in: markdown, line: line) == expected)
    }

    @Test("Toggling a line that isn't a checklist item changes nothing", arguments: [
        ("- Plain bullet", 0), ("Text [ ] not a box", 0), ("- [ ] Pack", 5), ("- [ ] Pack", -1),
    ])
    func togglingNonChecklist(markdown: String, line: Int) {
        #expect(MarkdownNoteRenderer.togglingChecklist(in: markdown, line: line) == markdown)
    }

    @Test("Toggling twice returns the original note")
    func togglingRoundTrip() {
        let note = "## Steps\n- [ ] One\n- [x] Two\ntrailing text"
        let once = MarkdownNoteRenderer.togglingChecklist(in: note, line: 1)
        #expect(once != note)
        #expect(MarkdownNoteRenderer.togglingChecklist(in: once, line: 1) == note)
    }
}
