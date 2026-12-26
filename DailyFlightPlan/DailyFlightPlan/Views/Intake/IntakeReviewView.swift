//
//  IntakeReviewView.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData
import Flow

/// The shared Intake Review list in the Cockpit's paper look: candidates grouped under day
/// segments, with per-row title, note, flag, contexts and routine controls plus bulk actions.
/// Knows nothing about where the candidates came from.
struct IntakeReviewView: View {

    @Bindable var review: IntakeReviewViewModel
    let date: Date
    let onBack: () -> Void

    @Query(sort: \PlanCategory.name) private var allCategories: [PlanCategory]
    @Query private var existingItems: [PlanItem]

    /// Open first, then the six segments in day order.
    private var groups: [DaySection?] { [nil] + DaySection.allCases.map { Optional($0) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                bulkBar
                ForEach(groups, id: \.self) { section in
                    let ids = review.candidates.filter { $0.section == section }.map(\.id)
                    if !ids.isEmpty {
                        segmentCard(section, ids: ids)
                    }
                }
                Button("← Back to text", action: onBack)
                    .font(CockpitStyle.mono(.footnote, weight: .semibold))
                    .foregroundStyle(CockpitStyle.routeBlue)
            }
            .padding()
        }
        .background { CockpitStyle.background.ignoresSafeArea() }
        .tint(CockpitStyle.ink)
        .onAppear { review.refreshDuplicates(existing: existingItems, near: date) }
        .animation(.easeInOut(duration: 0.2), value: review.candidates.map(\.id))
    }

    // MARK: Header + bulk actions

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Intake review")
                .font(CockpitStyle.mono(.caption, weight: .semibold))
                .cockpitUppercase()
                .tracking(1.5)
                .foregroundStyle(CockpitStyle.muted)
            Text(date.formatted(.dateTime.weekday(.wide).month().day()))
                .font(CockpitStyle.mono(.title2, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.ink)
            let count = review.candidates.count
            Text(String(format: "%02d ITEM%@ TO FILE", count, count == 1 ? "" : "S"))
                .font(CockpitStyle.mono(.caption, weight: .semibold))
                .foregroundStyle(CockpitStyle.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .cockpitCard()
    }

    private var bulkBar: some View {
        let scope = review.selection.isEmpty ? "ALL" : "\(review.selection.count) SELECTED"
        return VStack(alignment: .leading, spacing: 8) {
            Text("Set for \(scope)")
                .font(CockpitStyle.mono(.caption, weight: .bold))
                .tracking(1)
                .foregroundStyle(CockpitStyle.muted)
            HFlow(itemSpacing: 8, rowSpacing: 8) {
                Menu {
                    Button("Open") { review.setSection(nil) }
                    ForEach(DaySection.allCases) { section in
                        Button(section.displayName) { review.setSection(section) }
                    }
                } label: { stampLabel("Segment", systemImage: "chevron.up.chevron.down") }
                Button { review.setFlagged(true) } label: { stampLabel("Flag", systemImage: "flag") }
                Button { review.setFlagged(false) } label: { stampLabel("Unflag", systemImage: "flag.slash") }
                if !allCategories.isEmpty {
                    Menu {
                        ForEach(allCategories) { category in
                            Button(category.name) { review.addCategory(category) }
                        }
                    } label: { stampLabel("Context", systemImage: "plus") }
                }
                Button {
                    review.isSelecting.toggle()
                    if !review.isSelecting { review.selection = [] }
                } label: {
                    stampLabel(review.isSelecting ? "Done selecting" : "Select", systemImage: "checkmark.circle",
                               highlighted: review.isSelecting)
                }
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stampLabel(_ text: String, systemImage: String, highlighted: Bool = false) -> some View {
        Label(text, systemImage: systemImage)
            .font(CockpitStyle.mono(.footnote, weight: .bold))
            .foregroundStyle(highlighted ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(highlighted ? CockpitStyle.highlighter : CockpitStyle.surface)
            .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1))
            .contentShape(Rectangle())
    }

    // MARK: Segment card

    private func segmentCard(_ section: DaySection?, ids: [UUID]) -> some View {
        SegmentDropCard(section: section, onDrop: { idString in
            guard let id = UUID(uuidString: idString) else { return false }
            review.setSection(section, for: [id])
            return true
        }) {
            ForEach(ids, id: \.self) { id in
                if let index = review.candidates.firstIndex(where: { $0.id == id }) {
                    IntakeCandidateRow(
                        candidate: $review.candidates[index],
                        isSelecting: review.isSelecting,
                        isSelected: review.selection.contains(id),
                        allCategories: allCategories,
                        onToggleSelected: { review.toggleSelected(id) },
                        onDelete: { review.delete(id) }
                    )
                }
            }
        }
    }
}

#if DEBUG

/// Sample candidates: open, flagged, noted, routine, and a possible duplicate.
private struct IntakeReviewPreview: View {
    @State private var review: IntakeReviewViewModel = {
        let model = IntakeReviewViewModel()
        model.candidates = [
            IntakeCandidate(title: "Call the dentist", section: nil),
            IntakeCandidate(title: "Take vitamins", section: .firstThing, isRecurring: true,
                            weekdays: [.monday, .tuesday, .wednesday, .thursday, .friday]),
            IntakeCandidate(title: "Send the quarterly report", section: .morning,
                            notes: "Attach the revised numbers", isFlagged: true),
            IntakeCandidate(title: "Buy groceries", section: .evening,
                            possibleDuplicate: DuplicateMatch(title: "Buy groceries", date: .now, section: .evening)),
        ]
        return model
    }()

    var body: some View {
        NavigationStack {
            IntakeReviewView(review: review, date: .now, onBack: {})
                .navigationTitle("Review Items")
                .inlineNavigationTitle()
        }
    }
}

#Preview("Review") {
    IntakeReviewPreview().modelContainer(try! ModelContainer.inMemorySampleContainer())
}

#Preview("Review (dark)") {
    IntakeReviewPreview()
        .modelContainer(try! ModelContainer.inMemorySampleContainer())
        .preferredColorScheme(.dark)
}

