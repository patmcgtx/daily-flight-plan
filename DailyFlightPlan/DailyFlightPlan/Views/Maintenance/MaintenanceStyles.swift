//
//  MaintenanceStyles.swift
//  DailyFlightPlan
//
// Prototype designs for the Maintenance tab's schedule cards, switchable from Settings
// (Developer menu) while they are compared. `paper` is the Cockpit-derived look built first and
// is still drawn inline by `RoutineView`; the other three live here:
//
//  - logbook:  a flat, ruled aircraft logbook page — serif type, blue ink, dotted leaders, no boxes
//  - placard:  a riveted aluminum placard with a hazard-stripe band and hanging maintenance tags
//  - taskCard: an inspection task card — soft rounded card, teal header and a step-by-step rail
//  - register: from the Figma Make concept — a blueprint hero, then "form" schedule cards with a
//              coded header, weekday chips and full-width tappable rows
//  - registerPaper: the Register layout redrawn in the Cockpit's paper look — mono type, square
//              borders, hard offset shadows and highlighter-yellow accents
import SwiftUI
import SwiftData
import Flow

// MARK: - Style

enum MaintenanceStyle: String, CaseIterable, Identifiable {

    case paper
    case logbook
    case placard
    case taskCard
    case register
    case registerPaper

    var id: String { rawValue }

    /// Whether this design opens with a hero banner (and so hides the large navigation title).
    var hasHero: Bool { self == .register || self == .registerPaper }

    var localizedName: String {
        switch self {
        case .paper: "Paper (Cockpit look)"
        case .logbook: "Logbook"
        case .placard: "Placard"
        case .taskCard: "Task Card"
        case .register: "Register (Figma)"
        case .registerPaper: "Register (Paper)"
        }
    }

    /// The scroll view's backdrop.
    var background: Color {
        switch self {
        case .paper: CockpitStyle.background
        case .logbook: LogbookPalette.page
        case .placard: PlacardPalette.backdrop
        case .taskCard: TaskCardPalette.backdrop
        case .register: RegisterPalette.page
        case .registerPaper: CockpitStyle.background
        }
    }

    /// Toolbar/tab tint.
    var tint: Color {
        switch self {
        case .paper: CockpitStyle.ink
        case .logbook: LogbookPalette.ink
        case .placard: PlacardPalette.text
        case .taskCard: TaskCardPalette.accent
        case .register: RegisterPalette.ink
        case .registerPaper: CockpitStyle.ink
        }
    }

