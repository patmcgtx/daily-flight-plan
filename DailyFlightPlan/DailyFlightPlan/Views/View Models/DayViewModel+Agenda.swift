//
//  DayViewModel+Agenda.swift
//  DailyFlightPlan
//
// Pure partitioning behind the Cockpit's "Up Next" and "Passed" areas. Every time-specific
// commitment not yet over is called out in one chronological Up Next list, and anything still
// open after its time or day section ended is called out in Passed. Plan items also always stay
// in their home day section: Up Next and Passed call them out, the section is where they live.
import Foundation

/// A single row in the Up Next or Passed lists, from any of the three sources.
enum DayEntry: Identifiable {
    case planItem(PlanItem)
    case calendarEvent(CalendarEvent)
    case reminder(ReminderItem)

    var id: String {
        switch self {
        case .planItem(let item):      return "item-\(item.uuid)"
        case .calendarEvent(let event): return "event-\(event.id)"
        case .reminder(let reminder):   return "reminder-\(reminder.id)"
        }
    }
}

/// Where the Cockpit shows each thing on the selected day.
struct DayAgenda {
    /// All-day calendar events, in the order given. They have no time, so they're listed apart
    /// from Up Next and never count as passed.
    var allDay: [CalendarEvent] = []
    /// Timed entries not yet over, soonest first. An in-progress calendar event counts as upcoming.
    var upcoming: [DayEntry] = []
    /// Open entries whose time or day section has ended, oldest first.
    var passed: [DayEntry] = []
    /// Every plan item, for the day sections and Open area. Plan items listed in Up Next or
    /// Passed are here too (see `DayViewModel.agenda`).
    var sectionItems: [PlanItem] = []
}

/// A stretch of the Passed list in one row style: consecutive plan items share a flow layout of
/// pills, while each reminder is its own row. Keeps the list oldest first across both styles.
enum PassedRun: Identifiable {
    case pills([PlanItem])
    case reminder(ReminderItem)

    var id: String {
        switch self {
        case .pills(let items): return "pills-\(items.first?.uuid.uuidString ?? "")"
        case .reminder(let reminder): return "reminder-\(reminder.id)"
        }
    }
}

extension DayViewModel {

    /// Groups `entries` (already oldest first) into runs without reordering them. Calendar events
    /// never appear in Passed, so any that sneak in are skipped.
    func passedRuns(from entries: [DayEntry]) -> [PassedRun] {
        var runs: [PassedRun] = []
        var pending: [PlanItem] = []
        func flushPills() {
            guard !pending.isEmpty else { return }
            runs.append(.pills(pending))
            pending = []
        }
        for entry in entries {
            switch entry {
            case .planItem(let item):
                pending.append(item)
            case .reminder(let reminder):
                flushPills()
                runs.append(.reminder(reminder))
            case .calendarEvent:
                continue
            }
        }
        flushPills()
        return runs
    }

    private enum Callout {
        case upcoming, passed
    }

    /// Splits `items`, `events`, and `reminders` between Up Next, Passed, and the day sections.
    ///
    /// Every plan item stays in `sectionItems`, so it's always listed in its home section (see
    /// `segmentItems(_:from:)`) or the Open area. Up Next and Passed are callouts on top of that:
    /// a plan item in either one is shown there as well.
    ///
    /// Passed (today only) holds things whose moment has gone: plan items with a deadline that
    /// are past it and pending; untimed plan items, recurring (Maintenance) ones included, whose
    /// day section has ended; and every reminder whose due time has passed, open or completed
    /// (a completed one only shows when the Completed filter lets it through).
    ///
    /// Up Next holds timed entries that aren't over: plan items before their deadline, reminders
    /// before their due time, and events until they end (so one in progress still shows). On any
    /// day other than today every timed entry is upcoming.
    ///
    /// Calendar events that have ended are dropped: they can't be acted on, so they appear
    /// nowhere once over.
    ///
    /// Canceled plan items, and completed ones whose time has passed, get no callout. Reminders
    /// without a due time are left out, as the Open area shows those.
    func agenda(items: [PlanItem], events: [CalendarEvent], reminders: [ReminderItem]) -> DayAgenda {
        var upcoming: [(time: Date, entry: DayEntry)] = []
        var passed: [(time: Date, entry: DayEntry)] = []
        var agenda = DayAgenda()

        agenda.sectionItems = items
        for item in items {
            switch callout(for: item) {
            case .upcoming:
                upcoming.append((item.deadline ?? currentTime, .planItem(item)))
            case .passed:
                let time = item.deadline ?? item.daySection.map(sectionEndTime) ?? currentTime
                passed.append((time, .planItem(item)))
            case nil:
                break
            }
        }

        for event in events {
            if event.isAllDay {
                agenda.allDay.append(event)
                continue
            }
            // An event that has ended is dropped entirely rather than filed anywhere.
            if isToday && event.endDate <= currentTime { continue }
            upcoming.append((event.startDate, .calendarEvent(event)))
        }

        for reminder in reminders {
            guard let due = reminder.dueDate else { continue }
            if isToday && due < currentTime {
                passed.append((due, .reminder(reminder)))
            } else {
                upcoming.append((due, .reminder(reminder)))
            }
        }

        // Ties fall back to the id so the order is deterministic across recomputes.
        agenda.upcoming = upcoming
            .sorted { ($0.time, $0.entry.id) < ($1.time, $1.entry.id) }
            .map(\.entry)
        agenda.passed = passed
            .sorted { ($0.time, $0.entry.id) < ($1.time, $1.entry.id) }
            .map(\.entry)
        return agenda
    }

