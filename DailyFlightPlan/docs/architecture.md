# Architecture

Mirrors the MapsPlus app architecture. See https://github.com/patmcgtx/mapplus for the reference.

## Folder structure

```
DailyFlightPlan/
├── DailyFlightPlanApp.swift, ContentView.swift — app entry point and root view, at the target
│                       root (the Xcode default), not in Common/
├── Common/           — Environment.swift (@Entry service injection + action values),
│                       ViewExtensions.swift (small shared View helpers)
├── Persistence/      — @Model classes, PlanItem+Filtering (shared item-filter logic),
│                       ModelContainers factory (persistent + in-memory) and its helpers
├── Preferences/      — AppStorageKeys enum (all @AppStorage keys go here)
├── Services/
│   ├── Calendar/     — CalendarService protocol + EventKit implementation + mock (#if DEBUG);
│   │                   DTOs CalendarEvent and CalendarInfo (calendar picker)
│   ├── Reminders/    — RemindersService protocol + EventKit implementation + mock (#if DEBUG);
│   │                   DTOs ReminderItem and ReminderListInfo (list picker)
│   └── Categories/   — CategorySelectionService protocol + UserDefaultsCategorySelectionService
│                       (UserDefaults-backed; category filter state not synced)
├── Theming/
│   ├── DFPTheme.swift        — theme enum (adapted from MapsPlus); applied at the root, but no
│   │                           live picker (see "Theme" under Key patterns)
│   ├── ThemeViewModifier.swift — the single modifier that applies the selected theme
│   ├── CockpitStyle.swift  — color/font tokens for the Cockpit tab's filed-flight-plan look;
│   │                           deliberately separate from DFPTheme since it's a fixed look for
│   │                           one tab, not a user-selectable app-wide theme
│   └── Fonts/                — bundled IBM Plex Mono (.ttf, 3 weights), registered via
│                               Info.plist's UIAppFonts
└── Views/
    ├── Components/   — live: ItemPillView, CalendarEventRow, ReminderItemRow, CategoryCapsule,
    │                   CategoriesSelectFlow (category picker flow, adapted from MapsPlus),
    │                   CockpitViewMenu (View Options menu), CategoriesToolbarButton,
    │                   DatePickerButton, InlineSearchBar (SearchToggleButton/InlineSearchField),
    │                   FilterToolbarButton, ContextHeaderRow ("Context · names" row with a clear
    │                   button; shared by Cockpit focus mode and Maintenance)
    │                   retired (previews or retired views only): DaySectionView, NowBarView,
    │                   DeadlineItemRow (all three used only inside DaySectionView),
    │                   ProgressRingView (used only by FlightPlanView)
    ├── Cockpit/      — the Cockpit tab's pieces, each its own view fed plain data by
    │                   CockpitView: CockpitDateHeader, CockpitFlightStatusCard (+
    │                   CockpitBriefingRow), CockpitUpNextCard, CockpitPassedCard,
    │                   CockpitSegmentCard, CockpitOpenCard, CockpitFocusView,
    │                   CockpitPastDayReport, plus shared CockpitPill / CockpitDeadlineRow and
    │                   CockpitCardHeaders; CockpitPreviewData holds sample data for previews
    ├── Import/       — the import's "Check In" flow (`ImportReviewView` hosts four sequential
    │                   steps: `ImportDuplicatesStep` (Security), `ImportSegmentBoard` (Schedule),
    │                   `ImportContextBoard` (Baggage Tags), `ImportBoardingStep` (Boarding)), plus
    │                   `ImportDraftPill` and the shared `ImportBoardCard` chrome
    ├── View Models/  — DayViewModel, DayViewModel+Agenda (Up Next / Passed / All Day /
    │                   Flight Report partitioning), ItemFormViewModel, CategoriesEditViewModel,
    │                   CategoriesSelectFlowViewModel, ImportDraft (value-type draft
    │                   plus `DuplicateDetector`), MarkdownImportViewModel (the import sheet's
    │                   parsing, board state, selection and commit logic; unit tested), RoutineFilter (Maintenance's
    │                   search/flagged/context filter and card-visibility rules; unit tested)
    ├── SettingsView.swift     — Developer settings sheet (opened from the Cockpit's More menu)
    ├── DayView.swift          — TabView host: manages shared state, fetches calendar/reminders, owns all sheets
    ├── CockpitView.swift    — Cockpit tab (struct CockpitView): primary day view, paper-plan styling;
    │                           owns the queries, filters, toolbar and sheets, and picks which
    │                           mode (Flight Report, focus, live day) to show
    ├── FlightPlanView.swift   — retired Day tab (struct FlightPlanView): swipe pager; `Tab(…)` entry
    │                           commented out in DayView.swift, kept for reference/possible revival
    ├── RoutineView.swift      — Maintenance tab: manage recurring habit templates; grouped by weekday pattern and day segment
    ├── RoutineMarkdownExporter.swift — Pure Markdown-rendering logic for the Maintenance tab's export
    │                           (static functions, no view/`@Query` dependency — unit tested directly)
    ├── DayPlanMarkdownExporter.swift — Pure Markdown-rendering logic for the Cockpit tab's export
    │                           (same shape as above, for a single day's items)
    ├── MarkdownExportView.swift — Shared export sheet: Preview/Raw toggle, Copy button, `ShareLink`
    │                           backed by a temp `.md` file; takes a `title` + pre-rendered `markdown` string
    ├── MarkdownImportView.swift — Paste-to-import sheet: TextEditor → Check In flow
    │                           (`Import/`) → commit; the parsing (Foundation Models, regex
    │                           fallback) is in its view model under `View Models/`
    ├── CardDeckView.swift     — Cards tab (commented out): collapsible stacked section cards with AI summaries
    ├── TimelineView.swift     — Nav Log tab (struct TimelineView): chronological multi-day interactive list
    ├── FilterSheetView.swift  — General/Specific filter sheet, used by Maintenance and Nav Log
    ├── Item Form Variants/ — the add/edit item form, switchable by style (see "Item form" below):
    │                   ItemFormRouter (entry point), ItemFormStyle, ItemFormSupport (ItemFormMode,
    │                   ItemFormSaveFlow, shared weekday boxes, preview helpers),
    │                   ItemFormBoardingPass
    ├── ItemForm.swift         — the original ("Classic") item form, still the default style
    └── CategoriesEditView.swift
```