    /// Space between schedule cards.
    var cardSpacing: CGFloat {
        switch self {
        case .paper: 16
        case .logbook: 28
        case .placard: 20
        case .taskCard: 18
        case .register: 16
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
    /// "MX-01"-style form code (the Register design).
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

/// Entry point: picks the drawing for a non-`paper` style.
struct MaintenanceScheduleCard: View {
    let style: MaintenanceStyle
    let ctx: MaintenanceCardContext

    var body: some View {
        Group {
            switch style {
            case .logbook: LogbookScheduleView(ctx: ctx)
            case .placard: PlacardScheduleView(ctx: ctx)
            case .register: RegisterScheduleView(ctx: ctx)
            case .registerPaper: RegisterPaperScheduleView(ctx: ctx)
            case .taskCard, .paper: TaskCardScheduleView(ctx: ctx)
            }
        }
        .dropDestination(for: String.self) { dropped, _ in
            guard let uuidString = dropped.first else { return false }
            return ctx.dropOnCard(uuidString)
        }
    }
}

// MARK: - Shared pieces

private func dyn(_ light: Int, _ dark: Int) -> Color {
    func color(_ hex: Int) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
    return CockpitStyle.adaptive(light: color(light), dark: color(dark))
}

/// The "+" menu: lists every segment (empty ones are hidden, so this is how to add to them).
private struct MaintenanceAddMenu<Label: View>: View {
    let ctx: MaintenanceCardContext
    @ViewBuilder let label: () -> Label

    var body: some View {
        Menu {
            ForEach(DaySection.allCases) { section in
                Button(section.displayName) { ctx.add(section) }
            }
            Divider()
            Button("Open (no segment)") { ctx.add(nil) }
        } label: {
            label().frame(minWidth: 32, minHeight: 32).contentShape(Rectangle())
        }
        .accessibilityLabel("Add Routine")
    }
}

private struct MaintenanceControls: View {
    let ctx: MaintenanceCardContext
    let tint: Color

    var body: some View {
        if ctx.isExpanded {
            MaintenanceAddMenu(ctx: ctx) {
                Image(systemName: "plus").fontWeight(.semibold)
            }
            .foregroundStyle(tint)
            if ctx.isDeletable {
                Button(action: ctx.deleteCard) {
                    Image(systemName: "trash").frame(minWidth: 32, minHeight: 32)
                }
                .buttonStyle(.plain)
                .foregroundStyle(tint.opacity(0.7))
                .accessibilityLabel("Delete Section")
            }
        }
    }
}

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

private struct HorizontalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

// MARK: - Logbook

enum LogbookPalette {
    static let page = dyn(0xF6F2E7, 0x14171C)
    static let ink = dyn(0x1D3A8A, 0x9DB8FF)
    static let text = dyn(0x22262B, 0xE6E8EB)
    static let muted = dyn(0x6B7280, 0x8B93A0)
    static let rule = dyn(0xB8C4DA, 0x3A4254)
    static let margin = dyn(0xD9534F, 0xE57373)
    static let highlight = dyn(0xFFE866, 0x8A7A1F)
}

private struct LogbookScheduleView: View {
    let ctx: MaintenanceCardContext

    private typealias P = LogbookPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if ctx.isExpanded {
                if ctx.segments.isEmpty {
                    Text("No entries yet.")
                        .font(.system(.subheadline, design: .serif).italic())
                        .foregroundStyle(P.muted)
                        .padding(.vertical, 12)
                } else {
                    ForEach(ctx.segments) { segmentView($0) }
                }
            }
        }
        .padding(.leading, 20)
        .overlay(alignment: .leading) {
            // The red margin line of a ledger page.
            Rectangle().fill(P.margin.opacity(0.55)).frame(width: 1).padding(.leading, 8)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Button {
                    ctx.toggleCard()
                } label: {
                    HStack {
                        Text(ctx.name)
                            .font(.system(.title2, design: .serif).bold().italic())
                            .foregroundStyle(P.ink)
                        Spacer(minLength: 0)
                        if !ctx.isExpanded {
                            Text(ctx.countLabel)
                                .font(.system(.caption, design: .serif).italic())
                                .foregroundStyle(P.muted)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                MaintenanceControls(ctx: ctx, tint: P.ink)
            }
            // Double rule under the title, like a ruled ledger heading.
            Rectangle().fill(P.ink).frame(height: 1.5)
            Rectangle().fill(P.ink.opacity(0.5)).frame(height: 0.5)
        }
        .padding(.bottom, 6)
    }

    private func segmentView(_ seg: MaintenanceSegment) -> some View {
        let collapsed = ctx.isSegmentCollapsed(seg)
        return MaintenanceDropZone(onDrop: { ctx.dropOnSegment($0, seg.segment) }) { targeted in
            VStack(alignment: .leading, spacing: 6) {
                Button { ctx.toggleSegment(seg) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(seg.title)
                            .font(.system(.footnote, design: .serif).weight(.semibold))
                            .textCase(.uppercase)
                            .tracking(1.5)
                            .foregroundStyle(P.text)
                        if let section = seg.segment {
                            Text(section.timeRangeLabel)
                                .font(.system(.caption, design: .serif).italic())
                                .foregroundStyle(P.muted)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: collapsed ? "chevron.right" : "chevron.down")
                            .font(.caption2)
                            .foregroundStyle(P.muted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if collapsed {
                    if ctx.isSummaryLoading(seg) {
                        Text("···").foregroundStyle(P.muted)
                    } else {
                        Text(ctx.summary(seg))
                            .font(.system(.caption, design: .serif).italic())
                            .foregroundStyle(P.muted)
                            .lineLimit(2)
                    }
                } else {
                    ForEach(seg.items) { row($0) }
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .background(targeted ? P.ink.opacity(0.10) : Color.clear)
            .overlay(alignment: .bottom) {
                Rectangle().fill(P.rule).frame(height: 0.5)
            }
            .onAppear { ctx.segmentAppeared(seg) }
        }
    }

    private func row(_ item: PlanItem) -> some View {
        HStack(alignment: .bottom, spacing: 6) {
            Text(item.title)
                .font(.system(.body, design: .serif))
                .foregroundStyle(P.text)
                .padding(.horizontal, item.isFlagged ? 3 : 0)
                .background(item.isFlagged ? P.highlight.opacity(0.7) : Color.clear)
            if !item.notes.isEmpty {
                Image(systemName: "note.text").font(.caption2).foregroundStyle(P.muted)
            }
            if let deadline = item.deadline {
                // Dotted leader from the title to the time, as in a ledger.
                HorizontalLine()
                    .stroke(P.muted.opacity(0.7), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [0.5, 4]))
                    .frame(height: 4)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 4)
                Text(deadline, format: .dateTime.hour().minute())
                    .font(.system(.subheadline, design: .serif).italic())
                    .foregroundStyle(P.ink)
            } else {
                Spacer(minLength: 0)
            }
        }
        .padding(.vertical, 3)
        .maintenanceItem(item, ctx)
    }
}

// MARK: - Placard

enum PlacardPalette {
    static let backdrop = dyn(0xC4C8CE, 0x0D0F12)
    static let plateTop = dyn(0xF1F3F5, 0x2C3239)
    static let plateBottom = dyn(0xC9CDD2, 0x1B1F25)
    static let edge = dyn(0x8A9099, 0x4A515B)
    static let text = dyn(0x1B1E22, 0xE8EAED)
    static let muted = dyn(0x5A616B, 0x98A0AB)
    static let engraving = dyn(0x9AA1AB, 0x3B424B)
    static let yellow = Color(red: 0.96, green: 0.77, blue: 0.0)
    static let red = Color(red: 0.84, green: 0.16, blue: 0.16)
    /// Tags stay light in both appearances, like real paper/plastic tags.
    static let tag = Color(red: 0.98, green: 0.97, blue: 0.93)
    static let tagInk = Color(red: 0.11, green: 0.12, blue: 0.13)
}

private struct HazardStripes: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(PlacardPalette.yellow))
            let stripe: CGFloat = 9
            var x = -size.height
            while x < size.width {
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + stripe, y: size.height))
                path.addLine(to: CGPoint(x: x + stripe + size.height, y: 0))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                path.closeSubpath()
                context.fill(path, with: .color(.black.opacity(0.85)))
                x += stripe * 2
            }
        }
        .accessibilityHidden(true)
    }
}

