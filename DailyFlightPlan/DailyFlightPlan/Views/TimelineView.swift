//
//  TimelineView.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData

struct TimelineView: View {

    /// Set when embedded inline as a tab; nil means sheet mode (uses environment dismiss).
    var onDismiss: (() -> Void)? = nil

    /// Timeline-only search (not part of the shared `FilterSheetView`) — a minimal field toggled
    /// by its own toolbar button, filtering this view in real time as you type.
    @State private var searchText: String = ""
    @State private var isShowingSearch = false
    @FocusState private var isSearchFieldFocused: Bool

    @Query(filter: #Predicate<PlanItem> { $0.isTemplate == false }, sort: \PlanItem.date)
    private var allItems: [PlanItem]

    @Environment(\.dismiss) private var envDismiss
    @Environment(\.categorySelectionService) private var categorySelectionService
    @Environment(\.modelContext) private var modelContext

    @State private var itemToEdit: PlanItem? = nil
    @State private var addItemRequest: AddItemRequest? = nil

    private struct AddItemRequest: Identifiable {
        let date: Date
        let section: DaySection?
        var id: String { "\(date)|\(section?.rawValue ?? "open")" }
    }

    private func handleDismiss() {
        if let onDismiss { onDismiss() } else { envDismiss() }
    }

    @AppStorage(AppStorageKeys.showFlaggedOnly.rawValue) private var showFlaggedOnly: Bool = false
    @AppStorage(AppStorageKeys.showMissedOnly.rawValue) private var showMissedOnly: Bool = false
    @AppStorage(AppStorageKeys.navLogShowCompleted.rawValue) private var showCompleted: Bool = true
    @AppStorage(AppStorageKeys.navLogShowUpcoming.rawValue) private var showUpcoming: Bool = true
    @AppStorage(AppStorageKeys.navLogShowCanceled.rawValue) private var showCanceled: Bool = true
    @AppStorage(AppStorageKeys.navLogShowRoutine.rawValue) private var showRoutine: Bool = true

    /// How many days of history/future are currently loaded, in each direction from today.
    /// Grows in weekly increments as the user scrolls toward either edge.
    @State private var pastDaysWindow: Int = 7
    @State private var futureDaysWindow: Int = 7
    /// False until the first scroll to today has settled, so edge-triggered loading doesn't fire
    /// for the oldest card that's briefly on screen at launch.
    @State private var didInitialScroll = false
    /// Collapsed days and segments, kept here so they survive cards being recycled by the lazy stack.
    @State private var collapsed: Set<String> = []

    private let calendar = Calendar.current
    private var today: Date { calendar.startOfDay(for: .now) }

    /// `searchText` with whitespace trimmed — matches `matchingSearchText(_:)`'s own trimming
    /// (used by Day/Routine), so whitespace-only input is treated as "no query" everywhere, not
    /// just where that shared extension is called directly. Without this, entering only spaces
    /// would leave Day/Routine unfiltered while Timeline switched to an empty search-results
    /// screen and disabled "Go to Today".
    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var minLoadedDate: Date {
        calendar.date(byAdding: .day, value: -pastDaysWindow, to: today) ?? today
    }

    private var maxLoadedDate: Date {
        calendar.date(byAdding: .day, value: futureDaysWindow, to: today) ?? today
    }

    private var filteredItems: [PlanItem] {
        let windowed = allItems.filter { item in
            let day = calendar.startOfDay(for: item.date)
            guard day >= minLoadedDate && day <= maxLoadedDate else { return false }
            // Future dates never show routine instances — routines could still change before then.
            return day <= today || item.template == nil
        }
        let filtered = windowed.matchingTimelineFilters(
            showFlaggedOnly: showFlaggedOnly, showMissedOnly: showMissedOnly,
            showCompleted: showCompleted, showUpcoming: showUpcoming,
            showCanceled: showCanceled, showRoutine: showRoutine, isMissed: isMissed
        )
        return categorySelectionService?.filterItems(filtered) ?? filtered
    }

    /// Today and every loaded future day always get a section — even empty ones — so each has its
    /// "Add item" affordance. Past days stay sparse: a section only appears if it actually has
    /// items, so an empty history window doesn't turn into a wall of "Nothing planned" rows.
    private var groupedByDate: [(date: Date, items: [PlanItem])] {
        var dict = Dictionary(grouping: filteredItems) { calendar.startOfDay(for: $0.date) }
        for offset in 0...futureDaysWindow {
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            if dict[date] == nil { dict[date] = [] }
        }
        return dict.keys.sorted().map { date in (date: date, items: dict[date]!) }
    }

    /// Searches by title and notes across *every* loaded-or-not date — unlike the grouped list,
    /// this deliberately ignores `minLoadedDate`/`maxLoadedDate` since search is meant to reach
    /// the whole history/future, not just the currently pre-cached window. Runs as a fresh
    /// `FetchDescriptor` against the store (with the text match pushed down via
    /// `localizedStandardContains`, not `allItems.filter` in memory) so search performance and
    /// memory use don't scale with total item count as the database grows over time — only
    /// `allItems` (the day-windowed browsing view) still holds everything matching `isTemplate ==
    /// false` in memory; see the implementation plan for that remaining scaling concern.
    private var searchResults: [PlanItem] {
        let query = trimmedSearchText
        guard !query.isEmpty else { return [] }
        // Same future-instance guard as `filteredItems` (line 60), expressed as `date < tomorrow`
        // since #Predicate can't call `calendar.startOfDay` — a plain Date comparison computed
        // outside the predicate. Without this, a materialized recurring instance dated in the
        // future (possible via multi-device clock/timezone skew during CloudKit sync) would be
        // hidden while browsing but resurface here if it happened to match the search text.
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let predicate = #Predicate<PlanItem> { item in
            item.isTemplate == false
            && (item.date < tomorrow || item.template == nil)
            && (item.title.localizedStandardContains(query) || item.notes.localizedStandardContains(query))
        }
        let descriptor = FetchDescriptor<PlanItem>(predicate: predicate, sortBy: [SortDescriptor(\.date)])
        let matched = (try? modelContext.fetch(descriptor)) ?? []
        let filtered = matched.matchingTimelineFilters(
            showFlaggedOnly: showFlaggedOnly, showMissedOnly: showMissedOnly,
            showCompleted: showCompleted, showUpcoming: showUpcoming,
            showCanceled: showCanceled, showRoutine: showRoutine, isMissed: isMissed
        )
        return categorySelectionService?.filterItems(filtered) ?? filtered
    }