Mock service implementations sit next to their protocols in the same service folder, each in its
own `#if DEBUG` file (`MockCalendarService.swift`, `MockRemindersService.swift`), not in a separate
`Test Support/` folder.

## Tests

`DailyFlightPlanTests/` uses Swift Testing (see CLAUDE.md for conventions), one suite per unit:

| Area | Suites |
|---|---|
| Models & persistence | `DayTests`, `DaySectionTests`, `PlanItemTests`, `PlanItemFilteringTests`, `ModelContainersTests` |
| View models | `DayViewModelTests`, `DayAgendaTests`, `ItemFormViewModelTests`, `CategoriesEditViewModelTests`, `CategoriesSelectFlowViewModelTests`, `MarkdownImportViewModelTests`, `RoutineFilterTests`, `ContextHeaderRowTests` |
| Services | `CategorySelectionServiceTests` |
| Markdown exporters | `RoutineMarkdownExporterTests`, `DayPlanMarkdownExporterTests` |

In-memory containers in tests must pass `cloudKitDatabase: .none`. `DailyFlightPlanUITests/`
holds only the Xcode-template UI and launch tests.

## Key patterns

- **`@Observable @MainActor` ViewModels** — no Combine, no ObservableObject
- **Protocol-based services** injected via `@Environment` + `@Entry` (see
  `Common/Environment.swift`).
  `CategorySelectionService` follows the same shape: views see the protocol, and the live
  `UserDefaultsCategorySelectionService` is an `@Observable` class, so reads made through the
  protocol are still tracked. The Calendar and Reminders services and this one aren't annotated
  `@MainActor` individually; the app target's default isolation is `MainActor`
- **Other `@Entry` values** in `Environment.swift` — action closures set by `DayView`
  (`editItem`, `importReminderItem`, `recurringTemplatesChanged`)
- **`AppStorageKeys` enum** — single source of truth for all `@AppStorage` key strings
- **`#if DEBUG` mock services** — used in SwiftUI previews; `injectMockServices()` view modifier wires them all at once
- **Theme via single modifier** — `ThemeViewModifier` applied once at the root preserves view
  identity across theme changes. The theme is applied (`DailyFlightPlanApp` reads
  `AppStorageKeys.theme`, as do `CockpitView` and `CategoryCapsule`), but the only pickers are in
  the retired `FlightPlanView` and the commented-out `CardDeckView`, so there is no live picker
