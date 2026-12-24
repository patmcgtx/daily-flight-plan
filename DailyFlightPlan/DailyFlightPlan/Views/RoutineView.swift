//
//  RoutineView.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData
import Flow
import FoundationModels

struct RoutineView: View {

    @Query(filter: #Predicate<PlanItem> { $0.isTemplate == true }, sort: \PlanItem.title)
    private var templates: [PlanItem]

    @Environment(\.modelContext) private var modelContext
    @Environment(\.categorySelectionService) private var categorySelectionService: CategorySelectionService?

    @AppStorage(AppStorageKeys.showFlaggedOnly.rawValue)
    private var showFlaggedOnly: Bool = false

    /// Routine-only search (not part of the shared `FilterSheetView`) — a minimal field toggled
    /// by its own toolbar button, filtering templates in real time as you type.
    @State private var searchText: String = ""
    @State private var isShowingSearch = false
    @FocusState private var isSearchFieldFocused: Bool

    @AppStorage(AppStorageKeys.maintenanceStyle.rawValue)
    private var maintenanceStyle: MaintenanceStyle = .paper

    @State private var itemToEdit: PlanItem?
    @State private var addingRoutine: RoutineAddRequest?
    @State private var isShowingExport = false
    @State private var isPickingCustomSection = false
    @State private var pendingWeekdays: Set<Locale.Weekday>?
    @State private var sectionToDelete: (title: String, pattern: Set<Locale.Weekday>)?
    @State private var collapsedCards: Set<String> = []
    @State private var collapsedSegments: Set<String> = []
    @State private var dropTargetedSegmentKey: String? = nil
    @State private var segmentSummaries: [String: String] = [:]
    @State private var loadingSummarySegments: Set<String> = []
    @State private var summaryTasks: [String: Task<Void, Never>] = [:]
    
    private static let everyDay: Set<Locale.Weekday> = [
        .sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday
    ]
    private static let weekdays: Set<Locale.Weekday> = [
        .monday, .tuesday, .wednesday, .thursday, .friday
    ]
    private static let weekends: Set<Locale.Weekday> = [.saturday, .sunday]
    private static let presets: [Set<Locale.Weekday>] = [everyDay, weekdays, weekends]
    
    // Weekday ordering and display names (Sun-first)
    private static let weekdayInfo: [(Locale.Weekday, String)] = [
        (.sunday, "Sun"), (.monday, "Mon"), (.tuesday, "Tue"),
        (.wednesday, "Wed"), (.thursday, "Thu"), (.friday, "Fri"), (.saturday, "Sat")
    ]
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: maintenanceStyle.cardSpacing) {
                    if maintenanceStyle == .register {
                        MaintenanceRegisterHero(
                            routineCount: templates.count,
                            scheduleCount: 3 + sortedCustomGroups.count,
                            onNewRoutine: { addingRoutine = RoutineAddRequest(weekdays: Self.everyDay, section: nil) }
                        )
                        MaintenanceRegisterDivider()
                    } else if maintenanceStyle == .registerPaper {
                        MaintenanceRegisterPaperHero(
                            routineCount: templates.count,
                            scheduleCount: 3 + sortedCustomGroups.count,
                            onNewRoutine: { addingRoutine = RoutineAddRequest(weekdays: Self.everyDay, section: nil) }
                        )
                        MaintenanceRegisterPaperDivider()
                    }
                    scheduleCard("Every Day", pattern: Self.everyDay, isDeletable: false, code: "MX-01")
                    scheduleCard("Weekdays", pattern: Self.weekdays, isDeletable: false, code: "MX-02")
                    scheduleCard("Weekends", pattern: Self.weekends, isDeletable: false, code: "MX-03")
                    
                    ForEach(Array(sortedCustomGroups.enumerated()), id: \.element.key) { index, group in
                        scheduleCard(group.name, pattern: group.pattern, isDeletable: true, code: String(format: "MX-C%02d", index + 1))
                    }
                }
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .background { maintenanceStyle.background.ignoresSafeArea() }
            .safeAreaInset(edge: .top) {
                if isShowingSearch {
                    InlineSearchField(text: $searchText, isFocused: $isSearchFieldFocused)
                }
            }
            .navigationTitle(maintenanceStyle.hasHero ? "" : "Maintenance")
            .toolbar {
                ToolbarItem(placement: .trailingBar) {
                    SearchToggleButton(
                        isShowingSearch: $isShowingSearch, searchText: $searchText,
                        isFocused: $isSearchFieldFocused
                    )
                }
                ToolbarItem(placement: .trailingBar) {
                    FilterToolbarButton(activeTab: .routines)
                }
                ToolbarItem(placement: .trailingBar) {
                    Button {
                        isShowingExport = true
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Export Routines")
                }
            }
            #if os(iOS)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar, .tabBar)
            #endif
        }
        .tint(maintenanceStyle.tint)
        .overlay(alignment: .bottomTrailing) {
            Button {
                isPickingCustomSection = true
            } label: {
                Image(systemName: "plus.rectangle.portrait")
                    .font(.title2)
            }
            .buttonStyle(.glass)
            .frame(width: 52, height: 52)
            .clipShape(Circle())
            .padding(.trailing, 16)
            .padding(.bottom, 16)
            .accessibilityLabel("Add Section")
        }
        .sheet(item: $itemToEdit) { item in
            ItemFormRouter(item: item)
        }
        .sheet(isPresented: $isShowingExport) {
            MarkdownExportView(title: "Export Routine", markdown: RoutineMarkdownExporter.export(templates: templates))
        }
        .sheet(isPresented: Binding(
            get: { addingRoutine != nil },
            set: { if !$0 { addingRoutine = nil } }
        )) {
            if let request = addingRoutine {
                ItemFormRouter(templateWeekdays: request.weekdays, section: request.section)
            }
        }
        .sheet(isPresented: $isPickingCustomSection, onDismiss: {
            if let days = pendingWeekdays {
                pendingWeekdays = nil
                Task { @MainActor in
                    // Brief pause lets the first sheet fully dismiss before the next appears
                    try? await Task.sleep(for: .milliseconds(50))
                    addingRoutine = RoutineAddRequest(weekdays: days, section: nil)
                }
            }
        }) {
            let existingPatterns = Self.presets + sortedCustomGroups.map(\.pattern)
            WeekdayPickerSheet(existingPatterns: existingPatterns) { days in
                pendingWeekdays = days
                isPickingCustomSection = false
            }
        }
        .onChange(of: templatesSignature) { _, _ in
            clearAllSegmentSummaries()
        }
        .confirmationDialog(
            "Delete \"\(sectionToDelete?.title ?? "")\"?",
            isPresented: Binding(
                get: { sectionToDelete != nil },
                set: { if !$0 { sectionToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete All Routines in Section", role: .destructive) {
                if let pattern = sectionToDelete?.pattern {
                    deleteSection(pattern: pattern)
                }
                sectionToDelete = nil
            }
            Button("Cancel", role: .cancel) { sectionToDelete = nil }
        } message: {
            Text("All routines in this section will be deleted. Past completions will be kept as standalone items.")
        }
    }
    
    // MARK: Schedule card
    
    @ViewBuilder
    private func scheduleCard(_ name: String, pattern: Set<Locale.Weekday>, isDeletable: Bool, code: String) -> some View {
        if maintenanceStyle == .paper {
            paperScheduleCard(name, pattern: pattern, isDeletable: isDeletable)
        } else {
            styledScheduleCard(name, pattern: pattern, isDeletable: isDeletable, code: code)
        }
    }

    /// Hands the data and actions to one of the prototype designs in `MaintenanceStyles.swift`.
    private func styledScheduleCard(_ name: String, pattern: Set<Locale.Weekday>, isDeletable: Bool, code: String) -> some View {
        func key(_ entry: SegmentGroup) -> String { segmentKey(cardName: name, entry: entry) }
        let context = MaintenanceCardContext(
            name: name,
            code: code,
            weekdays: pattern,
            totalItems: items(for: pattern).count,
            isDeletable: isDeletable,
            isExpanded: !collapsedCards.contains(name),
            segments: sortedSegments(for: pattern).filter { !$0.items.isEmpty },
            toggleCard: {
                withAnimation(.spring(duration: 0.3)) {
                    if collapsedCards.contains(name) {
                        collapsedCards.remove(name)
                    } else {
                        collapsedCards.insert(name)
                    }
                }
            },
            add: { section in addingRoutine = RoutineAddRequest(weekdays: pattern, section: section) },
            deleteCard: { sectionToDelete = (name, pattern) },
            edit: { itemToEdit = $0 },
            delete: { deleteTemplate($0) },
            dropOnCard: { reassign(uuidString: $0, to: pattern) },
            dropOnSegment: { reassignSegment(uuidString: $0, to: $1, pattern: pattern) },
            isSegmentCollapsed: { collapsedSegments.contains(key($0)) },
            toggleSegment: { entry in
                withAnimation(.spring(duration: 0.3)) {
                    if collapsedSegments.contains(key(entry)) {
                        collapsedSegments.remove(key(entry))
                    } else {
                        collapsedSegments.insert(key(entry))
                    }
                }
            },
            summary: { segmentSummaries[key($0)] ?? quickSummary(for: $0) },
            isSummaryLoading: { loadingSummarySegments.contains(key($0)) && segmentSummaries[key($0)] == nil },
            segmentAppeared: { entry in
                if !entry.items.isEmpty {
                    generateSegmentSummaryIfNeeded(key: key(entry), items: entry.items)
                }
            }
        )
        return MaintenanceScheduleCard(style: maintenanceStyle, ctx: context)
    }

    @ViewBuilder
    private func paperScheduleCard(_ name: String, pattern: Set<Locale.Weekday>, isDeletable: Bool) -> some View {
        let segments = sortedSegments(for: pattern).filter { !$0.items.isEmpty }
        let totalItems = items(for: pattern).count
        let isExpanded = !collapsedCards.contains(name)
        
        VStack(alignment: .leading, spacing: 0) {
            if isExpanded {
                Button {
                    withAnimation(.spring(duration: 0.3)) { _ = collapsedCards.insert(name) }
                } label: {
                    HStack(spacing: 12) {
                        Text(name)
                            .font(CockpitStyle.mono(.title2, weight: .bold))
                            .cockpitUppercase()
                            .foregroundStyle(CockpitStyle.ink.opacity(0.85))
                        Spacer()
                        // Empty segments are hidden, so this menu is how you add into any
                        // segment (including ones that don't currently show).
                        Menu {
                            ForEach(DaySection.allCases) { section in
                                Button(section.displayName) {
                                    addingRoutine = RoutineAddRequest(weekdays: pattern, section: section)
                                }
                            }
                            Divider()
                            Button("Open (no segment)") {
                                addingRoutine = RoutineAddRequest(weekdays: pattern, section: nil)
                            }
                        } label: {
                            Image(systemName: "plus")
                                .fontWeight(.semibold)
                                .frame(minWidth: 28, minHeight: 28)
                        }
                        .accessibilityLabel("Add Routine")
                        if isDeletable {
                            Button {
                                sectionToDelete = (name, pattern)
                            } label: {
                                Image(systemName: "trash")
                                    .frame(minWidth: 28, minHeight: 28)
                            }
                            .accessibilityLabel("Delete Section")
                            .foregroundStyle(CockpitStyle.muted)
                        }
                    }
                    .padding(16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Rectangle().fill(CockpitStyle.border).frame(height: 1)

                // Only segments that actually hold a routine are listed; the header's "+" menu
                // adds into any other segment.
                if segments.isEmpty {
                    Text("No routines yet.")
                        .font(CockpitStyle.mono(.subheadline))
                        .foregroundStyle(CockpitStyle.muted)
                        .padding(16)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(segments) { entry in
                            segmentCard(for: entry, cardName: name, pattern: pattern)
                        }
                    }
                    .padding(12)
                }
            } else {
                Button {
                    withAnimation(.spring(duration: 0.3)) { _ = collapsedCards.remove(name) }
                } label: {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(name)
                                .font(CockpitStyle.mono(.headline, weight: .bold))
                                .cockpitUppercase()
                                .foregroundStyle(CockpitStyle.ink)
                            Text(totalItems == 0 ? "No routines" : "\(totalItems) routine\(totalItems == 1 ? "" : "s")")
                                .font(CockpitStyle.mono(.caption))
                                .foregroundStyle(CockpitStyle.muted)
                        }
                        Spacer()
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .cockpitCard()
        .dropDestination(for: String.self) { dropped, _ in
            guard let uuidString = dropped.first else { return false }
            return reassign(uuidString: uuidString, to: pattern)
        }
    }

    // MARK: Routine pill
    
    @ViewBuilder
    private func routinePill(_ template: PlanItem) -> some View {
        Button { itemToEdit = template } label: {
            HStack(spacing: 4) {
                if let deadline = template.deadline {
                    Text(deadline, format: .dateTime.hour().minute())
                        .font(CockpitStyle.mono(.caption2))
                        .foregroundStyle(CockpitStyle.muted)
                }
                // Flagged routines get the highlighter treatment, as in the Cockpit.
                Text(template.title)
                    .font(CockpitStyle.mono(.subheadline, weight: .semibold))
                    .cockpitUppercase()
                    .lineLimit(1)
                    .foregroundStyle(template.isFlagged ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                    .padding(.horizontal, template.isFlagged ? 3 : 0)
                    .background(template.isFlagged ? CockpitStyle.highlighter.opacity(0.8) : Color.clear)
                if !template.notes.isEmpty {
                    Image(systemName: "note.text")
                        .font(.caption2)
                        .foregroundStyle(CockpitStyle.muted)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background { Rectangle().stroke(CockpitStyle.border, lineWidth: 1) }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button { itemToEdit = template } label: {
                Label("Edit", systemImage: "pencil")
            }
            Divider()
            Button("Delete", role: .destructive) { deleteTemplate(template) }
        }
        .draggable(template.uuid.uuidString)
    }
    
    // MARK: Segment card

    /// A collapsible card for one day-section's routines within a schedule card,
    /// styled to match the per-section cards on the Day view so "segment" reads
    /// the same across both screens.
    private struct RoutineAddRequest {
        let weekdays: Set<Locale.Weekday>
        let section: DaySection?
    }

    private func segmentKey(cardName: String, entry: SegmentGroup) -> String {
        "\(cardName)|\(entry.id)"
    }

    @ViewBuilder
    private func segmentCard(for entry: SegmentGroup, cardName: String, pattern: Set<Locale.Weekday>) -> some View {
        let deadlineItems = entry.items.filter { $0.deadline != nil }
        let pillItems = entry.items.filter { $0.deadline == nil }
        let total = entry.items.count
        let key = segmentKey(cardName: cardName, entry: entry)
        let isExpanded = !collapsedSegments.contains(key)

        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.spring(duration: 0.3)) {
                    if isExpanded {
                        collapsedSegments.insert(key)
                    } else {
                        collapsedSegments.remove(key)
                    }
                }
            } label: {
                segmentHeader(entry: entry, total: total, isExpanded: isExpanded, key: key)
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())
            .onAppear {
                if total > 0 {
                    generateSegmentSummaryIfNeeded(key: key, items: entry.items)
                }
            }

            if isExpanded {
                Rectangle().fill(CockpitStyle.border).frame(height: 1)

                Button {
                    addingRoutine = RoutineAddRequest(weekdays: pattern, section: entry.segment)
                } label: {
                    Label("Add item", systemImage: "plus")
                        .font(CockpitStyle.mono(.caption, weight: .semibold))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.ink)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 2)
                }
                .buttonStyle(.plain)

                if total == 0 {
                    Text("No routines yet.")
                        .font(CockpitStyle.mono(.subheadline))
                        .foregroundStyle(CockpitStyle.muted)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        if !deadlineItems.isEmpty {
                            VStack(spacing: 0) {
                                ForEach(deadlineItems) { template in
                                    routineDeadlineRow(template)
                                    if template.id != deadlineItems.last?.id {
                                        Rectangle().fill(CockpitStyle.border.opacity(0.25)).frame(height: 1)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                        if !pillItems.isEmpty {
                            HFlow(itemSpacing: 6, rowSpacing: 6) {
                                ForEach(pillItems) { template in
                                    routinePill(template)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, deadlineItems.isEmpty ? 10 : 6)
                            .padding(.bottom, 10)
                        } else {
                            Spacer(minLength: 6)
                        }
                    }
                }
            }
        }
        .cockpitCard(
            borderColor: dropTargetedSegmentKey == key ? CockpitStyle.highlighter : CockpitStyle.border,
            lineWidth: dropTargetedSegmentKey == key ? 3 : 1,
            shadow: false
        )
        .dropDestination(for: String.self) { dropped, _ in
            guard let uuidString = dropped.first else { return false }
            return reassignSegment(uuidString: uuidString, to: entry.segment, pattern: pattern)
        } isTargeted: { targeted in
            dropTargetedSegmentKey = targeted ? key : nil
        }
        .animation(.easeInOut(duration: 0.15), value: dropTargetedSegmentKey == key)
    }

    private func segmentHeader(entry: SegmentGroup, total: Int, isExpanded: Bool, key: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text(entry.segment?.displayName ?? "Open")
                        .font(CockpitStyle.mono(isExpanded ? .headline : .subheadline, weight: .bold))
                        .cockpitUppercase()
                        .foregroundStyle(CockpitStyle.ink)
                    if let segment = entry.segment {
                        Text("·")
                            .font(CockpitStyle.mono(.caption))
                            .foregroundStyle(CockpitStyle.muted)
                        Text(segment.timeRangeLabel)
                            .font(CockpitStyle.mono(.caption))
                            .cockpitUppercase()
                            .foregroundStyle(CockpitStyle.muted)
                    }
                }
                if !isExpanded {
                    if total == 0 {
                        Text("No routines")
                            .font(CockpitStyle.mono(.caption))
                            .foregroundStyle(CockpitStyle.muted)
                    } else if let summary = segmentSummaries[key] {
                        Text(summary)
                            .font(CockpitStyle.mono(.caption))
                            .foregroundStyle(CockpitStyle.muted)
                            .lineLimit(2)
                    } else if loadingSummarySegments.contains(key) {
                        CockpitLoadingDots()
                    } else {
                        Text(quickSummary(for: entry))
                            .font(CockpitStyle.mono(.caption))
                            .foregroundStyle(CockpitStyle.muted)
                            .lineLimit(1)
                    }
                }
            }
            Spacer()
            if total > 0 {
                Text("\(total)")
                    .font(CockpitStyle.mono(.caption2, weight: .bold))
                    .foregroundStyle(CockpitStyle.muted)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    /// A deterministic, always-available preview of a segment's routines — shown until (or instead
    /// of, when the on-device model is unavailable e.g. in Simulator) the AI summary arrives.
    private func quickSummary(for entry: SegmentGroup) -> String {
        let deadlineItems = entry.items
            .filter { $0.deadline != nil }
            .sorted { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }
        let pillItems = entry.items.filter { $0.deadline == nil }

        var parts: [String] = []
        for item in deadlineItems where parts.count < 3 {
            if let dl = item.deadline {
                parts.append("\(item.title) \(dl.formatted(.dateTime.hour().minute()))")
            }
        }
        for item in pillItems where parts.count < 3 {
            parts.append(item.title)
        }

        var summary = parts.joined(separator: " · ")
        let remaining = entry.items.count - parts.count
        if remaining > 0 {
            summary += " +\(remaining) more"
        }
        return summary
    }

    // MARK: AI segment summaries

    /// A signature over all templates that changes whenever titles, sections, deadlines,
    /// or weekday patterns change — used to invalidate cached summaries reactively.
    private var templatesSignature: String {
        templates.map { item in
            "\(item.uuid)|\(item.title)|\(item.daySection?.rawValue ?? "")|\(item.deadline?.timeIntervalSinceReferenceDate ?? -1)|\(item.recurringWeekdays.map(\.rawValue).sorted())"
        }.joined(separator: ",")
    }

    private func clearAllSegmentSummaries() {
        summaryTasks.values.forEach { $0.cancel() }
        summaryTasks = [:]
        segmentSummaries = [:]
        loadingSummarySegments = []
    }

    /// Generate a one-line AI summary for a collapsed segment. Skips if already cached or in-flight.
    private func generateSegmentSummaryIfNeeded(key: String, items: [PlanItem]) {
        guard segmentSummaries[key] == nil, summaryTasks[key] == nil else { return }
        guard !items.isEmpty else { return }
        guard SystemLanguageModel.default.availability == .available else { return }

        loadingSummarySegments.insert(key)
        summaryTasks[key] = Task { @MainActor in
            defer {
                summaryTasks[key] = nil
                loadingSummarySegments.remove(key)
            }

            let session = LanguageModelSession(
                instructions: "Summarize listed routine items in under 10 words. Use very short phrases joined by · (middle dot). Be factual and concise. Output a single line only — no newlines, no bullet points, no lists."
            )

            let deadlineItems = items
                .filter { $0.deadline != nil }
                .sorted { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }
            var parts = deadlineItems.prefix(6).map { item in
                "\(item.title) at \(item.deadline!.formatted(.dateTime.hour().minute()))"
            }

            let pillItems = items.filter { $0.deadline == nil }
            for item in pillItems.prefix(6) {
                parts.append(item.title)
            }

            let prompt = parts.joined(separator: "; ")
            if let response = try? await session.respond(to: prompt) {
                segmentSummaries[key] = response.content
                    .components(separatedBy: .newlines)
                    .joined(separator: " · ")
                    .trimmingCharacters(in: .whitespaces)
            }
        }
    }
    
    @ViewBuilder
    private func routineDeadlineRow(_ template: PlanItem) -> some View {
        Button { itemToEdit = template } label: {
            HStack(spacing: 10) {
                if let deadline = template.deadline {
                    Text(deadline, format: .dateTime.hour().minute())
                        .font(CockpitStyle.mono(.caption))
                        .foregroundStyle(CockpitStyle.muted)
                        .frame(width: 64, alignment: .trailing)
                }
                Text(template.title)
                    .font(CockpitStyle.mono(.subheadline, weight: .semibold))
                    .cockpitUppercase()
                    .foregroundStyle(template.isFlagged ? CockpitStyle.inkOnHighlighter : CockpitStyle.ink)
                    .padding(.horizontal, template.isFlagged ? 3 : 0)
                    .background(template.isFlagged ? CockpitStyle.highlighter.opacity(0.8) : Color.clear)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !template.notes.isEmpty {
                    Image(systemName: "note.text").font(.caption2).foregroundStyle(CockpitStyle.muted)
                }
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button { itemToEdit = template } label: { Label("Edit", systemImage: "pencil") }
            Divider()
            Button("Delete", role: .destructive) { deleteTemplate(template) }
        }
        .draggable(template.uuid.uuidString)
    }
    
    // MARK: Data helpers
    
    private typealias SegmentGroup = MaintenanceSegment
    
    private func sortedSegments(for pattern: Set<Locale.Weekday>) -> [SegmentGroup] {
        var grouped: [DaySection?: [PlanItem]] = [:]
        for item in items(for: pattern) {
            if let section = item.daySection {
                grouped[section, default: []].append(item)
            } else if let deadline = item.deadline, let section = DaySection.containing(deadline) {
                grouped[section, default: []].append(item)
            } else {
                grouped[nil, default: []].append(item)
            }
        }
        // Sort within each group: timed items first by time, then alphabetically
        for key in grouped.keys {
            grouped[key]?.sort { a, b in
                switch (a.deadline, b.deadline) {
                case let (.some(da), .some(db)): return da < db
                case (.some, .none): return true
                case (.none, .some): return false
                case (.none, .none): return a.title.localizedCompare(b.title) == .orderedAscending
                }
            }
        }
        // Emit every DaySection in order (even empty ones, so each still gets its own
        // card with an "Add item" button); Open group only appears when it has items.
        var result = DaySection.allCases.map { section in
            SegmentGroup(segment: section, items: grouped[DaySection?.some(section)] ?? [])
        }
        if let openItems = grouped[nil], !openItems.isEmpty {
            result.append(SegmentGroup(segment: nil, items: openItems))
        }
        return result
    }
    
    /// Templates matching the search text, flagged-only toggle, and category selection — used
    /// everywhere templates are grouped for display. Drag/delete/rename actions still resolve
    /// against raw `templates` by UUID so they work regardless of the current filter.
    private var filteredTemplates: [PlanItem] {
        let matched = templates
            .matchingSearchText(searchText)
            .filter { !showFlaggedOnly || $0.isFlagged }
        return categorySelectionService?.filterItems(matched) ?? matched
    }

    /// Raw (unfiltered) templates for a weekday pattern — used by destructive section-level
    /// operations (`deleteSection`) so deleting a section while a search/flag/category filter is
    /// active still removes every routine in it, not just the currently-visible subset.
    private func allItems(for pattern: Set<Locale.Weekday>) -> [PlanItem] {
        templates.filter { Set($0.recurringWeekdays) == pattern }
    }

    private func items(for pattern: Set<Locale.Weekday>) -> [PlanItem] {
        filteredTemplates.filter { Set($0.recurringWeekdays) == pattern }
    }
    
    private struct CustomGroup {
        let key: String
        let name: String
        let pattern: Set<Locale.Weekday>
    }
    
    private var sortedCustomGroups: [CustomGroup] {
        var grouped: [String: Set<Locale.Weekday>] = [:]
        for template in templates {
            let days = Set(template.recurringWeekdays)
            guard !Self.presets.contains(days) && !days.isEmpty else { continue }
            let key = weekdayKey(days)
            grouped[key] = days
        }
        return grouped.keys.sorted().map { key in
            let pattern = grouped[key]!
            return CustomGroup(key: key, name: sectionTitle(for: pattern), pattern: pattern)
        }
    }
    
    private func weekdayKey(_ days: Set<Locale.Weekday>) -> String {
        days.compactMap { day in Self.weekdayInfo.firstIndex(where: { $0.0 == day }) }
            .sorted()
            .map(String.init)
            .joined()
    }
    
    private func sectionTitle(for days: Set<Locale.Weekday>) -> String {
        Self.weekdayInfo
            .filter { days.contains($0.0) }
            .map(\.1)
            .joined(separator: " · ")
    }
    
    @discardableResult
    private func reassign(uuidString: String, to pattern: Set<Locale.Weekday>) -> Bool {
        guard let uuid = UUID(uuidString: uuidString),
              let template = templates.first(where: { $0.uuid == uuid }),
              Set(template.recurringWeekdays) != pattern else { return false }
        template.recurringWeekdays = Array(pattern)
        try? modelContext.save()
        return true
    }

    /// Drops onto a specific day-segment card. Handles both same-card moves (just changes
    /// `daySection`) and cross-card drags landing directly on a segment (changes the weekday
    /// pattern too, in one motion) — the segment card sits in front of the schedule card's own
    /// drop target, so this is the only handler that fires when the drop lands inside a segment.
    @discardableResult
    private func reassignSegment(uuidString: String, to segment: DaySection?, pattern: Set<Locale.Weekday>) -> Bool {
        guard let uuid = UUID(uuidString: uuidString),
              let template = templates.first(where: { $0.uuid == uuid }) else { return false }
        let patternChanged = Set(template.recurringWeekdays) != pattern
        let segmentChanged = template.daySection != segment
        guard patternChanged || segmentChanged else { return false }
        withAnimation(.spring(duration: 0.3)) {
            template.recurringWeekdays = Array(pattern)
            template.daySection = segment
            template.deadline = nil
        }
        try? modelContext.save()
        return true
    }
    
    private func deleteSection(pattern: Set<Locale.Weekday>) {
        let templatesToDelete = allItems(for: pattern)
        guard !templatesToDelete.isEmpty else { return }
        for template in templatesToDelete {
            deleteTemplate(template, shouldSave: false)
        }
        try? modelContext.save()
    }
    
    private func deleteTemplate(_ template: PlanItem, shouldSave: Bool = true) {
        // Sever instances so they become standalone historical records
        for instance in template.instances ?? [] {
            instance.template = nil
        }
        modelContext.delete(template)
        if shouldSave {
            try? modelContext.save()
        }
    }
    
    // MARK: - Weekday picker sheet
    
    private struct WeekdayPickerSheet: View {
        
        @Environment(\.dismiss) private var dismiss
        
        let existingPatterns: [Set<Locale.Weekday>]
        let onConfirm: (Set<Locale.Weekday>) -> Void
        
        @State private var selected: Set<Locale.Weekday> = []
        
        private static let allWeekdays: [(Locale.Weekday, String)] = [
            (.sunday, "Su"), (.monday, "Mo"), (.tuesday, "Tu"),
            (.wednesday, "We"), (.thursday, "Th"), (.friday, "Fr"), (.saturday, "Sa")
        ]
        
        private var alreadyExists: Bool { existingPatterns.contains(selected) }
        private var isValid: Bool { !selected.isEmpty && !alreadyExists }
        
        var body: some View {
            NavigationStack {
                VStack(spacing: 24) {
                    Text("Choose which days this section repeats")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    
                    HStack(spacing: 8) {
                        ForEach(0..<Self.allWeekdays.count, id: \.self) { i in
                            let (weekday, abbrev) = Self.allWeekdays[i]
                            let isOn = selected.contains(weekday)
                            Button {
                                if isOn { selected.remove(weekday) } else { selected.insert(weekday) }
                            } label: {
                                Text(abbrev)
                                    .font(.caption.bold())
                                    .frame(width: 38, height: 38)
                                    .background(
                                        isOn ? Color.accentColor : Color.secondary.opacity(0.15),
                                        in: Circle()
                                    )
                                    .foregroundStyle(isOn ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    
                    if alreadyExists {
                        Text("A section with these days already exists.")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    
                    Spacer()
                }
                .padding(.top, 24)
                .navigationTitle("New Section")
                .inlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Next") { onConfirm(selected) }
                            .disabled(!isValid)
                    }
                }
            }
            .presentationDetents([.height(280)])
            .presentationDragIndicator(.visible)
        }
    }
    
}

#if DEBUG

#Preview {
    RoutineView()
        .injectMockServices()
        .modelContainer(try! ModelContainer.inMemorySampleContainer())
}

#endif