    /// Pending item whose deadline, day-section window, or entire day has already passed.
    private func isMissed(_ item: PlanItem) -> Bool {
        guard item.status == .pending else { return false }
        let day = calendar.startOfDay(for: item.date)
        guard day <= today else { return false }
        if let deadline = item.deadline { return deadline < Date.now }
        if day < today { return true }
        guard let section = item.daySection,
              let sectionEnd = calendar.date(
                  bySettingHour: section.endHour, minute: 59, second: 59, of: Date.now
              ) else { return false }
        return sectionEnd < Date.now
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                // Computed once per render — `groupedByDate` re-filters/re-groups `allItems` on
                // every access since Swift computed properties aren't memoized.
                let isSearching = !trimmedSearchText.isEmpty
                let groups = isSearching ? [] : groupedByDate
                let results = isSearching ? searchResults : []
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        if !isSearching {
                            ForEach(groups, id: \.date) { group in
                                NavLogDayCard(
                                    date: group.date,
                                    items: group.items,
                                    canAdd: group.date >= today,
                                    collapsed: $collapsed,
                                    onAdd: { section in
                                        addItemRequest = AddItemRequest(date: group.date, section: section)
                                    },
                                    onEdit: { itemToEdit = $0 }
                                )
                                .id(group.date)
                                .onAppear {
                                    // Wait for the initial scroll to today: until then the oldest
                                    // card is on screen, which isn't a real scroll-to-edge event.
                                    guard didInitialScroll, groups.count > 1 else { return }
                                    if group.date == groups.first?.date {
                                        pastDaysWindow += 7
                                    }
                                    if group.date == groups.last?.date {
                                        futureDaysWindow += 7
                                    }
                                }
                            }
                        } else if results.isEmpty {
                            ContentUnavailableView.search(text: searchText)
                        } else {
                            VStack(spacing: 0) {
                                ForEach(results) { item in
                                    NavLogItemRow(item: item, showDate: true) { itemToEdit = item }
                                        .overlay(alignment: .bottom) {
                                            Rectangle().fill(CockpitStyle.border.opacity(0.25)).frame(height: 1)
                                        }
                                }
                            }
                            .cockpitCard()
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    // Room for the tab bar over the last card.
                    .padding(.bottom, 60)
                }
                .scrollDismissesKeyboard(.interactively)
                .background { CockpitStyle.background.ignoresSafeArea() }
                .safeAreaInset(edge: .top, spacing: 0) {
                    VStack(spacing: 0) {
                        NavLogHeader(
                            rangeStart: minLoadedDate,
                            rangeEnd: maxLoadedDate,
                            visibleCount: isSearching ? results.count : filteredItems.count,
                            openCount: (isSearching ? results : filteredItems).filter { $0.status == .pending }.count,
                            isSearching: isSearching,
                            isTodayDisabled: isSearching,
                            onToday: { withAnimation { proxy.scrollTo(today, anchor: .top) } }
                        )
                        if isShowingSearch {
                            InlineSearchField(text: $searchText, isFocused: $isSearchFieldFocused)
                        }
                    }
                }
                .sheet(item: $itemToEdit) { item in ItemFormRouter(item: item) }
                .sheet(item: $addItemRequest) { request in
                    ItemFormRouter(date: request.date, section: request.section)
                }
                .navigationTitle("")
                .inlineNavigationTitle()
                .toolbar {
                    if onDismiss == nil {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Done") { handleDismiss() }
                        }
                    }
                    ToolbarItem(placement: .trailingBar) {
                        SearchToggleButton(
                            isShowingSearch: $isShowingSearch, searchText: $searchText,
                            isFocused: $isSearchFieldFocused
                        )
                    }
                    ToolbarItem(placement: .trailingBar) {
                        NavLogViewMenu()
                    }
                    ToolbarItem(placement: .trailingBar) {
                        FilterToolbarButton(activeTab: .timeline)
                    }
                }
                #if os(iOS)
                .toolbarBackgroundVisibility(.hidden, for: .navigationBar, .tabBar)
                #endif
                .onAppear {
                    proxy.scrollTo(today, anchor: .top)
                }
                .task {
                    // Let the first scroll to today settle before edge-triggered loading starts.
                    try? await Task.sleep(for: .milliseconds(400))
                    didInitialScroll = true
                }
            }
        }
        .tint(CockpitStyle.ink)
    }
}

#if DEBUG

#Preview {
    TimelineView()
        .injectMockServices()
        .modelContainer(try! ModelContainer.inMemorySampleContainer())
}

#endif 
