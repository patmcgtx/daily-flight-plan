//
//  CockpitView.swift
//  DailyFlightPlan
//
// Design-sprint tab: identical functionality and layout to FlightPlanView, restyled with the
// "Cockpit" look (monospaced type, flat black borders, hard offset shadows, highlighter-yellow
// accents) — see Theming/CockpitStyle.swift. Flagged items are called out with a yellow
// highlighter behind the title instead of a flag icon.
import SwiftUI
import SwiftData
import Flow

struct CockpitView: View {

    var viewModel: DayViewModel
    var calendarEvents: [CalendarEvent] = []
    var reminderItems: [ReminderItem] = []
    var isDeletingData: Bool = false
    let onShowSettings: () -> Void
    let onShowImport: () -> Void

    @Query(filter: #Predicate<PlanItem> { $0.isTemplate == false })
    private var allItems: [PlanItem]

    /// Flight names and intentions, read here only for the Markdown export. The Flight Status
    /// card owns editing them.
    @Query private var days: [Day]

    @AppStorage(AppStorageKeys.showFlaggedOnly.rawValue)
    private var showFlaggedOnly: Bool = false

    @AppStorage(AppStorageKeys.showCompleted.rawValue)
    private var showCompleted: Bool = false

    @AppStorage(AppStorageKeys.showRecurring.rawValue)
    private var showRecurring: Bool = true

    @AppStorage(AppStorageKeys.showCalendarEvents.rawValue)
    private var showCalendarEvents: Bool = true

    @AppStorage(AppStorageKeys.showReminderItems.rawValue)
    private var showReminderItems: Bool = true

    @AppStorage(AppStorageKeys.showEmptySegments.rawValue)
    private var showEmptySegments: Bool = true

    @AppStorage(AppStorageKeys.theme.rawValue)
    private var theme: DFPTheme = .cupertino

    @Environment(\.categorySelectionService)
    private var categorySelectionService: CategorySelectionService?

    @Environment(\.modelContext) private var modelContext

    @State private var itemToEdit: PlanItem?
    @State private var addingToSection: DaySection? = nil
    @State private var addingItemForDate: Date? = nil
    @State private var isAddingItem = false
    @State private var expandedSections: Set<DaySection> = []
    @State private var isUpNextExpanded = true
    @State private var isPassedExpanded = true

    @State private var searchText: String = ""
    @State private var isShowingSearch = false
    @FocusState private var isSearchFieldFocused: Bool
    @State private var isShowingExport = false

    private var isFilterActive: Bool {
        showFlaggedOnly || showCompleted || !showRecurring
            || !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || (categorySelectionService?.hasSelectedCategories ?? false)
    }

    /// Search text or a narrowing filter (flagged only, categories) is limiting what's shown.
    private var isNarrowing: Bool {
        showFlaggedOnly
            || !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || (categorySelectionService?.hasSelectedCategories ?? false)
    }

    var body: some View {
        NavigationStack {
            dayContent(for: viewModel.selectedDate)
                .background {
                    CockpitStyle.background.ignoresSafeArea()
                }
                .safeAreaInset(edge: .top) {
                    if isShowingSearch {
                        InlineSearchField(
                            text: $searchText, isFocused: $isSearchFieldFocused,
                            onCancel: hideSearch
                        )
                    }
                }
                .inlineNavigationTitle()
                .toolbar {
                    // One compact leading control (rather than two buttons) frees toolbar width
                    // so the trailing items, including the View menu, aren't pushed into the
                    // system overflow menu.
                    ToolbarItem(placement: .leadingBar) {
                        Menu {
                            // Clickable alternative to the pull-down gesture; Cmd+F is wired up
                            // by the hidden button in the overlay below.
                            Button { revealSearch() } label: {
                                Label("Search", systemImage: "magnifyingglass")
                            }
                            Button { onShowSettings() } label: {
                                Label("Developer", systemImage: "hammer")
                            }
                            Button { onShowImport() } label: {
                                Label("Import", systemImage: "square.and.arrow.down")
                            }
                            Button { isShowingExport = true } label: {
                                Label("Export", systemImage: "square.and.arrow.up")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel("More")
                    }

                    ToolbarItemGroup(placement: .trailingBar) {
                        CockpitViewMenu(isPastDay: viewModel.isPastDay)

                        CategoriesToolbarButton()
                    }
                }
                #if os(iOS)
                .toolbarBackgroundVisibility(.hidden, for: .navigationBar, .tabBar)
                #endif
        }
        .tint(CockpitStyle.ink)
        .overlay(alignment: .bottomTrailing) {
            // A past day is a read-only report, so nothing can be added to it.
            if !viewModel.isPastDay {
                Button { isAddingItem = true } label: {
                    Image(systemName: "plus")
                        .font(.title2)
                }
                .buttonStyle(.glass)
                .tint(CockpitStyle.highlighter)
                .frame(width: 52, height: 52)
                .clipShape(Circle())
                .padding(.trailing, 16)
                .padding(.bottom, 16)
                .accessibilityLabel("Add Item")
            }
        }
        .overlay(alignment: .topLeading) {
            // Hidden button so Cmd+F reveals search for keyboard users (Mac, iPad). opacity(0)
            // keeps the shortcut active; hidden() would disable it. Same pattern as the tab
            // shortcuts in DayView.
            Button("") { revealSearch() }
                .keyboardShortcut("f", modifiers: .command)
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
        .environment(\.editItem) { item in itemToEdit = item }
        .sheet(isPresented: $isAddingItem) {
            ItemFormRouter(date: viewModel.selectedDate)
        }
        .sheet(isPresented: Binding(
            get: { addingToSection != nil },
            set: { if !$0 { addingToSection = nil; addingItemForDate = nil } }
        )) {
            if let section = addingToSection, let date = addingItemForDate {
                ItemFormRouter(date: date, section: section)
            }
        }
        .sheet(item: $itemToEdit) { item in ItemFormRouter(item: item) }
        .sheet(isPresented: $isShowingExport) {
            MarkdownExportView(
                title: "Export Day Plan",
                markdown: DayPlanMarkdownExporter.export(
                    items: exportItems(for: viewModel.selectedDate),
                    date: viewModel.selectedDate,
                    flightNumber: displayedFlightNumber(for: viewModel.selectedDate),
                    intention: existingDay(for: viewModel.selectedDate)?.intention ?? ""
                )
            )
        }
        .onAppear { initializeExpandedSections() }
        .onChange(of: viewModel.selectedDate) { initializeExpandedSections() }
        .onChange(of: filterKey) { applyFilterToExpandedSections() }
    }

    // MARK: - Day content

    // Day navigation here is via the arrow buttons in `dayLabel`, not swipe — a single
    // ScrollView (not `TabView(.page)`) is used instead of FlightPlanView's 3-page pager so the
    // system can unambiguously track scroll position for Liquid Glass bar transparency/blur. A
    // `TabView(.page)` wrapping multiple ScrollViews confuses that heuristic (see
    // UIViewController's `setContentScrollView(_:for:)` docs), which is what caused the glass
    // bars to show a static backdrop color instead of the day's content scrolling, blurred,
    // behind them.

    @ViewBuilder
    private func dayContent(for date: Date) -> some View {
        let isSelectedDate = Calendar.current.isDate(date, inSameDayAs: viewModel.selectedDate)
        let categoriesActive = categorySelectionService?.hasSelectedCategories ?? false
        let visibleEvents = searchFiltered(events:
            (showCalendarEvents && !categoriesActive && isSelectedDate) ? calendarEvents : []
        )
        let rawReminders = (showReminderItems && !categoriesActive && isSelectedDate) ? reminderItems : []
        let visibleReminders = searchFiltered(reminders:
            showCompleted ? rawReminders : rawReminders.filter { !$0.isCompleted }
        )
        let items = activeItems(for: date)
        let raw = rawItems(for: date)
        // Every plan item lives in its home segment. Up Next also calls out timed entries that
        // aren't over, and Passed anything still open once its time or segment ended.
        let agenda = viewModel.agenda(items: items, events: visibleEvents, reminders: visibleReminders)

        ScrollView {
            VStack(spacing: 16) {
                CockpitDateHeader(viewModel: viewModel, date: date, onSearch: revealSearch)

                CockpitFlightStatusCard(viewModel: viewModel, items: raw, date: date)

                CockpitBriefingRow(
                    viewModel: viewModel, items: raw, date: date,
                    pastDayRecap: viewModel.isPastDay ? pastDayRecap(for: date) : ""
                )

                if viewModel.isPastDay {
                    // An empty report is an empty day, or one whose items the filters hide.
                    // While Delete All Items runs, skip the query and treat the day as empty.
                    CockpitPastDayReport(
                        report: viewModel.pastDayReport(items: reportItems(for: date)),
                        isDayEmpty: isDeletingData || exportItems(for: date).isEmpty
                    )
                } else if categoriesActive {
                    // Focus mode: the selected contexts' items as one flat list, with no
                    // segments, Up Next, Passed, NOW marker, Calendar events or Reminders.
                    CockpitFocusView(
                        viewModel: viewModel,
                        sections: viewModel.focusSections(
                            contexts: Array(categorySelectionService?.selectedNames ?? []),
                            matchAll: categorySelectionService?.filterMode == .matchAll,
                            items: items, raw: raw
                        )
                    )
                } else {
                    if !agenda.allDay.isEmpty || !agenda.upcoming.isEmpty {
                        CockpitUpNextCard(
                            viewModel: viewModel, allDay: agenda.allDay, timed: agenda.upcoming,
                            isExpanded: $isUpNextExpanded
                        )
                    }

                    ForEach(DaySection.allCases) { section in
                        // Passed sits right before the current segment, after the ended ones.
                        if section == viewModel.currentSection && !agenda.passed.isEmpty {
                            CockpitPassedCard(
                                viewModel: viewModel, entries: agenda.passed,
                                isExpanded: $isPassedExpanded
                            )
                        }
                        // A segment that has ended is gone from the list: its open items are in
                        // Passed instead, so showing the card too would list them twice.
                        // Empty segments can be hidden from the View menu. The current segment
                        // always stays: it carries the NOW marker and the Add item button.
                        // While searching or narrowing with filters, only segments with matches show.
                        if viewModel.isSectionOver(section) {
                            EmptyView()
                        } else if isNarrowing
                            ? viewModel.hasContent(section, in: agenda)
                            : (showEmptySegments || section == viewModel.currentSection
                                || viewModel.hasContent(section, in: agenda)) {
                            CockpitSegmentCard(
                                viewModel: viewModel, section: section, date: date,
                                items: agenda.sectionItems, raw: raw,
                                isExpanded: expandedBinding(for: section),
                                onAddItem: {
                                    addingToSection = section
                                    addingItemForDate = date
                                },
                                onDrop: { handlePillDrop(uuidString: $0, targetSection: section) }
                            )
                        }
                    }

                    let openItems = viewModel.anyTimeItems(from: agenda.sectionItems)
                    let anyTimeReminders = viewModel.anyTimeReminderItems(from: visibleReminders)
                    if !openItems.isEmpty || !anyTimeReminders.isEmpty {
                        CockpitOpenCard(
                            items: openItems, anyTimeReminders: anyTimeReminders,
                            onAddItem: {
                                addingItemForDate = date
                                isAddingItem = true
                            },
                            onDrop: { handlePillDrop(uuidString: $0, targetSection: nil) }
                        )
                    }
                }

                Spacer(minLength: 60)
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        // Pulling the page down past its top edge reveals the search field and focuses it.
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top < -Self.searchPullThreshold
        } action: { _, isPulledDown in
            if isPulledDown { revealSearch() }
        }
        .background {
            CockpitStyle.background.ignoresSafeArea()
        }
    }

    /// How far (in points) the page must be overscrolled downward to reveal search.
    private static let searchPullThreshold: CGFloat = 70

    private func revealSearch() {
        guard !isShowingSearch else { return }
        withAnimation { isShowingSearch = true }
        isSearchFieldFocused = true
    }

    private func expandedBinding(for section: DaySection) -> Binding<Bool> {
        Binding(
            get: { expandedSections.contains(section) },
            set: { isExpanded in
                if isExpanded { expandedSections.insert(section) } else { expandedSections.remove(section) }
            }
        )
    }

    private func hideSearch() {
        withAnimation {
            isShowingSearch = false
            searchText = ""
        }
        isSearchFieldFocused = false
    }


    // MARK: - Day details (for the Markdown export)

    private func existingDay(for date: Date) -> Day? {
        Day.newest(for: date, in: days)
    }

    private func displayedFlightNumber(for date: Date) -> String {
        existingDay(for: date)?.displayFlightNumber ?? Day.defaultFlightNumber(for: date)
    }

    private func activeItems(for date: Date) -> [PlanItem] {
        guard !isDeletingData else { return [] }
        let sameDay = allItems.filter { Calendar.current.isDate($0.date, inSameDayAs: date) }
        let filtered = sameDay
            .matchingDayStatusFilters(
                showFlaggedOnly: showFlaggedOnly, showCompleted: showCompleted, showRecurring: showRecurring
            )
            .matchingSearchText(searchText)
        return categorySelectionService?.filterItems(filtered) ?? filtered
    }

    private func searchFiltered(events: [CalendarEvent]) -> [CalendarEvent] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return events }
        return events.filter { $0.title.localizedStandardContains(query) }
    }

    private func searchFiltered(reminders: [ReminderItem]) -> [ReminderItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return reminders }
        return reminders.filter {
            $0.title.localizedStandardContains(query) || ($0.notes?.localizedStandardContains(query) ?? false)
        }
    }

    private func rawItems(for date: Date) -> [PlanItem] {
        guard !isDeletingData else { return [] }
        return allItems.filter {
            Calendar.current.isDate($0.date, inSameDayAs: date)
            && $0.status != .canceled
        }
    }

    // MARK: - Markdown export

    /// Every item on `date`, including canceled ones — completion status (pending/completed/
    /// canceled) is itself part of what `DayPlanMarkdownExporter` renders, so this intentionally
    /// doesn't apply the search/flag/completed/category filters `activeItems(for:)` uses for
    /// on-screen display.
    private func exportItems(for date: Date) -> [PlanItem] {
        allItems.filter { Calendar.current.isDate($0.date, inSameDayAs: date) }
    }

    private var filterKey: String {
        let cats = categorySelectionService?.selectedNames.sorted().joined() ?? ""
        let mode = categorySelectionService?.filterMode.rawValue ?? ""
        return "\(showFlaggedOnly)-\(showCompleted)-\(showRecurring)-\(searchText)-\(cats)-\(mode)"
    }

    private func initializeExpandedSections() {
        expandedSections = []
        if let current = viewModel.currentSection, viewModel.isToday {
            expandedSections = [current]
        }
    }

    private func applyFilterToExpandedSections() {
        if isFilterActive {
            let categoriesActive = categorySelectionService?.hasSelectedCategories ?? false
            let visibleEvents = searchFiltered(events:
                (showCalendarEvents && !categoriesActive) ? calendarEvents : []
            )
            let rawReminders = (showReminderItems && !categoriesActive) ? reminderItems : []
            let visibleReminders = searchFiltered(reminders:
                showCompleted ? rawReminders : rawReminders.filter { !$0.isCompleted }
            )
            let agenda = viewModel.agenda(
                items: activeItems(for: viewModel.selectedDate),
                events: visibleEvents, reminders: visibleReminders
            )
            expandedSections = Set(DaySection.allCases.filter { viewModel.hasContent($0, in: agenda) })
        } else {
            initializeExpandedSections()
        }
    }

    /// Returns false only when the drop is refused (an open item onto an already-ended segment),
    /// so the drag springs back instead of the item reappearing in Passed.
    private func handlePillDrop(uuidString: String, targetSection: DaySection?) -> Bool {
        guard let uuid = UUID(uuidString: uuidString),
              let item = allItems.first(where: { $0.uuid == uuid }) else { return true }
        guard viewModel.canMove(item, to: targetSection) else { return false }
        guard item.daySection != targetSection || item.deadline != nil else { return true }
        withAnimation(.spring(duration: 0.3)) {
            item.daySection = targetSection
            item.deadline = nil
        }
        try? modelContext.save()
        return true
    }


    // MARK: - Past-day report

    /// "3 done · 2 missed", counting every item on the day regardless of the on-screen filters.
    private func pastDayRecap(for date: Date) -> String {
        // Like the other render-time reads, skip the query while Delete All Items runs, when
        // its models may already be invalidated.
        guard !isDeletingData else { return "0 done · 0 missed" }
        let all = exportItems(for: date)
        let done = all.filter { $0.status == .completed }.count
        let missed = all.filter { $0.status == .pending }.count
        return "\(done) done · \(missed) missed"
    }

    /// Every item on `date`, canceled included. The Completed filter is forced on, since a report
    /// is about what got done, but the Flagged Only, Maintenance, search and category filters
    /// still narrow it.
    private func reportItems(for date: Date) -> [PlanItem] {
        guard !isDeletingData else { return [] }
        let matching = exportItems(for: date)
            .matchingDayStatusFilters(
                showFlaggedOnly: showFlaggedOnly, showCompleted: true, showRecurring: showRecurring
            )
            .matchingSearchText(searchText)
        return categorySelectionService?.filterItems(matching) ?? matching
    }
}

#if DEBUG

#Preview {
    CockpitView(viewModel: DayViewModel(), onShowSettings: {}, onShowImport: {})
        .injectMockServices()
        .modelContainer(try! ModelContainer.inMemorySampleContainer())
}

#endif
