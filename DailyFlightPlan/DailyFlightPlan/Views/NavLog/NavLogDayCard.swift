//
//  NavLogDayCard.swift
//  DailyFlightPlan
//
// One day of the Nav Log in the Cockpit's paper look: a shaded date band with a tally and an
// "Add item" button, then a band per day segment that has items, each followed by its rows.
import SwiftUI
import SwiftData

/// A day segment's items within one Nav Log day.
struct NavLogSegment: Identifiable {
    let section: DaySection?
    let items: [PlanItem]
    var id: String { section?.rawValue ?? "open" }

    /// Groups a day's items by segment, in day order with "Open" last. Items with a deadline fall
    /// into the segment containing that time. Empty segments are left out.
    static func group(_ items: [PlanItem]) -> [NavLogSegment] {
        var grouped: [DaySection?: [PlanItem]] = [:]
        for item in items {
            if let section = item.daySection {
                grouped[section, default: []].append(item)
            } else if let deadline = item.deadline, let section = DaySection.containing(deadline) {
                grouped[section, default: []].append(item)
            } else {
                grouped[nil, default: []].append(item)
            }
        }
        for key in grouped.keys {
            grouped[key]?.sort { a, b in
                switch (a.deadline, b.deadline) {
                case let (.some(da), .some(db)): return da < db
                case (.some, .none): return true
                case (.none, .some): return false
                case (.none, .none): return a.title < b.title
                }
            }
        }
        var result = DaySection.allCases.compactMap { section -> NavLogSegment? in
            guard let items = grouped[section], !items.isEmpty else { return nil }
            return NavLogSegment(section: section, items: items)
        }
        if let open = grouped[nil], !open.isEmpty {
            result.append(NavLogSegment(section: nil, items: open))
        }
        return result
    }
}

struct NavLogDayCard: View {
    let date: Date
    let items: [PlanItem]
    /// Today and future days can have items added; the past is a record.
    let canAdd: Bool
    let onAdd: (DaySection?) -> Void
    let onEdit: (PlanItem) -> Void

    private let calendar = Calendar.current

    private var isToday: Bool { calendar.isDateInToday(date) }