#endif

// MARK: - Segment drop card

/// One segment's card: a blue band header (same as Maintenance / Nav Log) and a drop target for
/// rows dragged from another segment.
private struct SegmentDropCard<Content: View>: View {
    let section: DaySection?
    let onDrop: (String) -> Bool
    @ViewBuilder let content: () -> Content
    @State private var isTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(section?.displayName ?? "Open")
                    .font(CockpitStyle.mono(.subheadline, weight: .bold))
                    .cockpitUppercase()
                    .foregroundStyle(CockpitStyle.ink)
                Text(section?.timeRangeLabel ?? "Any time")
                    .font(CockpitStyle.mono(.caption))
                    .foregroundStyle(CockpitStyle.muted)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(CockpitStyle.routeBlue.opacity(0.18))
            .overlay(alignment: .bottom) { Rectangle().fill(CockpitStyle.border.opacity(0.5)).frame(height: 1) }
            .accessibilityAddTraits(.isHeader)
            content()
        }
        .background(isTargeted ? CockpitStyle.highlighter.opacity(0.3) : Color.clear)
        .cockpitCard()
        .dropDestination(for: String.self) { dropped, _ in
            guard let first = dropped.first else { return false }
            return onDrop(first)
        } isTargeted: { isTargeted = $0 }
    }
}

// MARK: - Row

private struct IntakeCandidateRow: View {
    @Binding var candidate: IntakeCandidate
    let isSelecting: Bool
    let isSelected: Bool
    let allCategories: [PlanCategory]
    let onToggleSelected: () -> Void
    let onDelete: () -> Void

    @State private var isNoteExpanded = false
    @FocusState private var isNoteFocused: Bool

    private static let allWeekdays: [(Locale.Weekday, String)] = [
        (.sunday, "Su"), (.monday, "M"), (.tuesday, "T"),
        (.wednesday, "W"), (.thursday, "Th"), (.friday, "F"), (.saturday, "Sa")
    ]