- **Foundation Models structured generation** — `@Generable` structs (`ParsedTask`,
  `ParsedTaskList`, both `private` to `MarkdownImportViewModel.swift`) + `LanguageModelSession`
  used in `MarkdownImportViewModel`; the model's output (title, section, existing context names) is mapped to
  `ImportDraft`s by the pure `MarkdownImportViewModel.draft(title:section:contexts:available:date:)`,
  which tests call directly; graceful
  fallback (regex strip) when `SystemLanguageModel.default.isAvailable` is false
- **Pure, unit-testable Markdown exporters** — `RoutineMarkdownExporter`/`DayPlanMarkdownExporter`
  are stateless enums with static functions that take plain data (`[PlanItem]`, a `Date`) and
  return a `String`; they have no `@Query`/`@Environment` dependency, so
  `RoutineMarkdownExporterTests`/`DayPlanMarkdownExporterTests` construct `PlanItem`s directly and
  assert on the rendered Markdown without a `ModelContainer`. Both views call into their exporter
  from a `.sheet` presenting the shared `MarkdownExportView`, which owns the Preview/Raw toggle,
  Copy button, and `ShareLink`-backed `.md` file. `DaySection.containing` is implicitly
  `@MainActor`-isolated (the app target sets `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`), so test
  suites calling into these exporters are marked `@MainActor`, and the exporters call
  `DaySection.containing($0)` via an explicit closure rather than point-free
  (`.flatMap(DaySection.containing)`) to avoid a spurious actor-isolation warning.

## Data models

```swift
@Model class PlanItem
    uuid: UUID                      // stable drag-and-drop token (separate from persistentModelID)
    sourceID: String                // stable cross-device identity; dedup and template coverage key on it
    title: String
    notes: String
    isFlagged: Bool
    date: Date                      // which calendar day this item belongs to
    deadline: Date?                 // specific clock time; nil = no specific time
    daySection: DaySection?         // nil if deadline-based or explicitly "Open" (any time)
    recurringWeekdays: [Locale.Weekday]  // schedule; only meaningful on templates
    isTemplate: Bool                // true for recurring habit templates
    template: PlanItem?             // back-link from a per-day instance to its template
    instances: [PlanItem]?          // forward-link from a template to its per-day instances
    isRecurring: Bool               // computed: isTemplate || template != nil
    status: ItemStatus              // .pending | .completed | .canceled
    categories: [PlanCategory]?     // optional, like all relationships (CloudKit requires it)
    reminderIdentifier: String?     // EventKit EKReminder identifier, for future two-way sync

@Model class PlanCategory
    name: String
    items: [PlanItem]?              // inverse relationship (optional, as above)

@Model class Day                    // per-calendar-day customizations; created lazily on first edit
    date: Date                      // start-of-day lookup key (no relationship to PlanItem)
    flightName: String              // "" means use the default "<WEEKDAY> YYYYMMDD" flight number
    intention: String               // the day's "destination" note
    modifiedAt: Date                // picks the winner in deduplicateDays(in:)
    // helpers: isBlank (nothing customized), displayFlightNumber (flightName, else default),
    // normalized(_:), defaultFlightNumber(for:), setFlightName(_:), setIntention(_:)

enum DaySection: String, CaseIterable, Codable, Identifiable
    // extras: id (rawValue), displayName, startMinutes / endMinutes (since midnight, end
    // inclusive), startHour / endHour, timeRangeLabel, static containing(_ date:)
    firstThing  // midnight – 7:29am
    morning     // 7:30am – 10:59am
    midday      // 11:00am – 12:59pm
    afternoon   // 1:00pm – 4:59pm
    evening     // 5:00pm – 8:59pm
    bedtime     // 9:00pm+

enum ItemStatus: String, Codable
    pending | completed | canceled
    // Deferring a one-off item is a date mutation (item.date = tomorrow), not a status.
    // Recurring instances cannot be deferred — cancel today's instance; tomorrow's appears automatically.
```

"Passed" items (specific deadline passed, or an untimed item whose segment has ended, still
`.pending`) are computed dynamically — no extra DB field — by
`DayViewModel.agenda(items:events:reminders:)`. Today only, the Cockpit's Passed area calls them
out; they also stay in their home segment card, as every plan item does (see "Cockpit tab"
below). On past days the same data is shown as "Missed" in the read-only Flight Report.

