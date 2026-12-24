//
//  CockpitFlightStatusCard.swift
//  DailyFlightPlan
//
// The Cockpit's masthead: the Flight Status card (progress box, flight name, destination, route)
// and the briefing strip beneath it.
import SwiftUI
import SwiftData

extension Day {
    /// The newest stored `Day` for `date` among `days`. Fine for display, but may lag a render
    /// behind a just-inserted row, so writes go through `CockpitFlightStatusCard.dayForEditing`.
    static func newest(for date: Date, in days: [Day]) -> Day? {
        let key = normalized(date)
        return days.filter { normalized($0.date) == key }.max { $0.modifiedAt < $1.modifiedAt }
    }
}

struct CockpitFlightStatusCard: View {
    let viewModel: DayViewModel
    /// The day's items, ignoring search and filters (canceled excluded).
    let items: [PlanItem]
    let date: Date

    /// Custom flight names and intentions. Rows are created lazily on first edit.
    @Query private var days: [Day]

    @AppStorage(AppStorageKeys.uppercaseText.rawValue)
    private var uppercaseText: Bool = true

    @Environment(\.modelContext) private var modelContext
    @FocusState private var isDestinationFocused: Bool

    var body: some View {
        let completed = items.filter { $0.status == .completed }.count
        let total = items.count
        let pct = total > 0 ? Double(completed) / Double(total) : 0
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 16) {
                progressBox(completed: completed, total: total, pct: pct)
                VStack(alignment: .leading, spacing: 4) {
                    flightNameField
                    destinationField
                    if !viewModel.isPastDay, let nextUp = nextUpTime {
                        Text("Next up at \(nextUp)")
                            .font(CockpitStyle.mono(.caption))
                            .foregroundStyle(CockpitStyle.muted)
                    }
                }
                Spacer()
            }
            .padding(14)

