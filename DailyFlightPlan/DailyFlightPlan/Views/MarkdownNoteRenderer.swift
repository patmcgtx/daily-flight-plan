//
//  MarkdownNoteRenderer.swift
//  DailyFlightPlan
//
import Foundation

/// Turns an item's Markdown notes into view-ready blocks. Plain data in, plain data out (no
/// SwiftUI, no SwiftData) so it is unit-testable.
///
/// Supported subset: `#`–`###` headings, `-`/`*` bullets, `1.` numbered lists, `- [ ]` /
/// `- [x]` checklists, one level of indentation, and inline bold / italic / code / links. Bare
/// URLs are auto-linked. Anything else is shown as a plain paragraph, so ordinary plain-text
/// notes pass through untouched.
enum MarkdownNoteRenderer {

    enum Block: Equatable {
        case heading(level: Int, text: AttributedString)
        case paragraph(AttributedString)
        case bullet(indent: Int, text: AttributedString)
        case numbered(indent: Int, number: Int, text: AttributedString)
        /// `line` is the zero-based line in the note source, used to toggle the box.
        case checklist(line: Int, indent: Int, isChecked: Bool, text: AttributedString)
        case spacer
    }

    // MARK: Blocks

    static func blocks(from markdown: String) -> [Block] {
        var blocks: [Block] = []
        for (index, rawLine) in lines(of: markdown).enumerated() {
            let line = rawLine.trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
            blocks.append(block(for: line, lineIndex: index))
        }
        // Blank lines only separate blocks; drop leading and trailing ones and collapse runs.
        var result: [Block] = []
        for block in blocks {
            if block == .spacer, result.isEmpty || result.last == .spacer { continue }
            result.append(block)
        }
        if result.last == .spacer { result.removeLast() }
        return result
    }

    private static func lines(of markdown: String) -> [String] {
        markdown.components(separatedBy: "\n")
    }

    private static func block(for line: String, lineIndex: Int) -> Block {
        let content = line.drop(while: { $0 == " " || $0 == "\t" })
        let leading = line.count - content.count
        let indent = leading >= 2 || line.hasPrefix("\t") ? 1 : 0

        if content.allSatisfy(\.isWhitespace) { return .spacer }

        // Headings: only at the start of the line, one to three #'s then a space.
        if leading == 0, let level = headingLevel(of: content) {
            let text = content.dropFirst(level + 1)
            return .heading(level: level, text: inline(String(text)))
        }

        if let marker = bulletMarkerLength(of: content) {
            let rest = content.dropFirst(marker)
            if let (isChecked, text) = checklistItem(in: rest) {
                return .checklist(line: lineIndex, indent: indent, isChecked: isChecked, text: inline(text))
            }
            return .bullet(indent: indent, text: inline(String(rest)))
        }

        if let (number, text) = numberedItem(in: content) {
            return .numbered(indent: indent, number: number, text: inline(text))
        }

        // Plain text passes through untouched, so keep the line's original leading whitespace.
        return .paragraph(inline(line))
    }

    /// 1...3 when the line starts with that many `#` followed by a space.
    private static func headingLevel(of content: Substring) -> Int? {
        let hashes = content.prefix(while: { $0 == "#" }).count
        guard (1...3).contains(hashes), content.dropFirst(hashes).first == " " else { return nil }
        return hashes
    }

    /// Length of a leading `- ` or `* ` marker (2), or nil.
    private static func bulletMarkerLength(of content: Substring) -> Int? {
        content.hasPrefix("- ") || content.hasPrefix("* ") ? 2 : nil
    }

    /// Matches `[ ]` / `[x]` / `[X]` at the start of `rest`, followed by a space or the end.
    private static func checklistItem(in rest: Substring) -> (Bool, String)? {
        guard rest.count >= 3, rest.first == "[" else { return nil }
        let mark = rest[rest.index(rest.startIndex, offsetBy: 1)]
        let close = rest[rest.index(rest.startIndex, offsetBy: 2)]
        guard close == "]", mark == " " || mark == "x" || mark == "X" else { return nil }
        let after = rest.dropFirst(3)
        guard after.isEmpty || after.first == " " else { return nil }
        return (mark != " ", String(after.drop(while: { $0 == " " })))
    }

    /// Matches `12. text`.
    private static func numberedItem(in content: Substring) -> (Int, String)? {
        let digits = content.prefix(while: \.isNumber)
        guard !digits.isEmpty, digits.count <= 4, let number = Int(digits) else { return nil }
        let rest = content.dropFirst(digits.count)
        guard rest.hasPrefix(". ") else { return nil }
        return (number, String(rest.dropFirst(2)))
    }

    // MARK: Preview

    /// The first `lines` lines of the note as plain text with their Markdown markers removed, for
    /// previews on rows and in the item form (`# Morning pages` → `Morning pages`). Blank lines
    /// are skipped. Empty for an empty note.
    static func previewText(from markdown: String, lines: Int = 1) -> String {
        blocks(from: markdown)
            .compactMap { block -> String? in
                switch block {
                case .heading(_, let text), .paragraph(let text), .bullet(_, let text),
                     .numbered(_, _, let text), .checklist(_, _, _, let text):
                    String(text.characters)
                case .spacer:
                    nil
                }
            }
            .prefix(max(lines, 0))
            .joined(separator: "\n")
    }

    // MARK: Checklist toggling

    /// Returns `markdown` with the checklist box on `line` flipped, or `markdown` unchanged if
    /// that line isn't a checklist item.
    static func togglingChecklist(in markdown: String, line lineIndex: Int) -> String {
        var allLines = lines(of: markdown)
        guard allLines.indices.contains(lineIndex) else { return markdown }
        let line = allLines[lineIndex]

        let content = line.drop(while: { $0 == " " || $0 == "\t" })
        guard let marker = bulletMarkerLength(of: content),
              let (isChecked, _) = checklistItem(in: content.dropFirst(marker))
        else { return markdown }

        // `content` shares `line`'s storage, so its indices are valid in `line`; the box's
        // mark character sits just after "- [".
        let markIndex = content.index(content.startIndex, offsetBy: marker + 1)
        allLines[lineIndex] = line.replacingCharacters(
            in: markIndex...markIndex, with: isChecked ? " " : "x"
        )
        return allLines.joined(separator: "\n")
    }

    // MARK: Inline

    /// Inline Markdown (bold, italic, code, `[text](url)`) plus auto-linked bare URLs. Falls back
    /// to the plain text if the Markdown can't be parsed.
    static func inline(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        var attributed = (try? AttributedString(markdown: text, options: options))
            ?? AttributedString(text)
        autolink(&attributed)
        return attributed
    }

    /// Links bare URLs, `www.` hosts and email addresses in runs that aren't already links.
    private static func autolink(_ attributed: inout AttributedString) {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        else { return }

        var links: [(Range<AttributedString.Index>, URL)] = []
        for run in attributed.runs where run.link == nil {
            let runText = String(attributed[run.range].characters)
            let whole = NSRange(runText.startIndex..., in: runText)
            for match in detector.matches(in: runText, range: whole) {
                guard let url = match.url, let range = Range(match.range, in: runText) else { continue }
                let start = runText.distance(from: runText.startIndex, to: range.lowerBound)
                let length = runText.distance(from: range.lowerBound, to: range.upperBound)
                let lower = attributed.index(run.range.lowerBound, offsetByCharacters: start)
                let upper = attributed.index(lower, offsetByCharacters: length)
                links.append((lower..<upper, url))
            }
        }
        for (range, url) in links {
            attributed[range].link = url
        }
    }
}