**Recurring habit model (template + instance):** Each recurring habit is stored as a *template* (`isTemplate = true`). Each day, `DayView` lazily creates a per-day *instance* (`template != nil`) for today only — future dates show read-only ghost projections of the template instead. Instances are independent `PlanItem` records so completing, canceling, or editing one does not affect other days or the template itself. `template` and `instances` use a self-referential `@Relationship` (not a UUID) for CloudKit compatibility. On first launch after upgrade, `migrateOldRecurringItems()` converts any pre-template recurring items to the new model.

**`ModelContainers` helpers:** beyond the persistent / in-memory factories and the dedup passes
(`deduplicateCategories`, `deduplicateDays`, `deduplicateItems`, `deduplicateInstances`), it offers
`deleteAllItems(in:)` and `deleteAllCategories(in:)` (used by Developer settings),
`seedSampleDataIfNeeded(in:)` (first-run sample plan) and `inMemorySampleContainer()` (previews).

**Item identity & deduplication:** "What makes two `PlanItem`s the same" isn't one rule — it's three, each answering a different question:
- **Template identity** (`templateContentKey`, a `private` helper inside `ModelContainers.swift`) — is this the same *routine definition* as another template? Keyed by `title + daySection + weekday pattern`. A template's day section is part of its schedule, so two templates with the same title in different sections are legitimately distinct routines. Used by `deduplicateItems` as a fallback merge pass after matching by `sourceID`.
- **Template coverage** (`PlanItem.coversRecurringOccurrence(ofTemplate:on:)`) — does this instance already represent *this specific template's* occurrence for a given date? Matches only via a resolved `template` link, compared by the template's `sourceID` (never by title, and never by day section — a drag-moved instance must still count as covering its template). Returns `false` if the link hasn't resolved yet (e.g. mid-CloudKit-sync) rather than falling back to a fuzzy title match, since a one-off item's `template` is *permanently* nil and a title fallback would risk an unrelated one-off suppressing a real habit. Drives `DayViewModel.recurringInstancesToMaterialize` (decides whether a template needs a new instance today) and the future-day ghost-projection filter.
- **Instance dedupe** (`PlanItem.instanceDedupeKey`) — is this instance a true accidental duplicate of another (e.g. a CloudKit sync race)? Recurring instances key by `template.sourceID + day` (section-independent, matching `coversRecurringOccurrence`'s rule); one-off items key by `title + daySection + day` (section-*sensitive*, since nothing auto-regenerates a one-off item — two same-titled one-off tasks in different sections are presumed genuinely distinct). Drives `ModelContainers.deduplicateInstances`.

The unresolved-`template`-link case (`coversRecurringOccurrence` returning `false`, `instanceDedupeKey` falling back to the one-off key) is an accepted, self-healing transient: a brief duplicate can appear mid-sync, cleaned up by the next `deduplicateInstances` pass once the relationship resolves. It is not treated as a bug to fix.

## Services

```swift
protocol CalendarService: AnyObject {
    func requestAccess() async -> Bool
    func hasAccess() -> Bool
    func availableCalendars() -> [CalendarInfo]
    func events(for date: Date, calendarIDs: Set<String>) async -> [CalendarEvent]
}
// CalendarEvent DTO: id, title, startDate, endDate, calendarTitle, calendarColor, isAllDay
// Tapping opens the Calendar app: CalendarEventRow uses @Environment(\.openURL) with a
// calshow: URL (no UIApplication dependency)

protocol RemindersService: AnyObject {
    func requestAccess() async -> Bool
    func hasAccess() -> Bool
    func availableReminderLists() -> [ReminderListInfo]
    func reminders(for date: Date, listIDs: Set<String>) async -> [ReminderItem]
}
// ReminderItem DTO: id, title, notes, dueDate, listTitle, listColor, isCompleted
// EKEventStoreChanged notification triggers a re-fetch in DayView

enum CategoryFilterMode: String { case matchAny, matchAll }   // OR / AND across selections

protocol CategorySelectionService: AnyObject {
    var selectedNames: Set<String> { get }
    var filterMode: CategoryFilterMode { get set }
    var hasSelectedCategories: Bool { get }
    var shouldShowFilterModePicker: Bool { get }   // only when 2+ categories are selected
    func setFilterMode(_ mode: CategoryFilterMode)
    func isSelected(_ category: PlanCategory) -> Bool
    func toggle(_ category: PlanCategory)
    func clearAllSelections()
    func filterItems(_ items: [PlanItem]) -> [PlanItem]   // unchanged when nothing is selected
}
```

Both fetch methods are non-throwing (failures yield an empty list) and take a set of calendar /
list IDs for the selection UI; an empty set means "all". `CalendarInfo` and `ReminderListInfo` are
the DTOs behind the pickers.

For SwiftData CRUD, views use `@Query` + `modelContext` directly.

## UI: "Structured Flight Plan"

**Tab bar (system `TabView`, Liquid Glass automatic on iOS 26):**
- **Cockpit** (`airplane.up.forward`) — primary day view, styled as a filed paper flight plan (`CockpitView.swift`); button-based day navigation; Up Next (all-day events first) and Passed areas above collapsible segment cards with progress ring and HFlow pills (see "Cockpit tab" below)
- **Maintenance** (`wrench`) — recurring habit template management: collapsible cards grouped by
  weekday pattern (Every Day / Weekdays / Weekends / custom); tap header to expand/collapse (all
  start expanded; collapsed shows name + item count). Within each card, items are subdivided by
  day segment (Morning, Midday, …), and each segment is itself a collapsible card matching the
  Cockpit tab's section-card styling (`.background` fill, 0.5pt border, title enlarges to
  `.headline` when expanded, item-count badge, `+ Add item` button pre-wired to that weekday
  pattern + segment via a combined `ItemForm(templateWeekdays:section:)` initializer); untimed
  items flow as `HFlow` pills, timed items get full-width deadline rows. Collapsed segment headers
  show a one-line AI summary (Foundation Models `LanguageModelSession`, same pattern as the Flight
  view) with a deterministic title/time-based fallback when the on-device model is unavailable
  (e.g. Simulator) or fails. Tap any item to edit, long-press for Edit/Delete context menu; drag
  items between schedule cards to reassign weekday pattern; add/delete custom weekday sections. A
  toolbar `square.and.arrow.up` export button opens `MarkdownExportView` via
  `RoutineMarkdownExporter`, rendering every template (ignoring active filters) grouped by
  schedule, then by day segment.