private struct Rivet: View {
    var body: some View {
        Circle()
            .fill(LinearGradient(
                colors: [PlacardPalette.plateTop, PlacardPalette.edge],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
            .overlay(Circle().stroke(PlacardPalette.edge, lineWidth: 0.5))
            .frame(width: 8, height: 8)
            .accessibilityHidden(true)
    }
}

private struct PlacardScheduleView: View {
    let ctx: MaintenanceCardContext

    private typealias P = PlacardPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HazardStripes().frame(height: 12)
            header
            if ctx.isExpanded {
                if ctx.segments.isEmpty {
                    Text("NO TASKS POSTED")
                        .font(.system(.caption, design: .rounded).weight(.heavy))
                        .tracking(1.5)
                        .foregroundStyle(P.muted)
                        .padding(16)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(ctx.segments) { segmentView($0) }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 18)
                }
            }
        }
        .background(
            LinearGradient(colors: [P.plateTop, P.plateBottom], startPoint: .top, endPoint: .bottom)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(P.edge, lineWidth: 1.5))
        .overlay(alignment: .topLeading) { Rivet().padding(5) }
        .overlay(alignment: .topTrailing) { Rivet().padding(5) }
        .overlay(alignment: .bottomLeading) { Rivet().padding(6) }
        .overlay(alignment: .bottomTrailing) { Rivet().padding(6) }
        .shadow(color: .black.opacity(0.25), radius: 6, x: 0, y: 3)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                ctx.toggleCard()
            } label: {
                HStack(spacing: 10) {
                    // A yellow engraved-label plate for the schedule name.
                    Text(ctx.name)
                        .font(.system(.headline, design: .rounded).weight(.heavy))
                        .textCase(.uppercase)
                        .tracking(1.5)
                        .foregroundStyle(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(P.yellow, in: RoundedRectangle(cornerRadius: 4))
                    if !ctx.isExpanded {
                        Text(ctx.countLabel)
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(P.muted)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            MaintenanceControls(ctx: ctx, tint: P.text)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func segmentView(_ seg: MaintenanceSegment) -> some View {
        let collapsed = ctx.isSegmentCollapsed(seg)
        return MaintenanceDropZone(onDrop: { ctx.dropOnSegment($0, seg.segment) }) { targeted in
            VStack(alignment: .leading, spacing: 8) {
                Button { ctx.toggleSegment(seg) } label: {
                    HStack(spacing: 8) {
                        Text(seg.title)
                            .font(.system(.caption, design: .rounded).weight(.heavy))
                            .textCase(.uppercase)
                            .tracking(1.5)
                            .foregroundStyle(P.text)
                        if let section = seg.segment {
                            Text(section.timeRangeLabel)
                                .font(.system(.caption2, design: .rounded).weight(.semibold))
                                .foregroundStyle(P.muted)
                        }
                        // An engraved groove running out to the edge of the plate.
                        Rectangle().fill(P.engraving).frame(height: 1.5)
                        Text("\(seg.items.count)")
                            .font(.system(.caption2, design: .rounded).weight(.heavy))
                            .foregroundStyle(P.muted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if collapsed {
                    if ctx.isSummaryLoading(seg) {
                        Text("···").foregroundStyle(P.muted)
                    } else {
                        Text(ctx.summary(seg))
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(P.muted)
                            .lineLimit(2)
                    }
                } else {
                    HFlow(itemSpacing: 8, rowSpacing: 8) {
                        ForEach(seg.items) { tagView($0) }
                    }
                }
            }
            .padding(6)
            .background(targeted ? P.yellow.opacity(0.25) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
            .onAppear { ctx.segmentAppeared(seg) }
        }
    }

    /// A hanging maintenance tag: string hole at the left, red when flagged ("remove before flight").
    private func tagView(_ item: PlanItem) -> some View {
        let fill = item.isFlagged ? P.red : P.tag
        let ink = item.isFlagged ? Color.white : P.tagInk
        return HStack(spacing: 6) {
            Circle()
                .stroke(ink.opacity(0.55), lineWidth: 1.2)
                .frame(width: 7, height: 7)
            if let deadline = item.deadline {
                Text(deadline, format: .dateTime.hour().minute())
                    .font(.system(.caption2, design: .monospaced).weight(.bold))
                    .foregroundStyle(ink.opacity(0.75))
            }
            Text(item.title)
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(ink)
                .lineLimit(1)
            if !item.notes.isEmpty {
                Image(systemName: "note.text").font(.caption2).foregroundStyle(ink.opacity(0.6))
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 10)
        .padding(.vertical, 6)
        .background(fill, in: UnevenRoundedRectangle(
            topLeadingRadius: 10, bottomLeadingRadius: 10, bottomTrailingRadius: 4, topTrailingRadius: 4
        ))
        .overlay(
            UnevenRoundedRectangle(
                topLeadingRadius: 10, bottomLeadingRadius: 10, bottomTrailingRadius: 4, topTrailingRadius: 4
            )
            .stroke(.black.opacity(0.25), lineWidth: 0.75)
        )
        .shadow(color: .black.opacity(0.18), radius: 1.5, x: 0, y: 1)
        .maintenanceItem(item, ctx)
    }
}

// MARK: - Task Card

enum TaskCardPalette {
    static let backdrop = dyn(0xE6EFEE, 0x0C1312)
    static let card = dyn(0xFFFFFF, 0x16201F)
    static let accent = dyn(0x0F766E, 0x5EEAD4)
    static let headerFill = dyn(0x0F766E, 0x134E4A)
    static let text = dyn(0x10201E, 0xE6F2F0)
    static let muted = dyn(0x5B6F6C, 0x8FA6A2)
    static let flag = Color.orange
}

private struct TaskCardScheduleView: View {
    let ctx: MaintenanceCardContext

    private typealias P = TaskCardPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if ctx.isExpanded {
                if ctx.segments.isEmpty {
                    Text("No routines yet.")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(P.muted)
                        .padding(18)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(ctx.segments.enumerated()), id: \.element.id) { index, seg in
                            stepView(seg, isLast: index == ctx.segments.count - 1)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
                }
            }
        }
        .background(P.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.10), radius: 10, x: 0, y: 4)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                ctx.toggleCard()
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("TASK CARD")
                        .font(.system(.caption2, design: .rounded).weight(.bold))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.7))
                    HStack {
                        Text(ctx.name)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                        Spacer(minLength: 0)
                        if !ctx.isExpanded {
                            Text(ctx.countLabel)
                                .font(.system(.caption, design: .rounded))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            MaintenanceControls(ctx: ctx, tint: .white)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(P.headerFill)
    }

    /// One step on the rail: a numbered node, the segment's name and time, then its tasks.
    private func stepView(_ seg: MaintenanceSegment, isLast: Bool) -> some View {
        let collapsed = ctx.isSegmentCollapsed(seg)
        return MaintenanceDropZone(onDrop: { ctx.dropOnSegment($0, seg.segment) }) { targeted in
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 0) {
                    Circle()
                        .strokeBorder(P.accent, lineWidth: 3)
                        .background(Circle().fill(P.card))
                        .frame(width: 16, height: 16)
                        .padding(.top, 3)
                    if !isLast {
                        Rectangle().fill(P.accent.opacity(0.3)).frame(width: 2)
                    }
                }
                .frame(width: 16)

                VStack(alignment: .leading, spacing: 6) {
                    Button { ctx.toggleSegment(seg) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(seg.title)
                                .font(.system(.headline, design: .rounded))
                                .foregroundStyle(P.text)
                            if let section = seg.segment {
                                Text(section.timeRangeLabel)
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundStyle(P.muted)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: collapsed ? "chevron.right" : "chevron.down")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(P.muted)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if collapsed {
                        if ctx.isSummaryLoading(seg) {
                            Text("···").foregroundStyle(P.muted)
                        } else {
                            Text(ctx.summary(seg))
                                .font(.system(.caption, design: .rounded))
                                .foregroundStyle(P.muted)
                                .lineLimit(2)
                        }
                    } else {
                        ForEach(seg.items) { taskRow($0) }
                    }
                }
                .padding(.bottom, isLast ? 8 : 18)
            }
            .padding(6)
            .background(targeted ? P.accent.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 12))
            .onAppear { ctx.segmentAppeared(seg) }
        }
    }

    private func taskRow(_ item: PlanItem) -> some View {
        HStack(spacing: 10) {
            // An empty dashed "sign-off" bubble, as on a paper inspection card.
            Circle()
                .stroke(P.muted.opacity(0.7), style: StrokeStyle(lineWidth: 1.2, dash: [2.5, 2.5]))
                .frame(width: 16, height: 16)
            Text(item.title)
                .font(.system(.subheadline, design: .rounded).weight(.medium))
                .foregroundStyle(P.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            if item.isFlagged {
                Image(systemName: "flag.fill").font(.caption2).foregroundStyle(P.flag)
            }
            if !item.notes.isEmpty {
                Image(systemName: "note.text").font(.caption2).foregroundStyle(P.muted)
            }
            if let deadline = item.deadline {
                Text(deadline, format: .dateTime.hour().minute())
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(P.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(P.accent.opacity(0.12), in: Capsule())
            }
        }
        .padding(.vertical, 5)
        .maintenanceItem(item, ctx)
    }
}

// MARK: - Register (from the Figma Make concept)

enum RegisterPalette {
    static let page = dyn(0xF1EFE6, 0x0F1417)
    static let card = dyn(0xF7FAF9, 0x15222A)
    static let headerBand = dyn(0xE5EFEE, 0x1B2E37)
    static let segmentBand = dyn(0xEDF3F2, 0x182830)
    static let ink = dyn(0x172F38, 0xE6F0EF)
    static let codeInk = dyn(0x395963, 0x9CC3CC)
    static let secondary = dyn(0x48636B, 0x93AEB5)
    static let border = dyn(0xA4B6BA, 0x2E4650)
    static let divider = dyn(0xDCE6E6, 0x233840)
    static let chipOn = dyn(0x2E5B65, 0x6FD3C7)
    static let chipOnText = dyn(0xFFFFFF, 0x0F1417)
    static let chipOff = dyn(0x405F67, 0x7C9AA2)
    static let danger = dyn(0x863C31, 0xFF8C7A)
    static let field = dyn(0xFFFFFF, 0x0F1A20)
    static let fieldBorder = dyn(0x8A9FA3, 0x3C5560)
    static let selectedFill = dyn(0xD2E5E4, 0x24424A)
    static let disabledAmber = dyn(0xEBE1CD, 0x3A352A)
    static let navy = Color(red: 0x14 / 255, green: 0x2C / 255, blue: 0x36 / 255)
    static let navyLine = Color(red: 0x67 / 255, green: 0x8A / 255, blue: 0x98 / 255)
    static let navyText = Color(red: 0xBC / 255, green: 0xE0 / 255, blue: 0xE5 / 255)
    static let amber = Color(red: 0xF5 / 255, green: 0xBF / 255, blue: 0x62 / 255)
}

/// The blueprint-style banner above the schedule list (Register design only).
struct MaintenanceRegisterHero: View {
    let routineCount: Int
    let scheduleCount: Int
    let onNewRoutine: () -> Void

    private typealias P = RegisterPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "wrench")
                    .font(.footnote.weight(.semibold))
                    .frame(width: 32, height: 32)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(P.navyLine, lineWidth: 1))
                Text("GROUND OPERATIONS")
                    .font(CockpitStyle.mono(.caption, weight: .semibold))
                    .tracking(1.5)
            }
            .foregroundStyle(P.navyText)
            .padding(.bottom, 14)

            Text("Maintenance")
                .font(.system(size: 38, weight: .bold))
                .tracking(-1.5)
                .foregroundStyle(.white)
            Text("Standing maintenance schedule")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(P.navyText)
                .padding(.top, 2)
            Text("Manage repeat work here. Check off each occurrence in Cockpit or Nav Log.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.92))
                .frame(maxWidth: 260, alignment: .leading)
                .padding(.top, 10)

            Rectangle().fill(P.navyLine).frame(height: 1).padding(.top, 18)
            HStack(spacing: 12) {
                Text(String(format: "%02d ROUTINES / %02d SCHEDULES", routineCount, scheduleCount))
                    .font(CockpitStyle.mono(.caption, weight: .semibold))
                    .foregroundStyle(P.navyText)
                    .lineLimit(2)
                Spacer(minLength: 0)
                Button(action: onNewRoutine) {
                    Label("New routine", systemImage: "plus")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color(red: 0.14, green: 0.13, blue: 0.08))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(P.amber, in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 12)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .topTrailing) {
                // Blueprint grid.
                Canvas { context, size in
                    var path = Path()
                    var x: CGFloat = 0
                    while x <= size.width { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)); x += 18 }
                    var y: CGFloat = 0
                    while y <= size.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)) ; y += 18 }
                    context.stroke(path, with: .color(P.navyLine.opacity(0.19)), lineWidth: 1)
                }
                // A faint aircraft plan view inside a registration circle.
                ZStack {
                    Circle().stroke(P.navyLine.opacity(0.7), lineWidth: 1).frame(width: 84, height: 84)
                    Image(systemName: "airplane")
                        .font(.system(size: 52, weight: .ultraLight))
                        .rotationEffect(.degrees(-90))
                }
                .foregroundStyle(P.navyLine)
                .opacity(0.5)
                .padding(.top, 20)
                .padding(.trailing, 14)
            }
            .background(P.navy)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(red: 0.2, green: 0.32, blue: 0.36), lineWidth: 1))
        .accessibilityElement(children: .contain)
    }
}

