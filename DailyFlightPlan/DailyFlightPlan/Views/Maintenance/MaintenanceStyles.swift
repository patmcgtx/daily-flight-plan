//
//  MaintenanceStyles.swift
//  DailyFlightPlan
//
// The Maintenance tab's schedule-card design. Several designs were prototyped and compared
// (logbook, placard, task card, and the Register layout from Figma Make); the Register layout
// redrawn in the Cockpit's paper look won and is the only one kept. `MaintenanceStyle.current`
// chooses the design per platform, so a macOS-specific variation can be added as another case.
import SwiftUI
import SwiftData
import Flow

// MARK: - Style

enum MaintenanceStyle: String, CaseIterable, Identifiable {

    /// The Register layout in the Cockpit's paper look: mono type, square borders, hard offset
    /// shadows and highlighter-yellow accents.
    case registerPaper

    var id: String { rawValue }

    /// The design to use on this platform. A dedicated macOS variation goes in the `macOS`
    /// branch once it exists; until then every platform shares the paper Register.
    static var current: MaintenanceStyle {
        #if os(macOS)
        .registerPaper
        #else
        .registerPaper
        #endif
    }

    /// Whether this design opens with a hero banner (and so hides the large navigation title).
    var hasHero: Bool { true }

    var localizedName: String {
        switch self {
        case .registerPaper: "Register (Paper)"
        }
    }

    /// The scroll view's backdrop.
    var background: Color {
        switch self {
        case .registerPaper: CockpitStyle.background
        }
    }

    /// Toolbar/tab tint.
    var tint: Color {
        switch self {
        case .registerPaper: CockpitStyle.ink
        }
    }

    /// Space between schedule cards.
    var cardSpacing: CGFloat {
        switch self {
        case .registerPaper: 20   // Room for the hard offset shadow.
        }
    }
}

// MARK: - Shared model + context

/// One day segment's routines inside a schedule (items already sorted: timed first, then A–Z).
struct MaintenanceSegment: Identifiable {
    let segment: DaySection?
    let items: [PlanItem]
    var id: String { segment?.rawValue ?? "open" }
    var title: String { segment?.displayName ?? "Open" }
}

/// Everything a styled schedule card needs from `RoutineView`, so each design only draws.
struct MaintenanceCardContext {
    let name: String
    /// "MX-01"-style form code.
    let code: String
    let weekdays: Set<Locale.Weekday>
    let totalItems: Int
    let isDeletable: Bool
    let isExpanded: Bool
    /// Only segments that hold at least one routine.
    let segments: [MaintenanceSegment]
    let toggleCard: () -> Void
    let add: (DaySection?) -> Void
    let deleteCard: () -> Void
    let edit: (PlanItem) -> Void
    let delete: (PlanItem) -> Void
    let dropOnCard: (String) -> Bool
    let dropOnSegment: (String, DaySection?) -> Bool
    let isSegmentCollapsed: (MaintenanceSegment) -> Bool
    let toggleSegment: (MaintenanceSegment) -> Void
    let summary: (MaintenanceSegment) -> String
    let isSummaryLoading: (MaintenanceSegment) -> Bool
    let segmentAppeared: (MaintenanceSegment) -> Void

    var countLabel: String {
        totalItems == 0 ? "No routines" : "\(totalItems) routine\(totalItems == 1 ? "" : "s")"
    }
}

/// Entry point: picks the drawing for a style.
struct MaintenanceScheduleCard: View {
    let style: MaintenanceStyle
    let ctx: MaintenanceCardContext

    var body: some View {
        Group {
            switch style {
            case .registerPaper: RegisterPaperScheduleView(ctx: ctx)
            }
        }
        .dropDestination(for: String.self) { dropped, _ in
            guard let uuidString = dropped.first else { return false }
            return ctx.dropOnCard(uuidString)
        }
    }
}

// MARK: - Shared pieces

/// Drop target for one segment; hands its content whether a drag is currently over it.
private struct MaintenanceDropZone<Content: View>: View {
    let onDrop: (String) -> Bool
    @ViewBuilder let content: (Bool) -> Content
    @State private var isTargeted = false

    var body: some View {
        content(isTargeted)
            .dropDestination(for: String.self) { dropped, _ in
                guard let uuidString = dropped.first else { return false }
                return onDrop(uuidString)
            } isTargeted: { isTargeted = $0 }
            .animation(.easeInOut(duration: 0.15), value: isTargeted)
    }
}