    var body: some View {
        let segments = NavLogSegment.group(items)
        VStack(alignment: .leading, spacing: 0) {
            header
            if segments.isEmpty {
                Text("Nothing planned")
                    .font(CockpitStyle.mono(.subheadline))
                    .foregroundStyle(CockpitStyle.muted)
                    .padding(16)
            } else {
                ForEach(segments) { segment in
                    segmentBand(segment.section)
                    ForEach(segment.items) { item in
                        NavLogItemRow(item: item) { onEdit(item) }
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(CockpitStyle.border.opacity(0.25)).frame(height: 1)
                            }
                    }
                }
            }
        }
        .cockpitCard(lineWidth: isToday ? 2.5 : 1.5)
    }

    // MARK: Header

    private var relativeLabel: String? {
        if isToday { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if calendar.isDateInTomorrow(date) { return "Tomorrow" }
        return nil
    }

    /// "4 complete / 1 canceled" for a past day, "1 complete / 9 open" for today onward.
    private var tally: String {
        let completed = items.filter { $0.status == .completed }.count
        let canceled = items.filter { $0.status == .canceled }.count
        let pending = items.filter { $0.status == .pending }.count
        var parts: [String] = []
        if completed > 0 || (pending == 0 && canceled == 0) { parts.append("\(completed) complete") }
        if pending > 0 { parts.append("\(pending) \(date < calendar.startOfDay(for: .now) ? "missed" : "open")") }
        if canceled > 0 { parts.append("\(canceled) canceled") }
        return parts.joined(separator: " / ")
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                if let relativeLabel {
                    Text(relativeLabel)
                        .font(CockpitStyle.mono(.caption, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.inkOnHighlighter)
                        .padding(.horizontal, 6)
                        .background(CockpitStyle.highlighter)
                }
                Text(date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated).year())
                    .font(CockpitStyle.mono(.title3, weight: .bold))
                    .cockpitUppercase()
                    .foregroundStyle(CockpitStyle.ink)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 8) {
                Text(tally)
                    .font(CockpitStyle.mono(.caption2))
                    .cockpitUppercase()
                    .foregroundStyle(CockpitStyle.muted)
                    .multilineTextAlignment(.trailing)
                if canAdd {
                    Button { onAdd(nil) } label: {
                        Label("Add item", systemImage: "plus")
                            .font(CockpitStyle.mono(.caption, weight: .bold))
                            .cockpitUppercase()
                            .foregroundStyle(CockpitStyle.inkOnHighlighter)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 44)
                            .background(CockpitStyle.highlighter)
                            .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CockpitStyle.routeBlue.opacity(0.18))
        .overlay(alignment: .bottom) { Rectangle().fill(CockpitStyle.border).frame(height: 1.5) }
        .accessibilityElement(children: .contain)
    }

    // MARK: Segment band

    private func segmentBand(_ section: DaySection?) -> some View {
        let isNow = isToday && section != nil && section == DaySection.containing(.now)
        return HStack(spacing: 8) {
            Text(section?.displayName ?? "Open")
                .font(CockpitStyle.mono(.subheadline, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.ink)
            if isNow {
                Text("Now")
                    .font(CockpitStyle.mono(.caption2, weight: .bold))
                    .cockpitUppercase()
                    .foregroundStyle(CockpitStyle.inkOnHighlighter)
                    .padding(.horizontal, 4)
                    .background(CockpitStyle.highlighter)
                    .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1))
            }
            Spacer(minLength: 0)
            if let section {
                Text(section.timeRangeLabel)
                    .font(CockpitStyle.mono(.caption))
                    .cockpitUppercase()
                    .foregroundStyle(CockpitStyle.muted)
            }
            if canAdd {
                Button { onAdd(section) } label: {
                    Image(systemName: "plus")
                        .font(.caption.bold())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(CockpitStyle.ink)
                .accessibilityLabel("Add item to \(section?.displayName ?? "Open")")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, canAdd ? 4 : 16)
        .frame(minHeight: 44)
        .background(CockpitStyle.border.opacity(0.12))
        .overlay(alignment: .bottom) { Rectangle().fill(CockpitStyle.border.opacity(0.5)).frame(height: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Row

struct NavLogItemRow: View {

    let item: PlanItem
    var showDate: Bool = false
    let onEdit: () -> Void

    @Environment(\.modelContext) private var modelContext

    private var statusLabel: String {
        switch item.status {
        case .completed: "Completed"
        case .canceled: "Canceled"
        case .pending: "Upcoming"
        }
    }

    private var contextNames: String {
        (item.categories ?? []).map(\.name).sorted().joined(separator: ", ")
    }

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let deadline = item.deadline {
                    Text(deadline, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute())
                } else {
                    Text("—")
                }
            }
            .font(CockpitStyle.mono(.caption, weight: .semibold))
            .foregroundStyle(CockpitStyle.muted)
            .frame(width: 44, alignment: .leading)

            Button {
                guard item.status != .canceled else { return }
                withAnimation(.spring(duration: 0.2)) {
                    item.status = item.status == .completed ? .pending : .completed
                    try? modelContext.save()
                }
            } label: {
                NavLogGlyph(status: item.status)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.status == .completed ? "Mark \(item.title) as not complete" : "Complete \(item.title)")
            .accessibilityValue(statusLabel)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(CockpitStyle.mono(.subheadline, weight: .bold))
                    .cockpitUppercase()
                    .strikethrough(item.status != .pending, color: CockpitStyle.muted)
                    .foregroundStyle(
                        item.isFlagged ? CockpitStyle.inkOnHighlighter
                            : (item.status == .pending ? CockpitStyle.ink : CockpitStyle.muted)
                    )
                    .padding(.horizontal, item.isFlagged ? 3 : 0)
                    .background(item.isFlagged ? CockpitStyle.highlighter.opacity(0.8) : Color.clear)
                    .lineLimit(2)
                subtitle
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if item.isRecurring {
                Image(systemName: "wrench")
                    .font(.caption)
                    .foregroundStyle(CockpitStyle.muted)
                    .accessibilityLabel("Routine")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 14)
        .padding(.vertical, 4)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .onTapGesture { onEdit() }
        .contextMenu {
            Button { onEdit() } label: { Label("Edit", systemImage: "pencil") }
            Divider()
            Button(role: .destructive) {
                item.status = .canceled
                try? modelContext.save()
            } label: { Label("Cancel", systemImage: "xmark.circle") }
        }
    }

    @ViewBuilder
    private var subtitle: some View {
        let hasText = showDate || !contextNames.isEmpty || !item.notes.isEmpty
        if hasText {
            HStack(spacing: 6) {
                if showDate {
                    Text(item.date, format: .dateTime.month(.abbreviated).day().year())
                        .cockpitUppercase()
                }
                if !contextNames.isEmpty {
                    Text(contextNames)
                }
                if !item.notes.isEmpty {
                    Image(systemName: "note.text")
                    Text(item.notes).lineLimit(1)
                }
            }
            .font(CockpitStyle.mono(.caption))
            .foregroundStyle(CockpitStyle.muted)
        }
    }
}

#if DEBUG

#Preview("Day cards") {
    let items = CockpitPreviewData.items()
    ScrollView {
        VStack(spacing: 20) {
            NavLogDayCard(date: .now, items: items, canAdd: true, onAdd: { _ in }, onEdit: { _ in })
            NavLogDayCard(
                date: Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now,
                items: items, canAdd: false, onAdd: { _ in }, onEdit: { _ in }
            )
            NavLogDayCard(
                date: Calendar.current.date(byAdding: .day, value: 2, to: .now) ?? .now,
                items: [], canAdd: true, onAdd: { _ in }, onEdit: { _ in }
            )
        }
        .padding()
    }
    .background(CockpitStyle.background)
}

#endif