    private var unassigned: [PlanCategory] {
        allCategories.filter { cat in !candidate.categories.contains { $0 === cat } }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if isSelecting {
                Button(action: onToggleSelected) {
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .font(.title3)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isSelected ? "Deselect" : "Select")
            }

            VStack(alignment: .leading, spacing: 8) {
                if let dup = candidate.possibleDuplicate {
                    Text("POSSIBLE DUPLICATE · \(dup.date.formatted(.dateTime.weekday(.abbreviated).day())) \(dup.section?.displayName ?? "Open")")
                        .font(CockpitStyle.mono(.caption2, weight: .bold))
                        .foregroundStyle(CockpitStyle.inkOnHighlighter)
                        .padding(.horizontal, 4)
                        .background(CockpitStyle.highlighter)
                }

                HStack(alignment: .top, spacing: 6) {
                    TextField("Title", text: $candidate.title, axis: .vertical)
                        .font(CockpitStyle.mono(.subheadline, weight: .semibold))
                        .foregroundStyle(CockpitStyle.ink)
                    Button { candidate.isFlagged.toggle() } label: {
                        Image(systemName: candidate.isFlagged ? "flag.fill" : "flag")
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(candidate.isFlagged ? "Unflag" : "Flag")
                    Button(action: onDelete) {
                        Image(systemName: "xmark").frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(CockpitStyle.muted)
                    .accessibilityLabel("Remove \(candidate.title)")
                }

                HFlow(itemSpacing: 6, rowSpacing: 6) {
                    segmentMenu
                    routineToggle
                    Button {
                        isNoteExpanded.toggle()
                        // Focus on open so the user can type straight away.
                        isNoteFocused = isNoteExpanded
                    } label: {
                        chip(candidate.notes.isEmpty ? "Add note" : "Note", systemImage: "note.text")
                    }
                    .buttonStyle(.plain)
                    ForEach(candidate.categories) { category in
                        Button { candidate.categories.removeAll { $0 === category } } label: {
                            chip(category.name, systemImage: "xmark", highlighted: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove \(category.name)")
                    }
                    if !unassigned.isEmpty {
                        Menu {
                            ForEach(unassigned) { category in
                                Button(category.name) { candidate.categories.append(category) }
                            }
                        } label: { chip("Context", systemImage: "plus") }
                    }
                }

                if isNoteExpanded || !candidate.notes.isEmpty {
                    TextField("Note", text: $candidate.notes, axis: .vertical)
                        .font(CockpitStyle.mono(.caption))
                        .foregroundStyle(CockpitStyle.ink)
                        .lineLimit(1...4)
                        .focused($isNoteFocused)
                        .padding(8)
                        .overlay(Rectangle().stroke(CockpitStyle.muted.opacity(0.6), lineWidth: 1))
                }

                if candidate.isRecurring { weekdayStamps }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(candidate.isFlagged ? CockpitStyle.highlighter.opacity(0.12) : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(CockpitStyle.border.opacity(0.25)).frame(height: 1) }
        .draggable(candidate.id.uuidString)
        .animation(.easeInOut(duration: 0.2), value: candidate.isRecurring)
    }

    private var segmentMenu: some View {
        Menu {
            Button("Open") { candidate.section = nil }
            ForEach(DaySection.allCases) { section in
                Button(section.displayName) { candidate.section = section }
            }
        } label: {
            chip(candidate.section?.displayName ?? "Open", systemImage: "chevron.up.chevron.down")
        }
    }

    private var routineToggle: some View {
        Button {
            candidate.isRecurring.toggle()
            if candidate.isRecurring && candidate.weekdays.isEmpty {
                candidate.weekdays = Self.allWeekdays.map(\.0)
            }
        } label: {
            chip(candidate.isRecurring ? weekdayLabel : "Routine", systemImage: "wrench",
                 highlighted: candidate.isRecurring)
        }
        .buttonStyle(.plain)
    }

    private var weekdayStamps: some View {
        HStack(spacing: 4) {
            ForEach(Self.allWeekdays, id: \.0) { weekday, label in
                let isOn = candidate.weekdays.contains(weekday)
                Button {
                    if isOn { candidate.weekdays.removeAll { $0 == weekday } } else { candidate.weekdays.append(weekday) }
                } label: {
                    Text(label)
                        .font(CockpitStyle.mono(.caption, weight: .semibold))
                        .foregroundStyle(isOn ? CockpitStyle.inkOnHighlighter : CockpitStyle.muted)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(isOn ? CockpitStyle.highlighter : Color.clear)
                        .overlay(Rectangle().stroke(isOn ? CockpitStyle.border : CockpitStyle.muted.opacity(0.6), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .frame(maxWidth: 320)
    }

    private func chip(_ text: String, systemImage: String, highlighted: Bool = false) -> some View {
        Label(text, systemImage: systemImage)
            .font(CockpitStyle.mono(.caption, weight: .semibold))
            .foregroundStyle(highlighted ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
            .padding(.horizontal, 8)
            .frame(minHeight: 32)
            .background(highlighted ? CockpitStyle.highlighter : Color.clear)
            .overlay(Rectangle().stroke(highlighted ? CockpitStyle.border : CockpitStyle.muted.opacity(0.6), lineWidth: 1))
            .contentShape(Rectangle())
    }

    private var weekdayLabel: String {
        let days = candidate.weekdays
        if days.count == 7 { return "Every day" }
        if days.count == 5 && !days.contains(.saturday) && !days.contains(.sunday) { return "Weekdays" }
        if days.count == 2 && days.contains(.saturday) && days.contains(.sunday) { return "Weekends" }
        if days.isEmpty { return "No days" }
        return "\(days.count)×/wk"
    }
}