/// "SCHEDULE REGISTER ——— 7-DAY CYCLE" divider.
struct MaintenanceRegisterDivider: View {
    var body: some View {
        HStack(spacing: 12) {
            Text("SCHEDULE REGISTER")
            Rectangle().fill(RegisterPalette.border).frame(height: 1)
            Text("7-DAY CYCLE")
        }
        .font(CockpitStyle.mono(.caption, weight: .bold))
        .tracking(1)
        .foregroundStyle(RegisterPalette.ink)
        .accessibilityElement(children: .combine)
    }
}

private struct RegisterScheduleView: View {
    let ctx: MaintenanceCardContext

    private typealias P = RegisterPalette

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
                        .font(.subheadline)
                        .foregroundStyle(P.secondary)
                        .padding(14)
                } else {
                    ForEach(ctx.segments) { segmentView($0) }
                }
            }
        }
        .background(P.card)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(P.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.06), radius: 2, x: 0, y: 1)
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
                            .foregroundStyle(P.codeInk)
                        if !ctx.isExpanded {
                            Text("· \(ctx.countLabel)")
                                .font(CockpitStyle.mono(.caption))
                                .foregroundStyle(P.secondary)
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
                    .foregroundStyle(P.danger)
                    .accessibilityLabel("Delete \(ctx.name) schedule")
                }
                MaintenanceAddMenu(ctx: ctx) {
                    Image(systemName: "plus").font(.title3).frame(width: 44, height: 44)
                }
                .foregroundStyle(P.ink)
            }

            Text(ctx.name)
                .font(.title3.weight(.bold))
                .foregroundStyle(P.ink)
                .padding(.bottom, 8)

            HStack(spacing: 4) {
                ForEach(Self.days, id: \.0) { day, label in
                    let isOn = ctx.weekdays.contains(day)
                    Text(label)
                        .font(CockpitStyle.mono(.caption, weight: .semibold))
                        .foregroundStyle(isOn ? P.chipOnText : P.chipOff)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(isOn ? P.chipOn : Color.clear, in: RoundedRectangle(cornerRadius: 3))
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(isOn ? P.chipOn : P.border, lineWidth: 1))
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
        .background(P.headerBand)
        .overlay(alignment: .bottom) { Rectangle().fill(P.border.opacity(0.7)).frame(height: 1) }
    }

    private func segmentView(_ seg: MaintenanceSegment) -> some View {
        let collapsed = ctx.isSegmentCollapsed(seg)
        return MaintenanceDropZone(onDrop: { ctx.dropOnSegment($0, seg.segment) }) { targeted in
            VStack(alignment: .leading, spacing: 0) {
                Button { ctx.toggleSegment(seg) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(seg.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(P.ink)
                        Text(seg.segment?.timeRangeLabel ?? "Any time")
                            .font(CockpitStyle.mono(.caption))
                            .foregroundStyle(P.codeInk)
                        Spacer(minLength: 0)
                        if collapsed {
                            Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(P.secondary)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(P.segmentBand)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .top) { Rectangle().fill(P.divider).frame(height: 1) }
                .overlay(alignment: .bottom) { Rectangle().fill(P.divider).frame(height: 1) }

                if collapsed {
                    Group {
                        if ctx.isSummaryLoading(seg) {
                            Text("···")
                        } else {
                            Text(ctx.summary(seg)).lineLimit(2)
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(P.secondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                } else {
                    ForEach(seg.items) { row($0) }
                }
            }
            .background(targeted ? P.chipOn.opacity(0.15) : Color.clear)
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
            .foregroundStyle(P.codeInk)
            .frame(width: 52, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(P.ink)
                if !item.notes.isEmpty {
                    Text(item.notes)
                        .font(.subheadline)
                        .foregroundStyle(P.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if item.isFlagged {
                Image(systemName: "flag.fill").font(.footnote).foregroundStyle(P.ink)
                    .accessibilityLabel("Flagged")
            }
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(P.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 44)
        .overlay(alignment: .bottom) { Rectangle().fill(P.divider).frame(height: 1) }
        .maintenanceItem(item, ctx)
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
                    .background(CockpitStyle.background.opacity(0.35))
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
                    Text(item.notes)
                        .font(CockpitStyle.mono(.caption))
                        .foregroundStyle(CockpitStyle.muted)
                        .lineLimit(1)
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
                if style == .register {
                    MaintenanceRegisterHero(routineCount: 7, scheduleCount: 4, onNewRoutine: {})
                    MaintenanceRegisterDivider()
                } else if style == .registerPaper {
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

/// The whole Maintenance tab locked to one style. A throwaway defaults suite stands in for the
/// app's, so previewing never changes the style picked in Settings.
@MainActor
private func maintenanceTabPreview(_ style: MaintenanceStyle) -> some View {
    let defaults = UserDefaults(suiteName: "MaintenancePreview.\(style.rawValue)") ?? .standard
    defaults.set(style.rawValue, forKey: AppStorageKeys.maintenanceStyle.rawValue)
    return RoutineView()
        .injectMockServices()
        .modelContainer(try! ModelContainer.inMemorySampleContainer())
        .defaultAppStorage(defaults)
}

#Preview("Cards: Logbook") { MaintenanceCardPreview(style: .logbook) }
#Preview("Cards: Placard") { MaintenanceCardPreview(style: .placard) }
#Preview("Cards: Task Card") { MaintenanceCardPreview(style: .taskCard) }
#Preview("Cards: Register (Figma)") { MaintenanceCardPreview(style: .register) }
#Preview("Cards: Register (Paper)") { MaintenanceCardPreview(style: .registerPaper) }

#Preview("Tab: Paper") { maintenanceTabPreview(.paper) }
#Preview("Tab: Logbook") { maintenanceTabPreview(.logbook) }
#Preview("Tab: Placard") { maintenanceTabPreview(.placard) }
#Preview("Tab: Task Card") { maintenanceTabPreview(.taskCard) }
#Preview("Tab: Register (Figma)") { maintenanceTabPreview(.register) }
#Preview("Tab: Register (Paper)") { maintenanceTabPreview(.registerPaper) }

#endif