private extension View {
    /// Tap to edit, long-press menu, and drag — the same behavior in every design.
    func maintenanceItem(_ item: PlanItem, _ ctx: MaintenanceCardContext) -> some View {
        self
            .contentShape(Rectangle())
            .onTapGesture { ctx.edit(item) }
            .accessibilityAddTraits(.isButton)
            .contextMenu {
                Button { ctx.edit(item) } label: { Label("Edit", systemImage: "pencil") }
                Divider()
                Button("Delete", role: .destructive) { ctx.delete(item) }
            }
            .draggable(item.uuid.uuidString)
    }
}

// MARK: - Register (Paper)

/// The Register hero redrawn as a paper form header: flat surface, square border, mono type.
struct MaintenanceRegisterPaperHero: View {
    let routineCount: Int
    let scheduleCount: Int
    let onNewRoutine: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "wrench")
                    .font(.footnote.weight(.semibold))
                    .frame(width: 32, height: 32)
                    .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1))
                Text("Ground operations")
                    .font(CockpitStyle.mono(.caption, weight: .semibold))
                    .cockpitUppercase()
                    .tracking(1.5)
            }
            .foregroundStyle(CockpitStyle.muted)
            .padding(.bottom, 14)

            Text("Maintenance")
                .font(CockpitStyle.mono(.largeTitle, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.ink)
            Text("Standing maintenance schedule")
                .font(CockpitStyle.mono(.subheadline, weight: .semibold))
                .foregroundStyle(CockpitStyle.routeBlue)
                .padding(.top, 2)
            Text("Manage repeat work here. Check off each occurrence in Cockpit or Nav Log.")
                .font(CockpitStyle.mono(.subheadline))
                .foregroundStyle(CockpitStyle.ink)
                .padding(.top, 10)

            Rectangle().fill(CockpitStyle.border).frame(height: 1).padding(.top, 18)
            HStack(spacing: 12) {
                Text(String(format: "%02d ROUTINES / %02d SCHEDULES", routineCount, scheduleCount))
                    .font(CockpitStyle.mono(.caption, weight: .semibold))
                    .foregroundStyle(CockpitStyle.muted)
                    .lineLimit(2)
                Spacer(minLength: 0)
                Button(action: onNewRoutine) {
                    Label("New routine", systemImage: "plus")
                        .font(CockpitStyle.mono(.subheadline, weight: .bold))
                        .foregroundStyle(CockpitStyle.inkOnHighlighter)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(CockpitStyle.highlighter)
                        .overlay(Rectangle().stroke(CockpitStyle.border, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 12)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cockpitCard()
        .accessibilityElement(children: .contain)
    }
}

/// "SCHEDULE REGISTER ——— 7-DAY CYCLE" divider in the paper look.
struct MaintenanceRegisterPaperDivider: View {
    var body: some View {
        HStack(spacing: 12) {
            Text("SCHEDULE REGISTER")
            Rectangle().fill(CockpitStyle.border).frame(height: 1)
            Text("7-DAY CYCLE")
        }
        .font(CockpitStyle.mono(.caption, weight: .bold))
        .tracking(1)
        .foregroundStyle(CockpitStyle.ink)
        .accessibilityElement(children: .combine)
    }
}

private struct RegisterPaperScheduleView: View {
    let ctx: MaintenanceCardContext

    private static let days: [(Locale.Weekday, String)] = [
        (.monday, "Mon"), (.tuesday, "Tue"), (.wednesday, "Wed"), (.thursday, "Thu"),
        (.friday, "Fri"), (.saturday, "Sat"), (.sunday, "Sun")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if ctx.isExpanded {
                if ctx.segments.isEmpty {
                    Text("No routines on this schedule yet.")
                        .font(CockpitStyle.mono(.subheadline))
                        .foregroundStyle(CockpitStyle.muted)
                        .padding(14)
                } else {
                    ForEach(ctx.segments) { segmentView($0) }
                }
            }
        }
        .cockpitCard()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Button {
                    ctx.toggleCard()
                } label: {
                    HStack(spacing: 8) {
                        Text("\(ctx.code) / \(ctx.isDeletable ? "CUSTOM" : "STANDARD")")
                            .font(CockpitStyle.mono(.caption, weight: .bold))
                            .tracking(1)
                            .foregroundStyle(CockpitStyle.muted)
                        if !ctx.isExpanded {
                            Text("· \(ctx.countLabel)")
                                .font(CockpitStyle.mono(.caption))
                                .foregroundStyle(CockpitStyle.muted)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(ctx.name), \(ctx.countLabel)")
                .accessibilityHint(ctx.isExpanded ? "Collapse" : "Expand")

                if ctx.isDeletable {
                    Button(action: ctx.deleteCard) {
                        Image(systemName: "trash").frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(CockpitStyle.muted)
                    .accessibilityLabel("Delete \(ctx.name) schedule")
                }
                // Straight to the new-routine form; the form has its own segment picker.
                Button { ctx.add(nil) } label: {
                    Image(systemName: "plus").font(.title3).frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .foregroundStyle(CockpitStyle.ink)
                .accessibilityLabel("Add Routine")
            }

            Text(ctx.name)
                .font(CockpitStyle.mono(.title3, weight: .bold))
                .cockpitUppercase()
                .foregroundStyle(CockpitStyle.ink)
                .padding(.bottom, 8)

            // Weekday chips: a lit one is a highlighter-yellow stamp, an unlit one an empty box.
            HStack(spacing: 4) {
                ForEach(Self.days, id: \.0) { day, label in
                    let isOn = ctx.weekdays.contains(day)
                    Text(label)
                        .font(CockpitStyle.mono(.caption, weight: .semibold))
                        .foregroundStyle(isOn ? CockpitStyle.inkOnHighlighter : CockpitStyle.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(isOn ? CockpitStyle.highlighter : Color.clear)
                        .overlay(Rectangle().stroke(isOn ? CockpitStyle.border : CockpitStyle.muted.opacity(0.6), lineWidth: 1))
                }
            }
            .frame(maxWidth: 300)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Repeats on")
            .accessibilityValue(Self.days.filter { ctx.weekdays.contains($0.0) }.map(\.1).joined(separator: ", "))
        }
        .padding(.horizontal, 14)
        .padding(.top, 2)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CockpitStyle.background.opacity(0.6))
        .overlay(alignment: .bottom) { Rectangle().fill(CockpitStyle.border).frame(height: 1) }
    }

    private func segmentView(_ seg: MaintenanceSegment) -> some View {
        let collapsed = ctx.isSegmentCollapsed(seg)
        return MaintenanceDropZone(onDrop: { ctx.dropOnSegment($0, seg.segment) }) { targeted in
            VStack(alignment: .leading, spacing: 0) {
                Button { ctx.toggleSegment(seg) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(seg.title)
                            .font(CockpitStyle.mono(.subheadline, weight: .bold))
                            .cockpitUppercase()
                            .foregroundStyle(CockpitStyle.ink)
                        Text(seg.segment?.timeRangeLabel ?? "Any time")
                            .font(CockpitStyle.mono(.caption))
                            .foregroundStyle(CockpitStyle.muted)
                        Spacer(minLength: 0)
                        if collapsed {
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(CockpitStyle.muted)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Same blue band as the Nav Log's day header (`NavLogDayCard`, on
                    // navlog-paper-treatment).
                    .background(CockpitStyle.routeBlue.opacity(0.18))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .bottom) { Rectangle().fill(CockpitStyle.border.opacity(0.5)).frame(height: 1) }

                if collapsed {
                    Group {
                        if ctx.isSummaryLoading(seg) {
                            Text("···")
                        } else {
                            Text(ctx.summary(seg)).lineLimit(2)
                        }
                    }
                    .font(CockpitStyle.mono(.footnote))
                    .foregroundStyle(CockpitStyle.muted)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                } else {
                    ForEach(seg.items) { row($0) }
                }
            }
            .background(targeted ? CockpitStyle.highlighter.opacity(0.3) : Color.clear)
            .onAppear { ctx.segmentAppeared(seg) }
        }
    }

    private func row(_ item: PlanItem) -> some View {
        HStack(spacing: 8) {
            Group {
                if let deadline = item.deadline {
                    Text(deadline, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute())
                } else {
                    Text("—")
                }
            }
            .font(CockpitStyle.mono(.subheadline, weight: .semibold))
            .foregroundStyle(CockpitStyle.muted)
            .frame(width: 52, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                // As in the Cockpit pills, a flagged routine gets a highlighter swipe, not an icon.
                Text(item.title)
                    .font(CockpitStyle.mono(.subheadline, weight: .semibold))
                    .cockpitUppercase()
                    .foregroundStyle(item.isFlagged ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                    .padding(.horizontal, item.isFlagged ? 3 : 0)
                    .background(item.isFlagged ? CockpitStyle.highlighter.opacity(0.8) : Color.clear)
                if !item.notes.isEmpty {
                    ItemNotesButton(item: item) {
                        Text(MarkdownNoteRenderer.previewText(from: item.notes))
                            .font(CockpitStyle.mono(.caption))
                            .foregroundStyle(CockpitStyle.muted)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .padding(.vertical, -14)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(item.isFlagged ? "Flagged" : "")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 44)
        .overlay(alignment: .bottom) { Rectangle().fill(CockpitStyle.border.opacity(0.25)).frame(height: 1) }
        .maintenanceItem(item, ctx)
    }
}

// MARK: - Previews

#if DEBUG

/// Sample schedule data for the card previews. Items aren't inserted into a store.
private enum MaintenancePreviewData {

    private static let everyDay: [Locale.Weekday] = [
        .sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday
    ]

    /// Routines spread over several segments: untimed, timed, flagged and with notes.
    static func segments() -> [MaintenanceSegment] {
        func at(_ hour: Int, _ minute: Int = 0) -> Date {
            Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
        }
        func routine(
            _ title: String, _ section: DaySection?, notes: String = "",
            flagged: Bool = false, deadline: Date? = nil
        ) -> PlanItem {
            PlanItem(
                title: title, notes: notes, isFlagged: flagged, deadline: deadline,
                daySection: section, recurringWeekdays: everyDay, isTemplate: true
            )
        }
        return [
            MaintenanceSegment(segment: .firstThing, items: [
                routine("Slow breathing", .firstThing),
                routine("Take vitamins", .firstThing, notes: "With food"),
            ]),
            MaintenanceSegment(segment: .morning, items: [
                routine("Stand-up notes", .morning, deadline: at(9)),
                routine("Plan the day", .morning, flagged: true),
                routine("Stretch", .morning),
            ]),
            MaintenanceSegment(segment: .afternoon, items: [
                routine("Walk outside", .afternoon, notes: "Even if it's cold", deadline: at(15, 30)),
            ]),
            MaintenanceSegment(segment: nil, items: [
                routine("Tidy desk", nil),
            ]),
        ]
    }

    /// A card context with inert actions. `collapsedSegments` holds segment ids to show collapsed.
    static func context(
        name: String, code: String, weekdays: Set<Locale.Weekday>,
        isDeletable: Bool = false, isExpanded: Bool = true,
        segments: [MaintenanceSegment], collapsedSegments: Set<String> = []
    ) -> MaintenanceCardContext {
        MaintenanceCardContext(
            name: name, code: code, weekdays: weekdays,
            totalItems: segments.reduce(0) { $0 + $1.items.count },
            isDeletable: isDeletable, isExpanded: isExpanded, segments: segments,
            toggleCard: {}, add: { _ in }, deleteCard: {}, edit: { _ in }, delete: { _ in },
            dropOnCard: { _ in true }, dropOnSegment: { _, _ in true },
            isSegmentCollapsed: { collapsedSegments.contains($0.id) },
            toggleSegment: { _ in },
            summary: { "A short summary of \($0.items.count) routines." },
            isSummaryLoading: { _ in false },
            segmentAppeared: { _ in }
        )
    }
}

/// Every card state in one style: expanded with a collapsed segment, custom and deletable,
/// a collapsed card, and an empty one — under the hero for the styles that have one.
private struct MaintenanceCardPreview: View {
    let style: MaintenanceStyle

    private typealias D = MaintenancePreviewData

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: style.cardSpacing) {
                if style.hasHero {
                    MaintenanceRegisterPaperHero(routineCount: 7, scheduleCount: 4, onNewRoutine: {})
                    MaintenanceRegisterPaperDivider()
                }
                MaintenanceScheduleCard(style: style, ctx: D.context(
                    name: "Every Day", code: "MX-01",
                    weekdays: [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday],
                    segments: D.segments(), collapsedSegments: [DaySection.afternoon.rawValue]
                ))
                MaintenanceScheduleCard(style: style, ctx: D.context(
                    name: "Gym Days", code: "MX-C01", weekdays: [.monday, .wednesday, .friday],
                    isDeletable: true, segments: Array(D.segments().prefix(2))
                ))
                MaintenanceScheduleCard(style: style, ctx: D.context(
                    name: "Weekends", code: "MX-03", weekdays: [.saturday, .sunday],
                    isExpanded: false, segments: D.segments()
                ))
                MaintenanceScheduleCard(style: style, ctx: D.context(
                    name: "Travel Days", code: "MX-C02", weekdays: [.thursday],
                    isDeletable: true, segments: []
                ))
            }
            .padding()
        }
        .background { style.background.ignoresSafeArea() }
        .tint(style.tint)
    }
}

#Preview("Cards: Register (Paper)") { MaintenanceCardPreview(style: .registerPaper) }

#Preview("Tab: Register (Paper)") { RoutineView().injectMockServices().modelContainer(try! ModelContainer.inMemorySampleContainer()) }

#endif
