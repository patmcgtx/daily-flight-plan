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

    /// Which schedule-card design to draw. Chosen per platform so macOS can get its own later.
    private let maintenanceStyle = MaintenanceStyle.current

    @State private var itemToEdit: PlanItem?
    @State private var addingRoutine: RoutineAddRequest?
    @State private var isShowingExport = false
    @State private var isPickingCustomSection = false
    @State private var pendingWeekdays: Set<Locale.Weekday>?
    @State private var sectionToDelete: (title: String, pattern: Set<Locale.Weekday>)?
    @State private var collapsedCards: Set<String> = []
    @State private var collapsedSegments: Set<String> = []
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
                    if let service = categorySelectionService, service.hasSelectedCategories {
                        ContextHeaderRow(
                            names: Array(service.selectedNames),
                            matchAll: service.filterMode == .matchAll,
                            clearLabel: "Clear context filter",
                            clearHint: "Removes the context filter only; search and Flagged Only stay on"
                        )
                    }
                    if isScheduleVisible(Self.everyDay) {
                        scheduleCard("Every Day", pattern: Self.everyDay, isDeletable: false, code: "MX-01")
                    }
                    if isScheduleVisible(Self.weekdays) {
                        scheduleCard("Weekdays", pattern: Self.weekdays, isDeletable: false, code: "MX-02")
                    }
                    if isScheduleVisible(Self.weekends) {
                        scheduleCard("Weekends", pattern: Self.weekends, isDeletable: false, code: "MX-03")
                    }

                    // Codes are numbered over all custom groups so they stay stable while filtering.
                    ForEach(Array(sortedCustomGroups.enumerated()), id: \.element.key) { index, group in
                        if isScheduleVisible(group.pattern) {
                            scheduleCard(group.name, pattern: group.pattern, isDeletable: true, code: String(format: "MX-C%02d", index + 1))
                        }
                    }

                    if isFiltering && visibleScheduleCount == 0 {
                        ContentUnavailableView.search
                            .padding(.top, 40)
                    }
                }
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .background { maintenanceStyle.background.ignoresSafeArea() }
            // Pinned like the Nav Log's header, so "New routine" is always in reach.
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    if maintenanceStyle.hasHero {
                        MaintenanceRegisterPaperHero(
                            routineCount: filteredTemplates.count,
                            scheduleCount: visibleScheduleCount,
                            onNewRoutine: { addingRoutine = RoutineAddRequest(weekdays: Self.everyDay, section: nil) }
                        )
                    }
                    if isShowingSearch {
                        InlineSearchField(text: $searchText, isFocused: $isSearchFieldFocused)
                    }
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
                    CategoriesToolbarButton()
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
    
    private func scheduleCard(_ name: String, pattern: Set<Locale.Weekday>, isDeletable: Bool, code: String) -> some View {
        styledScheduleCard(name, pattern: pattern, isDeletable: isDeletable, code: code)
    }

    /// Hands the data and actions to the schedule card design for the current platform
    /// (`MaintenanceStyle.current`, drawn in `MaintenanceStyles.swift`).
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

    // MARK: Segment card

    private struct RoutineAddRequest {
        let weekdays: Set<Locale.Weekday>
        let section: DaySection?
    }

    private func segmentKey(cardName: String, entry: SegmentGroup) -> String {
        "\(cardName)|\(entry.id)"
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
        let matched = routineFilter.apply(to: templates)
        return categorySelectionService?.filterItems(matched) ?? matched
    }

    /// Whether search, flagged-only, or a category selection is narrowing the list.
    private var routineFilter: RoutineFilter {
        RoutineFilter(
            searchText: searchText,
            showFlaggedOnly: showFlaggedOnly,
            hasSelectedCategories: categorySelectionService?.hasSelectedCategories ?? false
        )
    }

    private var isFiltering: Bool { routineFilter.isActive }

    private func isScheduleVisible(_ pattern: Set<Locale.Weekday>) -> Bool {
        routineFilter.isScheduleVisible(matchingCount: items(for: pattern).count)
    }

    private var visibleScheduleCount: Int {
        let patterns = Self.presets + sortedCustomGroups.map(\.pattern)
        return patterns.filter(isScheduleVisible).count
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