    /// The day section a plan item lives in: the one it's assigned to, or else the one its
    /// deadline falls in. Nil for an item with neither, which lives in the Open area.
    func homeSection(of item: PlanItem) -> DaySection? {
        item.daySection ?? item.deadline.flatMap(DaySection.containing)
    }

    /// The plan items from `items` whose home is `section`, whatever their status or time, and
    /// whether or not Up Next or Passed also lists them. Items without a deadline come first, in
    /// the order given, then timed ones soonest first.
    func segmentItems(_ section: DaySection, from items: [PlanItem]) -> [PlanItem] {
        let home = items.filter { homeSection(of: $0) == section }
        let timed = home.filter { $0.deadline != nil }
            .sorted { ($0.deadline!, $0.uuid.uuidString) < ($1.deadline!, $1.uuid.uuidString) }
        return home.filter { $0.deadline == nil } + timed
    }

    /// Whether `section` has any plan items to list (see `segmentItems(_:from:)`). Calendar
    /// events and reminders never count, since they live in Up Next or Passed (or, once an event
    /// is over, nowhere).
    func hasContent(_ section: DaySection, in agenda: DayAgenda) -> Bool {
        !segmentItems(section, from: agenda.sectionItems).isEmpty
    }

    /// Whether dropping `item` onto `section` (nil = Open) should be accepted. An open item
    /// dropped on a segment that has already ended would immediately count as passed again, so
    /// that drop is refused rather than leaving the item in Passed.
    func canMove(_ item: PlanItem, to section: DaySection?) -> Bool {
        guard let section, item.status == .pending else { return true }
        return !isSectionOver(section)
    }

    /// When `entry` starts, for the "in 42 min" countdown on the next upcoming entry.
    func startTime(of entry: DayEntry) -> Date {
        switch entry {
        case .planItem(let item):       return item.deadline ?? currentTime
        case .calendarEvent(let event): return event.startDate
        case .reminder(let reminder):   return reminder.dueDate ?? currentTime
        }
    }

    /// "now" once the entry has started, otherwise "in 42 min" / "in 1h 20m".
    func countdownLabel(for entry: DayEntry) -> String {
        let remaining = startTime(of: entry).timeIntervalSince(currentTime)
        guard remaining > 0 else { return "now" }
        let minutes = Int((remaining / 60).rounded(.up))
        guard minutes >= 60 else { return "in \(minutes) min" }
        let hours = minutes / 60
        let leftover = minutes % 60
        return leftover == 0 ? "in \(hours)h" : "in \(hours)h \(leftover)m"
    }

    // MARK: Focus mode

    /// Whether Passed calls `item` out: it's open and its time, or its segment, has ended
    /// (today only). Focus mode has no Passed area, so it styles these pills as passed instead.
    func isPassed(_ item: PlanItem) -> Bool {
        callout(for: item) == .passed
    }

    /// Orders the items for focus mode's flat list: open flagged items first, then segment
    /// order (First Thing through Bedtime, then items with no segment). Within a segment,
    /// untimed items come before timed ones, which run soonest first. Ties keep the order given.
    func focusItems(_ items: [PlanItem]) -> [PlanItem] {
        let segmentCount = DaySection.allCases.count
        func key(_ item: PlanItem) -> (Int, Int, Int, Date) {
            let isLifted = item.isFlagged && item.status == .pending
            let segment = homeSection(of: item)
                .flatMap { DaySection.allCases.firstIndex(of: $0) } ?? segmentCount
            return (
                isLifted ? 0 : 1, segment, item.deadline == nil ? 0 : 1,
                item.deadline ?? .distantPast
            )
        }
        return items.enumerated()
            .sorted { lhs, rhs in
                let (l, r) = (key(lhs.element), key(rhs.element))
                return (l.0, l.1, l.2, l.3, lhs.offset) < (r.0, r.1, r.2, r.3, rhs.offset)
            }
            .map(\.element)
    }