- **Nav Log** (`list.bullet.clipboard`; `TimelineView.swift`) — chronological multi-day list of all plan items; fully interactive
- Tab order in the UI is Cockpit / Maintenance / Nav Log (`Cmd+1` Cockpit, `Cmd+2` Maintenance, `Cmd+3` Nav Log on macOS)
- The original **Day** tab (`airplane`, `FlightPlanView.swift`, swipe-pager-based) is retired —
  its `Tab(…)` entry is commented out in `DayView.swift`, not deleted, in case it's worth reviving

**Navigation bar toolbar (Cockpit tab, inside `NavigationStack`):**
- Leading: a single `ellipsis.circle` "More" menu — Search, Developer (settings), Import
  (`MarkdownImportView`), and Export (`MarkdownExportView` via `DayPlanMarkdownExporter`, scoped to
  the selected date, grouped by day segment, including completion status and whether each item is
  a routine). Collapsing these into one control frees width so the trailing items aren't pushed
  into the system overflow menu
- Trailing `ToolbarItemGroup` — system groups it into a single Liquid Glass capsule on iOS 26:
  - No search button: pulling the page down past its top edge reveals `InlineSearchField`
    (with a Cancel button, also bound to Esc) and focuses it. Non-gesture entry points: a Search
    item in the More menu, Cmd+F, and a VoiceOver "Search" action on the date heading.
    While searching or filtering to flagged/categories, only segments with matches are shown
  - **View Options** (`CockpitViewMenu`,
    `line.3.horizontal.decrease.circle`, filled when any setting is non-default): a `Menu` of toggles — Flagged Only,
    Completed, Maintenance, Calendar Events, Reminders, Empty Segments, UPPERCASE — sharing the
    `@AppStorage` keys; disabled or fixed on past days, where the report ignores them
  - **Categories** (`CategoriesToolbarButton`, `tag`): opens `CategoriesSelectFlow` alone in a
    popover. This split (categories vs. view settings) replaced the single filter button
    (`FilterToolbarButton`), which remains on Maintenance and Nav Log