            if !viewModel.isPastDay {
                Rectangle().fill(CockpitStyle.border.opacity(0.4)).frame(height: 1)

                routeIntentionsLine
                    .padding(14)
            }
        }
        .background(CockpitStyle.surface)
        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
        .background {
            Rectangle().fill(CockpitStyle.shadow).offset(x: 3, y: 4)
        }
    }

    // MARK: - Day details (flight name + intention)

    private var existingDay: Day? { Day.newest(for: date, in: days) }

    /// The `Day` to write to, created on first use. Fetches from the context rather than `days`
    /// so rapid consecutive edits can't insert a duplicate row.
    private func dayForEditing() -> Day {
        if let existing = fetchedDay() { return existing }
        let day = Day(date: date)
        modelContext.insert(day)
        return day
    }

    /// The newest stored `Day`, fetched straight from the context.
    private func fetchedDay() -> Day? {
        let start = Day.normalized(date)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        let descriptor = FetchDescriptor<Day>(
            predicate: #Predicate { $0.date >= start && $0.date < end },
            sortBy: [SortDescriptor(\.modifiedAt, order: .reverse)]
        )
        return (try? modelContext.fetch(descriptor))?.first
    }

    /// Stores `text` as the flight name. Blank text, or text equal to the default number, is
    /// stored as "" so the name keeps tracking the default; a row left with nothing customized
    /// is deleted rather than synced as an empty record.
    private func commitFlightName(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let isDefault = trimmed.isEmpty || trimmed == Day.defaultFlightNumber(for: date)
        guard !isDefault else {
            guard let day = existingDay ?? fetchedDay() else { return }
            day.setFlightName("")
            if day.isBlank { modelContext.delete(day) }
            return
        }
        dayForEditing().setFlightName(text)
    }

    /// The flight name caption, editable inline. It shows the default "<WEEKDAY> YYYYMMDD" number as
    /// real text, so the user can tweak it (e.g. append a suffix) rather than retype the date.
    private var flightNameField: some View {
        FlightNameField(
            caption: viewModel.isPastDay ? "Flight Report" : "Flight",
            displayed: existingDay?.displayFlightNumber ?? Day.defaultFlightNumber(for: date),
            defaultNumber: Day.defaultFlightNumber(for: date),
            commit: { commitFlightName($0) }
        )
        // A fresh field (and draft) per day.
        .id(Day.normalized(date))
    }

    /// "DESTINATION" label with a short, multi-line-capable note on what the day is for, shown
    /// beside the progress box.
    private var destinationField: some View {
        let intention = Binding(
            get: { existingDay?.intention ?? "" },
            set: { text in
                // A vertical-axis field inserts a newline on Return; treat Return as "Done"
                // instead — dismiss the keyboard and keep the text to a single paragraph.
                if text.contains("\n") {
                    isDestinationFocused = false
                    dayForEditing().setIntention(
                        text.replacingOccurrences(of: "\n", with: "")
                    )
                } else {
                    dayForEditing().setIntention(text)
                }
            }
        )
        return VStack(alignment: .leading, spacing: 2) {
            // A past day is a static report, so its note goes without the label.
            if !viewModel.isPastDay {
                Text("Destination")
                    .font(CockpitStyle.mono(.caption2, weight: .bold))
                    .cockpitUppercase()
                    .foregroundStyle(CockpitStyle.muted)
            }
            // The placeholder is a separate Text rather than the field's `prompt`, which
            // truncates to one line instead of wrapping.
            ZStack(alignment: .topLeading) {
                if intention.wrappedValue.isEmpty {
                    Text("What is this \(date.formatted(.dateTime.weekday(.wide))) for?")
                        .font(CockpitStyle.mono(.caption2))
                        .foregroundStyle(CockpitStyle.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                TextField("", text: intention, axis: .vertical)
                    .font(CockpitStyle.mono(.caption2))
                    .foregroundStyle(CockpitStyle.ink)
                    .textFieldStyle(.plain)
                    .lineLimit(1...3)
                    .fixedSize(horizontal: false, vertical: true)
                    .focused($isDestinationFocused)
                    .submitLabel(.done)
                    .onSubmit { isDestinationFocused = false }
                    .accessibilityLabel("Day destination")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The earliest upcoming deadline among this date's pending items — preferring ones still
    /// ahead of the live clock when viewing today, falling back to the day's earliest deadline
    /// otherwise (e.g. a past day, or a today whose remaining deadlines have all slipped by).
    private var nextUpTime: String? {
        viewModel.nextUpcomingDeadline(from: items, referenceDate: date)?
            .formatted(.dateTime.hour().minute())
    }

    // MARK: - Pieces

    /// "06 ROUTE" from the mockup's flight-plan masthead, repurposed as a quick
    /// glance at the day's sections — the current section (if viewing today) bolds; the rest
    /// stay plain.
    private var routeIntentionsLine: some View {
        let sections = DaySection.allCases
        let label = Text("ROUTE:  ")
            .font(CockpitStyle.mono(.caption2, weight: .bold))
            .foregroundColor(CockpitStyle.muted)
        let line = sections.enumerated().reduce(label) { partial, entry in
            let (index, section) = entry
            let isCurrent = section == viewModel.currentSection

            let segment = Text(uppercaseText ? section.displayName.uppercased() : section.displayName)
                .font(CockpitStyle.mono(.caption2, weight: isCurrent ? .bold : .regular))
                .foregroundColor(isCurrent ? CockpitStyle.ink : CockpitStyle.muted)

            guard index > 0 else { return partial + segment }
            let arrow = Text(" \u{2192} ")
                .font(CockpitStyle.mono(.caption2))
                .foregroundColor(CockpitStyle.muted)
            return partial + arrow + segment
        }

        return line
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func progressBox(completed: Int, total: Int, pct: Double) -> some View {
        let size: CGFloat = 60
        return ZStack {
            HStack(spacing: 0) {
                Rectangle().fill(CockpitStyle.ink).frame(width: size * pct)
                Rectangle().fill(CockpitStyle.border.opacity(0.25)).frame(width: size * (1 - pct))
            }
            .frame(width: size, height: size)
            Rectangle().fill(CockpitStyle.surface).frame(width: size - 10, height: size - 10)
            Rectangle().stroke(CockpitStyle.border, lineWidth: 1).frame(width: size, height: size)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text("\(completed)")
                    .font(CockpitStyle.mono(.title3, weight: .bold))
                    .foregroundStyle(CockpitStyle.ink)
                Text("/\(total)")
                    .font(CockpitStyle.mono(.caption2))
                    .foregroundStyle(CockpitStyle.muted)
            }
        }
        .frame(width: size, height: size)
    }
}

/// A thin rule-bordered strip echoing the mockup's weather/time/priorities "briefing" row —
/// weather is skipped (no data source for it) in favor of the current time of day. Both the
/// clock and the countdown tick every second via `TimelineView` rather than the shared
/// `DayViewModel` clock, which only updates per-minute for the rest of the app.
struct CockpitBriefingRow: View {
    let viewModel: DayViewModel
    let items: [PlanItem]
    let date: Date
    /// "3 done · 2 missed", shown on a past day.
    let pastDayRecap: String

    var body: some View {
        let isToday = Calendar.current.isDateInToday(date)
        let priorityCount = viewModel.outstandingFlaggedCount(from: items)

        HStack(spacing: 14) {
            Spacer()
            if isToday {
                SwiftUI.TimelineView(.periodic(from: .now, by: 1)) { context in
                    HStack(spacing: 14) {
                        item(icon: "clock", text: context.date.formatted(.dateTime.hour().minute()))
                        Rectangle()
                            .fill(CockpitStyle.border.opacity(0.4))
                            .frame(width: 1, height: 14)
                        item(icon: "hourglass", text: remainingLabel(from: context.date))
                    }
                }
                Rectangle()
                    .fill(CockpitStyle.border.opacity(0.4))
                    .frame(width: 1, height: 14)
            } else {
                // Past and future days have no live clock/countdown. A past day recaps how it
                // went; a future one gets a blurb.
                item(
                    icon: nil,
                    text: viewModel.isPastDay ? pastDayRecap : "Future you"
                )
                Rectangle()
                    .fill(CockpitStyle.border.opacity(0.4))
                    .frame(width: 1, height: 14)
            }
            item(
                icon: "sparkles",
                text: "\(priorityCount) \(priorityCount == 1 ? "priority" : "priorities")"
            )
            Spacer()
        }
        .padding(.vertical, 10)
        .overlay(alignment: .top) {
            Rectangle().fill(CockpitStyle.border.opacity(0.4)).frame(height: 1)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(CockpitStyle.border.opacity(0.4)).frame(height: 1)
        }
    }

    private func item(icon: String?, text: String) -> some View {
        HStack(spacing: 6) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundStyle(CockpitStyle.ink)
            }
            Text(text)
                .font(CockpitStyle.mono(.caption))
                .foregroundStyle(CockpitStyle.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func remainingLabel(from now: Date) -> String {
        let calendar = Calendar.current
        let startOfNextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let seconds = max(0, Int(startOfNextDay.timeIntervalSince(now)))
        return "\(seconds / 3600)h \(seconds % 3600 / 60)m remaining"
    }
}

/// The editable flight name. Its own view, so the Cockpit's re-renders don't rebuild the field
/// mid-edit, with the draft started from the stored name.
private struct FlightNameField: View {
    let caption: String
    /// The stored flight number (or the default), shown whenever the field isn't being edited.
    let displayed: String
    let defaultNumber: String
    let commit: (String) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var isFocused: Bool
    /// Raw text while editing, so the field can be emptied without snapping back. It's saved
    /// only when editing ends; saving per keystroke refreshes the `@Query` mid-edit.
    @State private var draft: String
    /// Bound so SwiftUI tracks the caret itself. Without it, on a real iPhone the cursor jumped
    /// to the end of the text on the first edit.
    @State private var selection: TextSelection?

    init(caption: String, displayed: String, defaultNumber: String, commit: @escaping (String) -> Void) {
        self.caption = caption
        self.displayed = displayed
        self.defaultNumber = defaultNumber
        self.commit = commit
        _draft = State(initialValue: displayed)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(caption)
                .font(CockpitStyle.mono(.caption2, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.muted)
            TextField(
                text: $draft,
                selection: $selection,
                prompt: Text(defaultNumber)
                    .font(CockpitStyle.mono(.body, weight: .bold))
                    .foregroundStyle(CockpitStyle.muted)
            ) {
                Text("Flight name")
            }
            .font(CockpitStyle.mono(.body, weight: .bold))
            .foregroundStyle(CockpitStyle.ink)
            .textFieldStyle(.plain)
            .focused($isFocused)
            .submitLabel(.done)
            .onSubmit { isFocused = false }
            .accessibilityLabel("Flight name")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Pick up changes from elsewhere (e.g. sync) while the field isn't being edited.
        .onChange(of: displayed) { _, displayed in
            if !isFocused { draft = displayed }
        }
        .onChange(of: draft) { _, new in
            if new.count > Day.maxFlightNameLength { draft = String(new.prefix(Day.maxFlightNameLength)) }
        }
        .onChange(of: isFocused) { _, focused in
            guard !focused else { return }
            commit(draft)
            // Blank snaps back to the default number.
            if draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { draft = defaultNumber }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active, isFocused { commit(draft) }
        }
        // Changing days replaces this view (see `.id` at the call site) without reliably
        // reporting the focus loss, so save any unsaved edit on the way out.
        .onDisappear {
            if draft != displayed { commit(draft) }
        }
    }
}

#if DEBUG

#Preview("Flight status") {
    CockpitPreviewCanvas {
        CockpitFlightStatusCard(
            viewModel: DayViewModel(), items: CockpitPreviewData.items(), date: .now
        )
        CockpitBriefingRow(
            viewModel: DayViewModel(), items: CockpitPreviewData.items(), date: .now,
            pastDayRecap: ""
        )
    }
    .modelContainer(try! ModelContainer.inMemorySampleContainer())
}

#endif