    /// Splits focus mode's items into one section per selected context, in name order. An item
    /// with several selected contexts is listed under each. In match-all mode every item has
    /// every selected context, so there's one combined section instead.
    ///
    /// `items` is what the list shows (already filtered); `raw` is every item on the day, for the
    /// progress counts, which include completed items the list may hide. A context with no items
    /// still gets a section, with a total of zero.
    func focusSections(
        contexts: [String], matchAll: Bool, items: [PlanItem], raw: [PlanItem]
    ) -> [FocusSection] {
        let names = contexts.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        func contextNames(_ item: PlanItem) -> Set<String> {
            Set((item.categories ?? []).map(\.name))
        }
        func section(_ title: String, where matches: (PlanItem) -> Bool) -> FocusSection {
            let progress = focusProgress(raw.filter(matches))
            return FocusSection(
                title: title, items: focusItems(items.filter(matches)),
                done: progress.done, total: progress.total
            )
        }
        if matchAll {
            let required = Set(names)
            return [section(names.joined(separator: " + ")) {
                required.isSubset(of: contextNames($0))
            }]
        }
        return names.map { name in section(name) { contextNames($0).contains(name) } }
    }

    /// Focus mode's progress: completed items out of all the non-canceled ones in `items`.
    /// Pass every item in focus, including completed ones the list itself hides.
    func focusProgress(_ items: [PlanItem]) -> (done: Int, total: Int) {
        let counted = items.filter { $0.status != .canceled }
        return (counted.filter { $0.status == .completed }.count, counted.count)
    }

    /// Whether Up Next or Passed also lists `item`, on top of its home section.
    private func callout(for item: PlanItem) -> Callout? {
        // Canceled items are never listed as upcoming or passed; they only show (in their
        // section) when the "Completed" filter reveals them.
        guard item.status != .canceled else { return nil }
        guard let deadline = item.deadline else {
            return isSectionMissed(item) ? .passed : nil
        }
        guard isToday && deadline < currentTime else { return .upcoming }
        return item.status == .pending ? .passed : nil
    }

    /// Whether `section` has ended, viewing today. The first thing past 7:29 AM is Morning.
    func isSectionOver(_ section: DaySection) -> Bool {
        isToday && sectionEndTime(section) < currentTime
    }

    /// The last moment of `section` on the day of `currentTime`.
    func sectionEndTime(_ section: DaySection) -> Date {
        Calendar.current.date(
            bySettingHour: section.endMinutes / 60, minute: section.endMinutes % 60,
            second: 59, of: currentTime
        ) ?? currentTime
    }
}

/// One context's part of focus mode's list (see `DayViewModel.focusSections`).
struct FocusSection: Identifiable {
    /// The context's name, or in match-all mode the combined names ("Home + Work").
    var title: String
    /// The items to show, in focus order.
    var items: [PlanItem]
    /// Completed items, counted from everything in the context, including hidden ones.
    var done: Int
    /// Non-canceled items in the context, including hidden ones.
    var total: Int

    var id: String { title }

    /// Why a section with items shows none of them, for its empty-state message.
    enum EmptyNote: Equatable {
        /// Every item is completed and completed items are hidden.
        case allDone
        /// A filter (search, flagged only, routines, or completed items while they're shown)
        /// hid them.
        case noMatches
    }

    /// The empty-state message to show, or nil when the section lists items or has none at all.
    /// "All done" only when hiding completed items explains the empty list: with completed items
    /// shown, an empty list means some other filter hid them, even if they're all completed.
    func emptyNote(showingCompleted: Bool) -> EmptyNote? {
        guard items.isEmpty, total > 0 else { return nil }
        return done == total && !showingCompleted ? .allDone : .noMatches
    }
}

/// What the Cockpit lists for a day that's over: a read-only record of its plan items, rather
/// than a live agenda. Calendar events and Reminders aren't part of it.
struct PastDayReport {
    /// Completed plan items, earliest first.
    var completed: [PlanItem] = []
    /// Plan items left open, earliest first.
    var missed: [PlanItem] = []
    /// Canceled plan items, earliest first.
    var canceled: [PlanItem] = []

    var isEmpty: Bool {
        completed.isEmpty && missed.isEmpty && canceled.isEmpty
    }
}

extension DayViewModel {

    /// Files `items` into the sections of a past day's report. Unlike
    /// `agenda(items:events:reminders:)` there's no live clock to split on, so status alone
    /// decides: an item is completed, missed (still pending), or canceled.
    ///
    /// Each list runs earliest first by deadline, with untimed items last. Ties fall back to the
    /// title, then the id, so the order is deterministic across recomputes.
    func pastDayReport(items: [PlanItem]) -> PastDayReport {
        func ordered(_ items: [PlanItem]) -> [PlanItem] {
            items.sorted {
                ($0.deadline ?? .distantFuture, $0.title, $0.uuid.uuidString)
                    < ($1.deadline ?? .distantFuture, $1.title, $1.uuid.uuidString)
            }
        }
        return PastDayReport(
            completed: ordered(items.filter { $0.status == .completed }),
            missed: ordered(items.filter { $0.status == .pending }),
            canceled: ordered(items.filter { $0.status == .canceled })
        )
    }
}