- The date heading is the date picker: tap it to open `DatePickerButton`'s picker
- `+` Add Item button: a bottom-trailing overlay, hidden on past days
- `.toolbarBackgroundVisibility(.hidden, for: .navigationBar, .tabBar)` (iOS only) forces both
  bars fully transparent — see the Cockpit tab's Liquid Glass note below for why this is explicit
  rather than left to the system's automatic heuristic

Filter state (`showFlaggedOnly`, `showCompleted`, `showCalendarEvents`, `showReminderItems`, `showRecurring` — labeled "Maintenance" in the View Options menu — `showEmptySegments`, `uppercaseText`) is saved to `@AppStorage`. The Cockpit's View Options and Categories icons fill/accent when any setting is non-default; The Nav Log has its own View Options menu (`NavLogViewMenu`) with `navLogShowCompleted`/`Upcoming`/`Canceled`/`Routine` display toggles (all on by default), plus the isolating `showMissedOnly` filter.

**Cockpit tab (`CockpitView.swift`) — current primary view:**
- **Paper styling**: monospaced type (IBM Plex Mono, bundled in `Theming/Fonts/`), flat black
  borders with hard (non-blurred) offset shadows instead of rounded/blurred cards, cream
  background; tokens in `Theming/CockpitStyle.swift`. Dark mode ("Paper Night") via adaptive
  `UIColor`/`NSColor` providers — near-black background, dark slate cards, light borders/text.
