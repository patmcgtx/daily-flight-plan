//
//  ImportDraftPill.swift
//  DailyFlightPlan
//
// The sort board's counterpart of `CockpitPill`: the same bordered pill, but over an unsaved
// `ImportDraft`. (`CockpitPill` takes a stored `PlanItem` and writes to the model context, so it
// can't be reused for drafts.)
import SwiftUI
import SwiftData

struct ImportDraftPill: View {
    let draft: ImportDraft
    let onEdit: () -> Void
    var onMove: ((DaySection?) -> Void)? = nil
    var onToggleFlag: (() -> Void)? = nil
    var onDiscard: (() -> Void)? = nil
    /// Adds "Remove from <context>" to the menu; used by the Contexts board's cards.
    var removeFromContext: (name: String, action: () -> Void)? = nil
    /// Set in select mode: the pill shows a checkbox and a tap toggles it instead of editing.
    var selection: (isSelected: Bool, toggle: () -> Void)? = nil

    var body: some View {
        HStack(spacing: 5) {
            if let selection {
                Image(systemName: selection.isSelected ? "checkmark.square.fill" : "square")
                    .font(.subheadline)
                    .foregroundStyle(CockpitStyle.ink)
            }
            if let deadline = draft.deadline {
                Text(deadline, format: .dateTime.hour().minute())
                    .font(CockpitStyle.mono(.caption2))
                    .foregroundStyle(CockpitStyle.muted)
            }

            // Same flag treatment as the Cockpit: a highlighter swipe behind the title.
            Text(draft.title)
                .font(CockpitStyle.mono(.subheadline, weight: .semibold))
                .cockpitUppercase()
                .lineLimit(1)
                .foregroundStyle(draft.isFlagged ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                .padding(.horizontal, draft.isFlagged ? 3 : 0)
                .background(draft.isFlagged ? CockpitStyle.highlighter.opacity(0.8) : Color.clear)

            if !draft.notes.isEmpty {
                Image(systemName: "note.text")
                    .font(.caption2)
                    .foregroundStyle(CockpitStyle.muted)
                    .accessibilityLabel("Has a note")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(minHeight: 44)
        .background {
            Rectangle().fill(selection?.isSelected == true ? CockpitStyle.highlighter.opacity(0.35) : Color.clear)
            Rectangle().stroke(CockpitStyle.border, lineWidth: selection?.isSelected == true ? 2 : 1)
        }
        .contentShape(Rectangle())
        .onTapGesture { if let selection { selection.toggle() } else { onEdit() } }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selection?.isSelected == true ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(selection == nil ? "Edit" : "Toggle selection")
        .contextMenu {
            Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
            if let onToggleFlag {
                Button(action: onToggleFlag) {
                    Label(draft.isFlagged ? "Remove Flag" : "Flag Item",
                          systemImage: draft.isFlagged ? "flag.slash" : "flag")
                }
            }
            // The accessible alternative to dragging between segments.
            if let onMove {
                Menu {
                    Button("Open") { onMove(nil) }
                    ForEach(DaySection.allCases) { section in
                        Button(section.displayName) { onMove(section) }
                    }
                } label: { Label("Move to", systemImage: "arrow.right.circle") }
            }
            if let removeFromContext {
                Button(action: removeFromContext.action) {
                    Label("Remove from \(removeFromContext.name)", systemImage: "tag.slash")
                }
            }
            if let onDiscard {
                Divider()
                Button(role: .destructive, action: onDiscard) {
                    Label("Discard", systemImage: "trash")
                }
            }
        }
    }
}

// MARK: - Card chrome

/// A Cockpit-style card for the sort board: a blue-banded header (title, optional subtitle, and a
/// chevron) with the content below. Tapping the header collapses the card. Optionally a drop
/// target that lights up with the highlighter border, even while collapsed.
struct ImportBoardCard<Content: View, Accessory: View>: View {
    let title: String
    var subtitle: String = ""
    var isCollapsible = true
    var onDrop: ((String) -> Bool)? = nil
    @ViewBuilder let accessory: () -> Accessory
    @ViewBuilder let content: () -> Content

    @State private var isDropTargeted = false
    @State private var isExpanded = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                if isCollapsible {
                    Button {
                        withAnimation(.spring(duration: 0.3)) { isExpanded.toggle() }
                    } label: {
                        titleBlock
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(isExpanded ? "Collapse" : "Expand")
                } else {
                    titleBlock
                }
                accessory()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            // Same blue band as the Nav Log day header and Maintenance segment headers.
            .background(CockpitStyle.routeBlue.opacity(0.18))

            if isExpanded || !isCollapsible {
                Rectangle().fill(CockpitStyle.border).frame(height: 1)
                content()
            }
        }
        .cockpitCard(
            borderColor: isDropTargeted ? CockpitStyle.highlighter : CockpitStyle.border,
            lineWidth: isDropTargeted ? 3 : 1.5
        )
        .dropDestination(for: String.self) { dropped, _ in
            guard let first = dropped.first, let onDrop else { return false }
            return onDrop(first)
        } isTargeted: { isDropTargeted = $0 }
        .animation(.easeInOut(duration: 0.15), value: isDropTargeted)
    }
}

extension ImportBoardCard {
    private var titleBlock: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(CockpitStyle.mono(.title3, weight: .bold))
                    .cockpitUppercase()
                    .foregroundStyle(CockpitStyle.ink.opacity(0.85))
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(CockpitStyle.mono(.caption))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.muted)
                }
            }
            Spacer(minLength: 0)
            if isCollapsible {
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.caption.bold())
                    .foregroundStyle(CockpitStyle.muted)
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

extension ImportBoardCard where Accessory == EmptyView {
    init(
        title: String, subtitle: String = "", isCollapsible: Bool = true,
        onDrop: ((String) -> Bool)? = nil, @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            title: title, subtitle: subtitle, isCollapsible: isCollapsible, onDrop: onDrop,
            accessory: { EmptyView() }, content: content
        )
    }
}

/// "Nothing here" placeholder inside an empty card.
struct ImportEmptyNote: View {
    let text: String
    var body: some View {
        Text(text)
            .font(CockpitStyle.mono(.subheadline))
            .foregroundStyle(CockpitStyle.muted)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
    }
}