- **Day navigation**: `←`/`→` buttons flanking the date heading, calling
  `viewModel.goToYesterday()`/`goToTomorrow()` directly — no swipe gesture. A single `ScrollView`
  is used (not a paging `TabView`) specifically so the system can unambiguously track scroll
  position for Liquid Glass bar transparency/blur; a `TabView(.page)` wrapping multiple
  `ScrollView`s (as `FlightPlanView`'s pager does) confuses that heuristic — see
  `UIViewController.setContentScrollView(_:for:)` — causing the nav/tab bars to show a static
  backdrop color instead of real content scrolling, blurred, behind them.
- **Date header**: the short-form date (e.g. "OCT 20") above the weekday name, with the
  "Today"/"Tomorrow"/"Yesterday" label alongside it when applicable — "Today" on a yellow
  highlighter badge, the other two in plain muted text. The mock flight number (`DFP` + date as
  `YYYYMMDD`) lives in the Flight Status card.
- **Flight Status card**: square `completed/total` progress indicator (proportional black fill);
  tap-to-edit flight name; an editable "Destination" (day intention) field in place of the old
  status line; "Next up at HH:MM" (earliest upcoming pending deadline); a "Route / Intentions" line listing all six day sections in order,
  each bolded once every item assigned to it is completed.
- **Briefing row**: live clock, live countdown to midnight, and outstanding-flagged-item count,
  separated by thin vertical dividers between a top/bottom rule. The clock and countdown tick
  every second via `SwiftUI.TimelineView(.periodic(from:by:))` — disambiguated as `SwiftUI.TimelineView`
  since the app already has its own `TimelineView` for the Nav Log tab — rather than the shared
  `DayViewModel` clock, which only updates per-minute for the rest of the app. On days other
  than today the clock and countdown are replaced by a blurb: "A <weekday> in the can" for past
  days, "A <weekday> to look forward to" for future days.
- **Past-day Flight Report**: when `DayViewModel.isPastDay`, the Cockpit swaps the live layout
  for a read-only report. `DayViewModel.pastDayReport(items:)` (`DayViewModel+Agenda.swift`)
  files the day's plan items into Completed, Missed (still pending) and Canceled, earliest
  deadline first; `CockpitPastDayReport` renders them as collapsible on-the-page
  sections with read-only rows. Calendar events and Reminders are left out. The Flight Status
  card's caption becomes "Flight Report" and drops the Destination label, Route line and "Next
  up" line; the briefing row recaps "N done · N missed"; the Add item button, NOW marker and
  Open drop target are not shown. The Completed filter is forced on (Flagged Only, Maintenance,
  search and category filters still apply). `CockpitViewMenu(isPastDay:)` disables the Completed,
  Calendar Events, Reminders and Empty Segments toggles on a past day (the first three display
  their effective state) and leaves them out of the filter icon's "non-default" highlight.
- **Day agenda (top to bottom)**: on today and future days the page is `Up Next` → `Open` →
  segment cards, with `Passed` (today only) just before the current segment. `Open` sits near the
  top since it needs no particular time. `Up Next` and `Passed` are drawn directly on the page
  background (no card, border or shadow), so they don't read as day segments, and each
  collapses/expands like a segment.
  - **Up Next** (`upNextCard(allDay:timed:)`): the day's schedule in one list, under a small
    caption-style header (like the Flight card's labels). All-day Calendar
    events (`CalendarEvent.isAllDay`) come first, with no time; then every timed entry that isn't
    over, sorted by time — Calendar events (until they end), Reminders with a time, and deadline
    plan items — each keeping its own row style. The next timed entry gets a highlighter bar and a
    countdown (`countdownLabel(for:)`), which stays visible while collapsed; with no countdown,
    the entry count shows while collapsed instead. Collapsing hides both groups. Up Next is a
    callout: a plan item listed here also stays in its home segment. Titled "Scheduled" on future
    days, which have no Passed area. Respects the View Options toggles and the category filter. Plan items and Reminders are
    completable from the list.
  - **Passed** (`passedCard`, today only): pending plan items past their deadline, every Reminder
    past its due time, and untimed pending items — Maintenance ones included — whose segment has
    ended, oldest first. Like Up Next, it's a callout: those plan items also stay in their home
    segment. Plan items are draggable flow pills (italic, with their due time);
    Reminders stay read-only rows. Context-menu actions: "Move to Now", Cancel; when expanded, bulk
    "Move all to now" and "Cancel all" (with confirmation). Dropping an open item onto an
    already-ended segment is refused. While collapsed, the header shows an on-device AI summary
    held in `DayViewModel.passedSummary`.
  - Ended Calendar events appear nowhere (they can't be acted on).
  - **Context focus mode** (Phase 0.2.12): when the Cockpit's category selection
    (`CategorySelectionService`, shown as "Context" in the UI) is non-empty on today or a future
    day, `focusView` replaces Up Next, Passed, the segment cards and Open with a "Context" row
    (with an exit button that clears the selection) and one card per selected context, in name
    order (`DayViewModel.focusSections`). An item with several selected contexts is listed in each
    of their cards. In match-all mode there's one combined card ("Home + Work"), since every
    item has every selected context. Each card's header reads e.g. "WORK · 3 OF 7 DONE", counting
    completed items even while they're hidden, or "WORK · NO ITEMS". Pills are ordered by
    `focusItems(_:)` (open flagged items first, then segment order; untimed before timed within a
    segment; items with no segment last), and ones Passed would call out keep the passed look
    (`isPassed(_:)`). Calendar events and Reminders are dropped; the Flight Status card and
    briefing row still show the whole day. Past days keep the Flight Report.
  - **Empty Segments** (View Options, on by default): off hides segments with nothing to list;
    the current segment always stays for its NOW marker and Add item button.
  - **Segments**: every plan item lives in its home segment (`homeSection(of:)`: its assigned
    segment, else the one its deadline falls in), whatever its status and whether or not Up Next
    or Passed also lists it. `segmentItems(_:from:)` lists them as normal pills (tap to edit):
    untimed ones first, then timed ones soonest first, showing their time. Progress counts and the
    per-segment AI summaries cover all of them.
  - Partitioning lives in `DayViewModel+Agenda.swift` — `agenda(items:events:reminders:)` returns
    a `DayAgenda` (`allDay`, Up Next and Passed entries, and every plan item in `sectionItems`) —
    and is covered by `DayAgendaTests`. Supporting types: `DayEntry` (one Up Next / Passed row,
    from a plan item, calendar event or reminder), `PassedRun` (consecutive plan items as one pill
    flow, or a single reminder row), `FocusSection` (one context's card in focus mode) and
    `PastDayReport` (the Flight Report's Completed / Missed / Canceled groups).
- **Section cards**: flat `Rectangle` (no corner radius) per day segment, black/gray border, hard
  offset shadow. The active section's name (not the whole header) gets the yellow highlighter
  treatment instead of a tinted background.
- **Flagged items**: a yellow highlighter rectangle behind the title text, replacing the flag
  icon used elsewhere in the app.
- **`DayViewModel` additions backing this tab**: `nextUpcomingDeadline(from:referenceDate:)`,
  `outstandingFlaggedCount(from:)`, and the agenda/report functions above — extracted from view-local logic so they're covered by unit
  tests (`DayViewModelTests.swift`) rather than living only in the view.
- Otherwise shares `FlightPlanView`'s functional shape: same `DayViewModel`, same `@Query`,
  same search/drag-and-drop/AI-summary behavior, same sheets (`ItemFormRouter`, `SettingsView`,
  `MarkdownImportView`).

**Retired Day tab (`FlightPlanView.swift`) — kept for reference, not currently shown:**
- **Day pager**: `TabView(.page)` with 3 pages (yesterday / today / tomorrow) on iOS; infinite-reset pattern silently snaps back to center page after each swipe. `DragGesture` fallback on macOS.
- **Date header**: "Today" label in accent color when on today; weekday label otherwise. `scope` go-to-today button at the leading edge when not on today.
- **Section cards**: one `RoundedRectangle(cornerRadius: 18)` card per day section. Collapsed (header + count) / expanded (full content). Tap anywhere in the header to toggle. Current section highlighted with accent border.
- **Collapsed header**: section name, time range, `completed/total` badge, and AI summary text (or loading dots).
- **Expanded section body**:
  1. `HFlow` pills for non-deadline items — each pill is `.draggable`
  2. `DeadlineItemRow` entries for timed items
  3. `CalendarEventRow` entries (from DayView's fetch; selected-date only)
  4. `ReminderItemRow` entries (from DayView's fetch; selected-date only)
  5. `+ Add item` link at top
- **Progress ring**: per-section small donut showing raw `completed/total` plan-item counts (filter-independent); green when all done.
- **Open card**: `HFlow` pills for untimed items + any-time `ReminderItemRow`s. Also a drop target.
- **Drag-and-drop**: drop onto any section card or Open card reassigns `daySection` and clears deadline. Drop target highlights with accent border.
- **Filter-driven expand/collapse**: when a filter is active, sections with matching items/events/reminders expand; empty sections collapse. User can manually override afterward.
- **`+ Add item`** inside each section card header links to `ItemFormRouter(date:section:)`
  (originally `ItemForm`; this tab is retired).

**Item form (`Item Form Variants/`):** call sites never present a form directly; they present
`ItemFormRouter` (`init(date:section:)`, `init(item:)`, `init(templateWeekdays:section:)`), which
maps its arguments to an `ItemFormMode` and picks a design from the `itemFormStyle` preference
(`ItemFormStyle`: `classic` = `ItemForm`, `boardingPass` = `ItemFormBoardingPass`). The preference
is a per-device `@AppStorage` value, set in Settings under Prototype, so iPhone and Mac choose
separately. Every design shares `ItemFormViewModel` (including `isRoutine`, `showsDate`,
`formTitle` and the context/weekday toggles) and the `ItemFormSaveFlow` modifier, so only the
presentation differs. Boarding Pass hides the recurring option for one-off items; it appears only
for routines. The router is also the intended seam for a dedicated Mac planning form
(Phase 0.6.2). The design history is in `docs/stories/item-form-prototyping.md`.

**Nav Log tab:** Embedded as a tab. Shows all plan items grouped by date with a filter bar and today indicator. Items are fully interactive in-place: checkbox completes, tap opens edit form, long-press shows Edit/Cancel context menu. Filters (flagged, done, category) are shared state via `@AppStorage`.

**Cards tab (retired):** `CardDeckView.swift` — collapsible stacked section cards with AI
summaries; no `Tab` references it.

**Original Cockpit/Focus tab (retired):** `DaySectionView` (with `NowBarView` and
`DeadlineItemRow`) is the remnant; it is reachable only from its own previews.

**Item types in the day view:**
| Type | Layout | Visual treatment |
|---|---|---|
| Calendar event | Full-width row | 3pt accent bar left, italic title |
| Reminder item | Full-width row | 3pt accent bar left, italic title |
| Deadline item | Full-width row | clock icon + time |
| Day-section item | `HFlow` pill within its section | — |
| Open (any-time) item | `HFlow` pill in Open area | — |

Pending plan items have a completion checkbox and support cancel and (for one-off items only) defer-to-tomorrow via long-press context menu. Completed and cancelled items show with strikethrough and dimmed text. Recurring instances are grouped on a dedicated Habits row (∞ icon). Future dates show ghosted (35% opacity, non-interactive) projections of recurring habit templates instead of real instances.
