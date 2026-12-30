# Implementation Plan

See `architecture.md` for folder structure, data models, and UI direction.

**Naming:** the user-facing tabs are **Cockpit**, **Maintenance**, and **Nav Log** (matching the
labels in `DayView.swift`). Code types keep older names (`CockpitView`, `RoutineView`,
`TimelineView`), and earlier phase entries may still say "Day", "Flight", "Routine", or
"Timeline" for the same things. Likewise, categories are called **Context** in the UI from
Phase 0.2.12 on; code and earlier phase entries still say "category".

## Version 0.1 — Core Functionality (feature-complete, not release-ready)

All 22 phases complete. Core features are working: daily plan view with swipe navigation, recurring
habits/routines, Calendar and Reminders integration, iCloud sync, Markdown import (Foundation
Models), Mac support. Not yet polished for public release — see Versions 0.3–1.0 for rich
content, notifications, settings, device work, UX polish, tech debt, and beta testing.

### ✅ Phase 0.1.1 — Skeleton + Models
- Set up folder structure mirroring MapsPlus
- Copy and rename `Theming/` from MapsPlus (`MapPlusTheme` → `DFPTheme`)
- Copy `Common/Environment.swift` pattern
- Create `AppStorageKeys` enum
- Define `PlanItem`, `PlanCategory`, `DaySection`, `ItemStatus` SwiftData models
- Create `ModelContainers` factory (persistent + in-memory for previews)
- Remove Xcode template boilerplate (`Item.swift`, placeholder `ContentView`)
- Add SwiftUI-Flow package dependency

### ✅ Phase 0.1.2 — Day View (read-only)
- `DayViewModel` — computes sections, filters items, tracks selected date
- `DayView` — sticky header (date nav, filter row stub), scrollable section cards
- `DaySectionView` — collapsible rounded-rect card
- `ItemPillView` — day-section item pill (HFlow layout)
- `DeadlineItemRow` — deadline item row (clock icon, formatted time, title)
- `NowBarView` — red line placed in the correct section
- "Any time" section at bottom (no border)
- Scroll-to-now on appear
- SwiftUI previews with in-memory sample data
- Theme menu wired up (`@AppStorage`, applied at root via `ThemeViewModifier`)
- "Go to today" button (`scope` icon, visible only when not on today)
- Directional slide animation on day navigation (< / > / scope)

### ✅ Phase 0.1.3 — Item Interactions
- Completion checkbox (toggle `.completed`)
- Swipe left → cancel; swipe right → defer to tomorrow
- Long-press menu: cancel / defer / edit
- Missed item logic: past-due `.pending` items move to "any time" area with orange/red tint
- Struck-through deadline on missed items

### ✅ Phase 0.1.4 — Filtering + Categories
- Wire up filter toggle pills (flagged / completed / recurring) to `@AppStorage`
- Horizontally scrollable `CategoryCapsule` row in filter sub-bar
- `CategorySelectionService` (adapted from MapsPlus) — SwiftData-backed `SelectedCategories`
  singleton
- `CategoriesEditView` + `CategoriesEditViewModel` for adding/renaming/deleting categories
- `@Environment(\.categorySelectionService)` injected via `InjectLiveServicesModifier` /
  `InjectMockServicesModifier`
- Filter toggles show active state (accentColor fill) vs. inactive (regularMaterial)
- Follow-up polish: recurring items remain visible by default, add/rename/delete category actions
  now only clear UI state after a successful SwiftData save, and category item counts pluralize
  correctly

### ✅ Phase 0.1.5 — Progress Indicator
- `ProgressRingView` — small donut/ring in header top-right
- Computed from: completed / (total non-canceled items for today)
- Color transitions red → yellow → green via HSB hue sweep as progress increases
- Animates with spring when completion changes

### ✅ Phase 0.1.6 — Add / Edit Item
- `ItemForm` sheet with: title, notes, flagged toggle, date + optional deadline time, recurring
  toggle + day-of-week picker, category selector
- `ItemFormViewModel` (`@Observable @MainActor`)
- Validate and save via `modelContext`; both create and edit modes
- Edit triggered via `@Entry var editItem` environment key injected by `DayView`; "Edit…" context
  menu item in `ItemPillView` and `DeadlineItemRow` calls it
- Add Item button in `DayView` presents `ItemForm(date:)`; "Edit…" presents `ItemForm(item:)`
- Bindings use `Bindable(viewModel).property` pattern since ViewModel is `@Observable @MainActor`

### ✅ Phase 0.1.7 — Calendar Integration
- `CalendarService` protocol + `EventKitCalendarService` live implementation (EventKit full access)
- `MockCalendarService` (#if DEBUG) — returns mock events for today only
- `CalendarEvent` and `CalendarInfo` DTOs in `Services/Calendar/`
- Permission requested on first event fetch in `DayView.fetchCalendarEvents()`
- `NSCalendarsFullAccessUsageDescription` added to `Info.plist`
- `selectedCalendarIDs` added to `AppStorageKeys` (comma-separated; empty = all calendars)
- `CalendarEventRow` — read-only row with colored calendar dot; tap opens Calendar app via
  `calshow:` URL
- Calendar events rendered in each `DaySectionView` (below deadline rows) via
  `calendarEventsForSection(_:from:)` on `DayViewModel`
- Calendar selection UI deferred to Phase 0.5.1 (Settings); all calendars shown by default

### ✅ Phase 0.1.8 — Reminders Integration
- `RemindersService` protocol + `EventKitRemindersService` live implementation (separate
  `EKEventStore` from calendar service)
- `MockRemindersService` (#if DEBUG) — returns two mock items for today: one timed, one undated
- Reminders permission requested lazily on first fetch (`requestFullAccessToReminders()`, iOS 17+)
- `NSRemindersFullAccessUsageDescription` added to `Info.plist`
- `selectedReminderListIDs` added to `AppStorageKeys` (comma-separated; empty = all lists)
- `reminderIdentifier: String?` added to `PlanItem` for future two-way sync tracking
- `ReminderItemRow` — read-only row with list color dot + bell icon + optional time + title
- Timed reminders appear in their matching day section (via `reminderItemsForSection(_:from:)` on
  `DayViewModel`)
- Undated reminders appear in the "Any Time" area as a grouped card of `ReminderItemRow`s
- `EKEventStoreChanged` notification re-fetches both calendar events and reminders on any store
  change
- **Skipped**: two-way completion sync (marking done/deferred writing back to `EKReminder`) —
  decided against, not needed
- **Deferred**: reminder list selection UI — moved to Phase 0.5.1 (Settings)

### ✅ Phase 0.1.9 — Workflow Refinements
- **Spillover** *(removed in Phase 0.2.9 — see note there)*: On app launch (and at midnight if the
  app is open), pending items from any date before today are moved to today. Deadline-based items
  have their deadline cleared and become "any time" items (already flagged as missed). Recurring
  items spill as-is (no duplicate created for the new day). Navigation moves to today after spill.
- **"Past" section**: When viewing today, sections whose time window has already ended are hidden
  from the main section list. Their past calendar events appear in a non-section "Past" area at the
  top of the scroll view. Pending plan items from those sections appear in the "Any Time" area via
  the missed-item logic. Timed reminders from past sections appear in the "Missed" area.
- **"Missed" section**: Dedicated non-section area (above "Any Time") for pending items whose
  specific deadline has passed and for past timed reminders. Uses `DeadlineItemRow` to show the
  missed time.
- **"Any Time" split**: Untimed items and section-based items whose section has ended (but had no
  specific deadline) appear in "Any Time". Deadline-missed items moved to "Missed".
- **Live clock**: A per-minute timer drives `currentSection` and `activeSections` so the Past/Missed
  areas grow in real time as sections end during the day.
- **Projected recurring items**: On future dates, recurring section-based habits that apply to that
  weekday appear as ghosted (35% opacity, non-interactive) pills in their section — a preview of the
  expected day, not yet committed items.
- **Richer seed data**: Recurring habits across all five sections plus timed and untimed items for
  thorough testing.
- **Deferred**: Drag to reorder items between sections → shipped in Phase 0.1.10

### ✅ Phase 0.1.10 — UI Refinements
- **Drag to reassign section**: Long-press any section pill or deadline row to drag it to a
  different day section card. Dropping onto a section sets `item.daySection` and clears any
  deadline. Dragging to "Open" clears both (`daySection = nil`, `deadline = nil`). Each section
  highlights with an accent-colored border while a drag is over it. Added `uuid: UUID` to `PlanItem`
  as a stable drag token. "Open" also acts as a drop target, with an empty placeholder shown when it
  has no items.
- **Calendar / Reminders toggles**: Filter-bar `Calendar` and `Reminders` toggle pills added to the
  filter row (stored in `@AppStorage` as `showCalendarEvents` / `showReminderItems`, both on by
  default). When toggled off, events/reminders are hidden from all sections, Past, Missed, and Open.
- Renamed "Any Time" → "Open" (works for today and all other dates)
- Remaining visual refinements (Calendar/Reminders row treatment, recurring item layout) handled by
  the Paper Plan view (Phase 0.2.4) and Phase 0.8.1

### ✅ Phase 0.1.11 — Timeline View
- `TimelineView.swift` — plan items only (no Calendar events, no Reminders)
- Filter bar with Flagged/Done/Recurring toggles + category capsules (same `@AppStorage` keys as
  DayView)
- Items grouped by date (`Dictionary(grouping:)` → sorted by day); today is always shown even if
  empty after filtering
- "Today" section header uses accent color + bold; past dates are dimmed; future dates are
  full-weight
- `ScrollViewReader` scrolls to today's section on `.onAppear`
- Row shows status icon (checkmark/circle/x), title with strikethrough for done/canceled, and a
  subtitle showing deadline time or day section name
- Tapping any row or the date header dismisses the sheet and calls `viewModel.navigate(to: date)` in
  DayView
- Timeline button (`calendar.day.timeline.left`) added to DayView header (left side, next to `[<]`)
- `navigate(to:)` method added to `DayViewModel`
- Read-only; add/edit deferred to a later phase
- **Deferred**: lazy-load past + future days — done in Phase 0.2.10

### ✅ Phase 0.1.12 — Usability Part 1
Items identified during early real-world use.

- **Remove the Recurring filter toggle**: always show recurring items; grouped habit row makes them
  easy to distinguish visually
- **Auto-hide completed Reminders**: treat completed reminders the same as completed plan items —
  hidden unless the Done filter is active
- **Hide past Calendar events**: treat past-section calendar events as done; hide by default, show
  only if Done filter is active
- **Category filter excludes Calendar & Reminders**: when any category is selected, events and
  reminders are hidden entirely — they are not categorized
- **Time range on section headers**: display the actual hour range (e.g. "Morning · 6–10 AM") so
  there is no ambiguity about what each section covers
- **Tap item → edit**: a single short tap on any item pill or row opens its edit screen directly
- **Always show all five sections**: removed section hiding — past sections stay visible for
  day-at-a-glance reference; only deadline-missed items surface in the "Missed" area
- **Auto-collapse inactive sections + AI summary**: on today, all sections except the current one
  start collapsed; collapsed headers display a one-line AI summary generated via Foundation Models
  (`LanguageModelSession`); live clock tick auto-expands the incoming section; falls back to item
  count badge when Foundation Models is unavailable
- **Grouped item sub-rows**: pending pills → Done row (✓) → Cancelled row (✗) → Habits row (∞
  recurring + ghost projections); completed and cancelled items show with strikethrough; per-pill ∞
  badge suppressed in the Habits row; checkbox shown only on pending items

### ✅ Phase 0.1.13 — Nav & Chrome Rework (Liquid Glass)
- **Retire swipe gestures**: replaced swipe-left-to-cancel and swipe-right-to-defer with long-press
  context menu only (cancel/defer drag zones also removed)
- **Remove sticky header**: entire top header (date row + filter row) removed; no more material bar
  at the top
- **Date label scrolls with content**: weekday + month/day + prev/next chevrons are now the first
  item in the scroll view's LazyVStack; they scroll along with the sections
- **System TabView** (Focus · Timeline · Search) replaces the custom bottom bar; tab bar gets Liquid
  Glass automatically on iOS 26; `Tab(role: .search)` pins Search to trailing edge
- **Add button in toolbar**: `[+]` is a `ToolbarItem(placement: .topBarTrailing)` on the Focus tab,
  sitting outside the filter group so it gets its own glass capsule
- **Toolbar controls on Focus tab**: `NavigationStack` with `ToolbarItemGroup(placement:
  .topBarTrailing)` — filter menu · categories · theme — grouped by the system into a single Liquid
  Glass cluster; settings alone on `.topBarLeading`
- **Active state on filter & theme buttons**: filter uses `.fill` icon + accent color when
  `showFlaggedOnly || showCompleted`; theme uses `.fill` paintbrush + accent color when not
  `.cupertino`
- **Filter icon**: `line.3.horizontal.decrease.circle` (standard iOS filter icon, not sliders)

### ✅ Phase 0.1.14 — Usability Part 2
- Use the app daily for a real period of time — real tasks, real calendar events, real reminders
- Note friction points, readability issues, missing features, visual rough edges, and anything that
  feels off in actual use
- Gather a prioritized list of changes needed before shipping version 1.0
- **"All clear" for completed sections**: when a collapsed section has no remaining pending items
  (all done/cancelled or nothing), display "All clear" in the header instead of an AI summary — a
  small reward for finishing the section
- **Consistent indentation of items in a day section**: regular pending pills now use
  `labeledPillRow(icon: "list.dash", ...)` so they align with the done (✓), canceled (✗), and habits
  (∞) rows — all four pill groups share the same icon-column layout
- **Import Reminder as PlanItem**: long-press a `ReminderItemRow` to get a context menu with "Import
  as Task"; creates a `PlanItem` from the reminder's title, notes, and dueDate (stored as a
  `deadline`, placing it in the right section automatically); stores `reminderIdentifier` for future
  two-way sync; the original reminder is left unchanged
- **Rename day "section" to "segment"**: more in line with the flight/airplane analogy; user-facing
  terminology only for now
- **Animation while waiting for section summary**: while a section summary is being generated by
  local AI, show a "..." animation
- **Section summary reload option**: a small reload icon after an AI-generated section summary lets
  the user generate a fresh summary
- **AI summary quality**: all timed items (deadline plan items, calendar events, and timed
  reminders) are merged and sorted by clock time and appear first; followed by non-recurring one-off
  tasks, untimed reminders, and recurring habits — so the most time-sensitive items always surface
  first in the summary
- *(Several AI-summary bugs found and fixed during this phase — see commit history for specifics;
  not tracked here or in `docs/known-bugs.md`, which only tracks currently-outstanding defects.)*

### ✅ Phase 0.1.15 — Fix Recurring Items / Habits / Routine Behavior
- Implemented a **template + per-day instance model** using a self-referential `@Relationship` on
  `PlanItem`:
  - `isTemplate: Bool` — true for recurring habit templates
  - `template: PlanItem?` — links each per-day instance back to its template
  - `instances: [PlanItem]` — inverse relationship; populated only on templates
  - `isRecurring: Bool` — computed: `isTemplate || template != nil`
- **Materialization**: per-day instances are created lazily when `DayView` loads a date
  (`materializeRecurringInstances(for:)`); only missing instances are created, so it's idempotent
- **Migration**: `migrateOldRecurringItems()` detects old-style recurring items (non-template with
  `recurringWeekdays` set) and converts them to templates on first load
- **`@Query` split**: `allItems` now excludes templates (instances + one-off items only);
  `recurringTemplates` fetches templates only — this ensures templates are never shown as regular
  day items
- **Spillover skips instances**: recurring instances are not spilled to the next day (each day gets
  a fresh instance via materialization)
- **`ItemForm` template-aware**: hides the recurring schedule picker when editing an instance; nav
  title reads "Edit Routine" for templates vs. "Edit Item" for instances
- **`ItemFormViewModel`**: saves recurring schedule and `isTemplate` only on templates/one-offs;
  instances inherit schedule from their template
- **Sheets trigger re-materialization on dismiss**: so newly created templates get instances for the
  current day immediately
- **Materialization is today-only**: future dates never get instances created — they show read-only
  ghost projections instead; past dates retain their historical instances
- **Defer hidden for recurring instances**: "Defer to Tomorrow" is only offered for one-off items;
  recurring instances can only be completed or canceled, since tomorrow's habit appears
  automatically
- Self-referential `@Relationship` (not UUID) used for CloudKit compatibility

### ✅ Phase 0.1.16 — Multi-View UX Experiment
- Added two alternative views alongside the Cockpit (day view):
  - **Cards view** (`CardDeckView`) — vertically stacked section cards; collapsible headers with AI
    summary (or loading dots / count fallback) in collapsed state, full progress ring + item list
    when expanded; current section expanded by default on today; date navigation header; full
    filter/category/theme toolbar; `+ Add item` inside content area
  - **Nav Log** (`TimelineView` renamed) — chronological multi-day list; items fully interactive
    (checkbox completes, tap opens edit form, long-press for Edit/Cancel context menu); Flagged/Done
    filter bar with category capsules
- **Tab renames**: "Focus" → "Cockpit" (`airplane` icon); "Timeline" → "Nav Log" (`book.pages`
  icon); "Cards" tab added (`rectangle.stack` icon)
- **Grid view built and dropped**: iterated on a 2-column grid overview with AI summary tiles;
  removed after review — three views is the right number
- All three views (Cockpit, Cards, Nav Log) are live for extended usability testing before deciding
  what stays in 1.0

### ✅ Phase 0.1.17 — iCloud Sync
*Moved up from Version 2.0 — planning on Mac and executing on iPhone is the core workflow.*
- Added `iCloud.com.patmcg.DailyFlightPlan` to `com.apple.developer.icloud-container-identifiers` in
  entitlements (Background Modes + remote-notification were already in `Info.plist`)
- Updated `ModelContainers.persistentContainer()` to use `cloudKitDatabase:
  .private("iCloud.com.patmcg.DailyFlightPlan")`
- Removed `@Attribute(.unique)` from `PlanCategory.name` — CloudKit cannot enforce uniqueness
  constraints; uniqueness is already enforced in `CategoriesEditViewModel` in code
- **`SelectedCategories` removed from SwiftData**: CloudKit requires all relationships to have
  inverses; `SelectedCategories.categories` had no inverse on `PlanCategory`. Migrated to
  `UserDefaults`-backed `CategorySelectionService` (device-local filter state intentionally not
  synced)
  - `AppStorageKeys.selectedCategoryNames` added for the new storage key
  - `CategorySelectionService` rewritten as a plain `@Observable` class using `UserDefaults`; no
    longer needs `ModelContext`
  - `SelectedCategories.swift` deleted from the project
  - `InjectLiveServicesModifier` / `InjectMockServicesModifier` updated to use `@State private var
    categoryService = CategorySelectionService()` (stable across re-renders; no `modelContext`
    dependency)
- Self-referential `@Relationship` on `PlanItem` (template ↔ instances) verified compatible: both
  sides have explicit inverses, `.nullify` delete rule, and optional to-one side — all CloudKit
  requirements met
- **Note**: CloudKit schema must be initialized in the CloudKit Console before first production
  release; use the DEBUG schema initialization flow from Apple docs if needed before shipping

### ✅ Phase 0.1.18 — Mac Support
*Moved up from Version 2.0 — needed alongside iCloud sync for the plan-on-Mac, execute-on-iPhone
workflow.*
- Project already had `TARGETED_DEVICE_FAMILY = "1,2,7"`, `SUPPORTED_PLATFORMS` including `macosx`,
  and `MACOSX_DEPLOYMENT_TARGET = 26.5` (later lowered to `26.2`, alongside
  `IPHONEOS_DEPLOYMENT_TARGET` and `XROS_DEPLOYMENT_TARGET`, to support an older iPhone — see "Allow
  running on my old iPhone" commit; both test targets' deployment targets were aligned to match) —
  no project file changes needed at the time
- Created `Common/ViewExtensions.swift` with platform-conditional View + `ToolbarItemPlacement`
  extensions:
  - `inlineNavigationTitle()` — no-op on macOS (`.navigationBarTitleDisplayMode(.inline)` is
    iOS-only)
  - `.trailingBar` / `.leadingBar` — resolves to `.automatic` on macOS (`.topBarTrailing` /
    `.topBarLeading` are iOS-only)
- Applied `inlineNavigationTitle()` across `DayView`, `CardDeckView`, `TimelineView`, `ItemForm`,
  `CategoriesEditView`
- Applied `.trailingBar` / `.leadingBar` in `DayView` and `CardDeckView` toolbar items
- Fixed `.listStyle(.insetGrouped)` → `#if os(macOS) .inset #else .insetGrouped #endif` in
  `TimelineView`
- **Deferred**: keyboard shortcuts, VoiceOver testing — deferred until post-iCloud sync when the
  Mac workflow can be exercised end-to-end (menu bar integration and window minimum size moved to
  Phase 0.8.1 — Full-App UX Audit)


### ✅ Phase 0.1.19 — UX and Usability Sprint
Mac and iCloud sync usability testing, plus day-view UX experiments and aviation-themed polish.

- **Mac Calendar/Reminders fix**: Added `com.apple.security.personal-information.calendars` and
  `com.apple.security.personal-information.reminders-data` sandbox entitlements to the macOS app —
  EventKit access was silently blocked without them
- **ItemForm scrollable on macOS**: Categories section wrapped in a `ScrollView` with `maxHeight:
  200` so the form fits on screen regardless of category count
- **Flight Plan view** (`FlightDeckView.swift`, struct `FlightPlanView`) — new primary day view
  replacing the Cockpit tab:
  - Left/right swipe between days: `TabView(.page)` infinite-reset pattern on iOS (3 pages:
    yesterday/today/tomorrow; snap back to center page silently after each swipe); `DragGesture`
    fallback on macOS
  - Card-based layout: one collapsible `RoundedRectangle(cornerRadius: 18)` card per day section,
    matching `CardDeckView` style
  - "Today" label in the date header when viewing today (accent colored); `scope` go-to-today button
    appears on non-today dates at the leading edge
  - Section cards: collapsed (header only, with count and AI summary text) / expanded (full item
    list, `+ Add item` link); full-area tap target on the entire header
  - Progress ring per section: always shows raw `completed/total` plan-item counts, unaffected by
    filters; green when all done
  - `HFlow` for non-deadline items (pills); `DeadlineItemRow`-style rows for timed items
  - Filter-driven expand/collapse: when a filter is active, sections with matching items
    auto-expand; sections with no matches collapse; user can still manually override afterward
  - Calendar events and Reminders: shown in expanded section cards (`CalendarEventRow`,
    `ReminderItemRow`) and in the Open card; passed from `DayView` (which already fetches them);
    only shown for the currently-selected date (side swipe pages get plan items only)
  - Drag-and-drop between sections: pills are `.draggable`; each section card and the Open card are
    `.dropDestination`; drop target highlights with accent border
  - Filter menu includes Calendar Events and Reminders toggles (with Divider before them)
- **Tab restructure**: Cockpit and Cards tabs commented out; four active tabs:
  - **Day** (`airplane`) — Flight Plan view (primary day view)
  - **Log** (`checklist`) — Nav Log / Timeline
  - **Routine** (`infinity`) — `ContentUnavailableView` placeholder for future routine editing
  - **Comm** (`apple.intelligence`) — `ContentUnavailableView` placeholder for future AI chat
- **macOS keyboard shortcuts**: `Cmd+1`–`Cmd+4` switch between the four active tabs; implemented as
  hidden zero-size `opacity(0)` buttons in an `.overlay` (`.hidden()` would disable keyboard
  shortcut dispatch)
- **Routine items row**: in expanded section cards, recurring (routine) pills are separated from
  regular pills onto their own `HFlow` row with a single `∞` icon at the leading edge; per-pill
  infinity badge suppressed (`showRecurringBadge: false`); regular pills get a matching
  `calendar.day.timeline.left` icon for visual symmetry
- **Notes indicator on pills**: `ItemPillView` shows a `note.text` icon (`.tertiary`) after the
  title when `item.notes` is non-empty — a subtle at-a-glance signal that notes exist
- **Progress row in Flight Plan view**: `progressRow(for:)` shows a `ProgressRingView` + completion
  text ("All done!" / "N of M complete" / "No items planned") at the bottom of each day's scroll
  content
- **Overdue section badge**: when viewing today and a section's time window has passed with pending
  items remaining, the header count shows `! N/M` in orange; all-done sections show `✓ N/N` in green
- **Reminders deep link**: tapping a `ReminderItemRow` opens the Reminders app via
  `x-apple-reminderkit://` URL; an `arrow.up.right.square` icon at the trailing edge signals the
  deep link; "Open in Reminders" also in the context menu

### ✅ Phase 0.1.20 — Routine View
- `RoutineView.swift` — recurring habit template management
- Items grouped by weekday pattern (Every Day / Weekdays / Weekends / custom); each pattern is a
  card
- Within each card, items are subdivided by day segment; timed items get a full-width deadline row,
  untimed items flow as `HFlow` pills
- Tap any pill/row → opens `ItemForm(item:)` to edit the template; long-press → Edit / Delete
  context menu
- Drag pills between cards to reassign their weekday pattern
- `+` button in toolbar and per-card add button → `ItemForm` pre-wired for that weekday pattern
- Custom weekday sections: `+` in toolbar opens a weekday-circle picker; delete with confirmation
  (severs templates from historical instances, which become standalone records)
- Empty card state shows "No routines yet." inline
- Wires into the existing `Routine` tab (`AppTab.routines`) in `DayView`
- **Visual refinements (post-initial):** card backgrounds match FlightPlanView (`.background` fill,
  0.5pt border, subtle shadow); headers use `.title2.bold()` font and `accentColor.opacity(0.04)`
  tint; tap header to expand/collapse each card (all start expanded; collapsed state shows name +
  item count in `.headline` + `.caption`)

### ✅ Phase 0.1.21 — Markdown Import
Paste markdown or plain text (e.g. a Things export) → Foundation Models parses it → modal review
list → save or cancel.

- **Entry point**: `arrow.down.doc` button in the Flight Plan toolbar (leading bar, next to the
  gear)
- **Two-step sheet** (`MarkdownImportView`):
  1. **Paste step**: `TextEditor` pre-populated from the clipboard; "Parse" button triggers the AI
     parse
  2. **Review step**: list of proposed items with section chip and recurring badge; swipe-to-delete;
     "Add N" commits and dismisses; "← Back to text" returns to step 1
- **Foundation Models structured generation**: `@Generable ParsedTask` (title, section, isRecurring,
  schedule) wrapped in `@Generable ParsedTaskList`; `LanguageModelSession` with task-extraction
  instructions; graceful fallback (regex strip) when `SystemLanguageModel.default.isAvailable` is
  false
- **Date handling**: all imported items land on `viewModel.selectedDate` regardless of any date
  string in the input (e.g. "08/22/2026" is stripped, not parsed as the item's date)
- **Recurring items**: items marked recurring by the model are saved as templates with `isTemplate:
  true`; non-recurring items saved as one-off `PlanItem`s; weekday schedule parsed from "everyday" /
  "weekdays" / "weekends" / comma-separated abbreviations (mon, tue…)
- **Section mapping**: AI outputs one of firstThing / morning / midday / afternoon / evening /
  bedtime / open; "open" (or unknown) → `daySection = nil` (any time)
- Wired into `DayView` via `onShowImport` callback on `FlightPlanView`; sheet dismissal triggers
  `materializeRecurringInstances` so any new templates immediately appear as today's instances

### ✅ Phase 0.1.22 — Chat / Quick Entry (Natural Language) *(removed — see Phase 0.2.2)*
Implemented as a focused Q&A chat on the Comm tab; item creation via Foundation Models tool calling
added in a follow-up pass. The Comm tab and all code below were removed in Phase 0.2.2 — too buggy
and not useful enough to keep, especially with Markdown Import (Phase 0.1.21) already covering the
"get my stuff into the app quickly" need. Left here for history.

- **`CommView`** (`CommViewModel`) replaces the placeholder on the Comm tab
- **Context injection**: today's and tomorrow's plan items (with section, status, deadline) are
  serialized into the `LanguageModelSession` system prompt on tab appear; pre-computed aggregate
  counts (completed/canceled/pending) prevent model from miscounting; "ghost" recurring habits from
  templates included in tomorrow's context
- **Streaming responses**: `streamResponse(to:)` → `for try await snapshot in stream` — response
  text streams live into the bubble as it generates
- **Typing indicator**: three animated dots while awaiting the first token
- **Unavailability**: `ContentUnavailableView` shown when `SystemLanguageModel.default.isAvailable`
  is false
- **Tool calling — item creation**: `CreateItemTool` (`Tool` protocol) with `@Generable Arguments`
  (title, section, isRecurring, schedule, isTomorrow); results queued via `ItemCreationQueue` actor
  and committed to SwiftData after each streaming response; supports both one-off and recurring
  (template) items for today or tomorrow

**Original quick-entry brainstorm (never built as written; kept because Phase 0.2.7's single-item
AI quick-add reuses the `@Generable` shape sketched here):**

- Consider adding a local AI-based chat mode *on its own new tab*, where you can use natural
  language to do whatever:
  - Quick-enter new items — e.g. "Call dentist tomorrow at 2pm", "Run every weekday morning", "Buy
    milk — flagged"
  - Ask questions about your day
- Replace (or augment) the "Add Item" button with a free-text entry field?
- Possible paid upgrade eventually — make sure the quality is good first!
- On submit, pass the raw text to **Apple Foundation Models** (`FoundationModels` framework,
  on-device) using a `@Generable` struct for structured output:
  - `title: String`
  - `notes: String?`
  - `date: String?` (relative, e.g. "tomorrow", "next Monday" — resolved to `Date` post-generation)
  - `deadlineTime: String?` (e.g. "2pm")
  - `daySection: String?` (e.g. "morning", "evening")
  - `isRecurring: Bool`
  - `recurringWeekdays: [String]?`
  - `isFlagged: Bool`
- Resolve relative date strings to concrete `Date` values after generation
- Create and save a `PlanItem` from the structured output, applying it to the current day (or the
  parsed date if explicit)
- Show a brief inline confirmation row (the created item) after each submission, allowing the user
  to keep entering more items — repeat until dismissed
- Fall back gracefully if Foundation Models is unavailable (device too old, OS < 26): show a toast
  and open `ItemForm` instead
- Full `ItemForm` remains available via a detail button on the confirmation row for tweaks

---

## Version 0.2 — UX Refinements (not release-ready)

Improves existing features based on real use — mostly better UX on the three tabs (Cockpit,
Maintenance, Nav Log), but a few small new capabilities rode along because they were too small or too
tied to the refinement work to wait for a dedicated feature phase:
- Phase 0.2.5: the past-day Flight Report, all-day Calendar events, and the persisted day
  intention/flight name (`Day` model)
- ~~Phase 0.2.6: local notifications for deadline items~~ — moved to Phase 0.4.1 on 2026-12-26
  (it will use the default segment boundaries; Custom Day Segments & Schedules is in Future Plans)
- Phase 0.2.7: single-item AI quick-add (on-device Foundation Models), grouped with import
  refinements — see that bullet for why it doesn't repeat Phase 0.2.2's removal
- Phase 0.2.9: the missed-items review flow that replaces automatic spillover

### ✅ Phase 0.2.1 — Routine View Refinements
- **Segment cards match Day view visual language**: within each schedule card, day-segment groups
  (Morning, Midday, etc.) are now their own collapsible `RoundedRectangle(cornerRadius: 14)` cards
  with `.background(.background)` fill, matching `FlightPlanView`'s section cards; header shows
  segment name + time range + item-count badge; title enlarges (`.headline` vs.
  `.subheadline.bold()`) when expanded
- **Per-segment "Add item" button**: each expanded segment has an `+ Add item` button that opens
  `ItemForm` pre-filled with both the schedule's weekday pattern and that segment's `DaySection` —
  required a new combined `ItemForm(templateWeekdays:section:)` / `ItemFormViewModel` initializer
  (previously only one or the other could be set at once)
- **AI summary on collapsed segments**: collapsed segment headers show a one-line summary of routine
  content, generated via Foundation Models (`LanguageModelSession`) — same pattern as the Day view's
  section summaries; cache is keyed by schedule name + day-segment and invalidated whenever any
  template's title, section, deadline, or weekday pattern changes; empty segments show "No routines"
- **`quickSummary(for:)` deterministic fallback**: `SystemLanguageModel` (Apple Intelligence) is
  unavailable in the iOS Simulator, so a local fallback joins item titles/times (e.g. "Coffee ·
  Stretch · Journal 7:00 AM +1 more") and is shown whenever no AI summary is cached yet — also
  covers AI failures/guardrail rejections on real devices, not just the Simulator
- **Tab reorder**: Routine now appears before Log in the tab bar (Day / Routine / Log / Comm). macOS
  keyboard shortcuts in `DayView.swift` match this order (`Cmd+1` Day, `Cmd+2` Routine, `Cmd+3` Log,
  `Cmd+4` Comm) *(Comm tab and its shortcut removed in Phase 0.2.2)*
- **Drag and drop between segments**: each segment card is now its own `.dropDestination`, nested
  inside the schedule card's existing one — dropping directly on a segment sets `daySection` (and
  clears `deadline`, matching `FlightPlanView`'s drop convention); since the segment target sits in
  front of the card-level one, a cross-card drop landing on a segment reassigns weekday pattern
  *and* day-section in one motion via the new `reassignSegment(uuidString:to:pattern:)`, while
  dropping on the card's header/padding (outside any segment) still falls through to the original
  card-level `reassign(uuidString:to:)` for a pattern-only move
- **Fix: empty schedule cards had no segment drop targets**: `scheduleCard` used to render just a
  "No routines yet." placeholder — no `segmentCard`s at all — whenever a weekday pattern had zero
  items, since `sortedSegments(for:)` already returns all six segments regardless of item count.
  That made an empty card's segments unreachable for drops, so a drag onto e.g. an empty "Weekends"
  card could only hit the outer card-level handler (pattern-only, `daySection` untouched) — placing
  an item into a specific segment on an empty card took two drags. Now segment cards always render
  (each showing its own "No routines yet." + Add item when empty), so every segment is a drop target
  from the start
- **Note**: the open-ended "UX audit and fix" item originally tracked here was folded into a
  holistic full-app UX pass — see Phase 0.8.1 under Version 0.8

### ✅ Phase 0.2.2 — Remove Comm Tab
Superseded by this decision all the open refinement items originally listed here (terminal-style
appearance, conversation reset, copyable responses, error recovery, suggested follow-ups, AI
disclaimer) — none apply to a feature that no longer exists.

- **Removed, not refined**: the Comm tab was buggy and not very useful in practice; Markdown
  Import (Phase 0.1.21) already covers the "get my stuff into the app quickly" need that chat-based
  quick entry (Phase 0.1.22) was reaching for
- Deleted `Views/CommView.swift` (`CommView`, `CommViewModel`, `MessageBubble`)
- Removed the `Comm` tab and its `AppTab.chat` case from `DayView`; dropped the macOS `Cmd+4`
  keyboard shortcut along with it
- **Note**: the "UX audit" item originally tracked here was folded into a holistic full-app UX
  pass — see Phase 0.8.1 under Version 0.8, which has also had its Comm-specific bullet
  removed now that the tab is gone

### ✅ Phase 0.2.3 — Global Filter Sheet + Category Management
Full design in `docs/plans/global-filter-sheet-plan.md` and `docs/plans/category-selector-plan.md`;
implementation notes/deviations are recorded at the end of each.

- **Filter button**: a single toolbar `FilterToolbarButton` on each tab (Cockpit/Maintenance/Nav Log),
  not a floating button or `Tab(role: .search)` — opens `FilterSheetView` as a true anchored
  popover on iPhone (see implementation notes for the explicit sizing this needed)
- **Filter sheet**: a **General** section (category selection via an embedded
  `CategoriesSelectFlow`, flagged-only) plus a **Specific** section that adapts to whichever tab
  is active (Cockpit: completed/routines/calendar/reminders; Nav Log: completed-only/missed-only;
  Maintenance: none) — replaces the old per-view filter menus (FlightPlanView's toolbar menu,
  Timeline's inline filter bar) outright
- **Category editing lives in the same sheet**: the "Edit" button inside the embedded
  `CategoriesSelectFlow` presents the existing `CategoriesEditView` as a sheet
- **New behavior**: Routine gained category filtering for the first time (it had none before)
- **Added along the way**: a "go to today" button and red/bold "TODAY" header styling on
  `TimelineView`, matching the Day view's "NOW" treatment
- **Search moved out of the shared sheet onto each tab individually** *(2026-10-05)*: search
  originally lived as a General-section text field in `FilterSheetView`, applying to
  Cockpit/Maintenance/Nav Log alike. Felt awkward sharing a popover that disappears with filter toggles
  that persist, so it was pulled out entirely and rebuilt as a per-tab feature — a dedicated
  `magnifyingglass` toolbar button toggles a small `TextField` pinned above the content via
  `.safeAreaInset(edge: .top)`, filtering in real time with no Form/sheet chrome. Shipped on
  Nav Log first; `SearchToggleButton`/`InlineSearchField`
  (`Views/Components/InlineSearchBar.swift`) were then extracted and reused to bring the same
  feature to Cockpit and Maintenance too, each with its
  own local search state (not shared across tabs). See `global-filter-sheet-plan.md`'s
  implementation notes for detail.
- **Day's "Go to Today" button moved into the toolbar** *(2026-10-05)*: previously an inline
  `scope` button shown only when not viewing today, positioned next to the date label inside the
  scrollable content. Moved to `FlightPlanView`'s trailing toolbar, always visible but disabled
  while already on today — matching `TimelineView`'s existing toolbar placement for the same
  action.

### ✅ Phase 0.2.4 — Paper Plan View (replaces Day tab)
Started as a design-sprint experiment (visual-style-only, same `DayViewModel`/functionality as the
Day tab) and ended up good enough to keep as the app's primary view, retiring the Day tab.

- **New `PaperPlanView.swift`** — a "filed flight plan" paper aesthetic: monospaced type (IBM
  Plex Mono, bundled under `Theming/Fonts/` and registered via `Info.plist`'s `UIAppFonts`), flat
  black borders with hard (non-blurred) offset shadows instead of rounded/blurred cards, a
  cream/tan background. Tokens live in `Theming/CockpitStyle.swift`, separate from `DFPTheme`
  since this is a fixed look for one tab, not a user-selectable app-wide theme.
- **Dark mode ("Paper Night")**: all `CockpitStyle` colors are adaptive (`UIColor`/`NSColor`
  dynamic providers), switching to a near-black background, dark slate card surfaces, and light
  borders/text automatically with the system appearance.
- **Day tab retired, not deleted**: `FlightPlanView` and its `Tab("Day", …)` entry are commented
  out in `DayView.swift` (not removed) in case of revival. The renamed **Cockpit** tab (formerly
  "Paper" and, briefly, "Flight") moved to the first position; tab order is now Cockpit /
  Maintenance / Nav Log. macOS shortcuts renumbered (`Cmd+1` Cockpit, `Cmd+2` Maintenance,
  `Cmd+3` Nav Log).
- **Day navigation via buttons, not swipe**: `FlightPlanView`'s 3-page `TabView(.page)` pager
  (yesterday/today/tomorrow) was dropped in favor of a single `ScrollView` plus explicit `←`/`→`
  arrow buttons flanking the date heading. Root cause: a paging `TabView` wrapping multiple
  `ScrollView`s confuses iOS's heuristic for which scroll view to track for Liquid Glass bar
  transparency/blur (see `UIViewController.setContentScrollView(_:for:)` docs) — with only one
  unambiguous `ScrollView` in the hierarchy, the system correctly tracks scroll position and the
  toolbar/tab bar render as proper transparent glass with real content blurring behind them,
  instead of a static backdrop color. Trade-off: day-switching is now a release-triggered
  transition, not true finger-tracking paging.
- **Yellow highlighter instead of a flag icon**: flagged items show a highlighter-yellow
  rectangle behind the title text rather than a flag glyph; same treatment used for the "Today"
  badge and the active day-section's name in its header.
- **Flight Status card**: a bordered box below the date heading with a square proportional
  progress indicator (`completed/total`), a status line ("Plan active" / "All done!" / "No items
  planned"), a mock flight number (`DFP` + date in `YYYYMMDD`), a "Next up at HH:MM" line, and a
  "Route / Intentions" line listing all six day sections in order, bolding each one once every
  item assigned to it is completed.
- **Briefing row**: a thin rule-bordered strip below the Flight Status card with the live time of
  day, a live countdown to midnight, and a count of outstanding flagged items — the first two tick
  every second via `SwiftUI.TimelineView(.periodic(from:by:))` rather than the shared
  `DayViewModel` clock (which only updates per-minute for the rest of the app).
- **`DayViewModel` additions** (extracted from view-local logic so they're covered by unit
  tests): `nextUpcomingDeadline(from:referenceDate:)` and `outstandingFlaggedCount(from:)`, both
  exercised by new cases in `DayViewModelTests.swift`.
- **Deviation**: an earlier "same basic layout, just change colors/fonts/borders" constraint from
  partway through the sprint was superseded by later explicit requests to restyle the day header,
  add the Flight Status/briefing/Route rows, and drop swipe navigation — the view ended up a
  genuine redesign, not a reskin.

### ✅ Phase 0.2.5 — Cockpit View Refinements
- **✅ Up Next + Passed: consolidated timed items and missed items** *(priority — do first)*: put
  time-specific commitments front and center at the top of the Cockpit view, ahead of the day
  sections, and pull open items whose moment has passed into one quiet place. Replaces the
  earlier "Consolidated timed-items list" and "Auto-drop missed items?" bullets.
  - **Up Next**: every timed entry that isn't over, in one list. Sources: Calendar events,
    Reminders with a time, and plan items with a time (deadline items). Sorted by time; each
    source keeps its existing row style (see the Calendar/Reminders visual-treatment bullet
    in Phase 0.8.1). The next upcoming item gets a highlighter bar and a countdown ("in 42 min");
    the
    rest are compact rows beneath it. Drawn directly on the page background — no card, border,
    shadow or header fill — so it doesn't look like a day segment. The header collapses and
    expands like a segment's (chevron, spring animation; open by default), and the countdown
    chip stays visible while it's collapsed. A Calendar event stays here until it ends. Entries
    appear
    here only, not also in their day section, so there are no duplicates. Plan items and
    reminders stay completable from the list. Respects the View-menu toggles (Calendar Events,
    Reminders, Completed, Flagged Only) and the category filter.
  - **Passed**: one area, expanded by default (tap the header to collapse), headed "Passed",
    placed right before the current segment. A single list, oldest first, with no per-row
    labels. It holds things whose moment has gone: pending plan items past their deadline,
    every Reminder past its due time (completed ones too, when the Completed filter lets them
    through), and untimed pending items — Maintenance (routine) ones included — whose day
    segment has ended. Plan items get "Move to Now" (current segment, untimed) in their context
    menu alongside the checkbox (done) and Cancel. Today only; items left on earlier days stay
    with the Phase 0.2.9 review flow, which should share these row actions.
    - *Look:* orange italic title with a clock-alert icon; the items inside are italic too. No
      card, border, tint or shadow — like Up Next it sits directly on the page background, so
      neither reads as a day segment. No count in the header.
    - *Layout:* plan items are the same flow-layout pills as the segments, draggable onto any
      segment (italic, with the time they were due); Reminders are read-only so stay as rows,
      interleaved in oldest-first order (neighboring plan items share one flow layout). Dropping an
      open item onto an already-ended segment is refused (it would just
      count as passed again); the drag springs back.
    - *AI summary:* while collapsed, the header shows a one-line on-device summary of what's
      left (like a collapsed segment), with the loading dots while it generates. It regenerates
      when the contents change; state lives in `DayViewModel` (`passedSummary`) alongside the
      per-segment summaries rather than inside them.
    - *Bulk actions* (when expanded): "Move all to now" and "Cancel all" (with a confirmation),
      for the plan items in the list. Reminders are read-only, so they're left alone.
  - **Stays in its segment**: completed or canceled plan items whose time has passed, plus all
    untimed items in the current or later segments.
  - **Ended Calendar events are shown nowhere**: they can't be completed or acted on, so once
    an event ends it drops out of Up Next without moving to Passed or back into a segment.
    (An event in progress stays in Up Next until it ends.)
  - **Empty Segments** view option (View menu, on by default): off hides segments with nothing
    to list. A past segment goes empty on its own once its open items move to Passed, and only
    shows again while completed plan items are visible in it — Calendar events and Reminders
    never keep a segment alive. The current segment always stays, for its NOW marker and Add
    item button.
  - *Done:* the partitioning lives in `DayViewModel+Agenda.swift`
    (`agenda(items:events:reminders:)`, `sectionItems(from:)`, `countdownLabel(for:)`), covered
    by `DayAgendaTests`. `CockpitView`
    renders `upNextCard` and `passedCard`; the sections' progress counts exclude
    items shown in Up Next or Passed. **Deviations:**
    - *All-day events (added after the first pass, which skipped them):* `CalendarEvent` now
      carries `isAllDay` and `EventKitCalendarService` no longer filters them out. They get
      their own collapsible card, `allDayCard`, above Up Next and styled like it. It's titled
      "Today" when viewing today and "All Day" on other days, and the count stays visible while
      collapsed. They have no time, so they're listed apart from Up Next and never count as
      passed. `DayViewModel.agenda(...)` returns them in `DayAgenda.allDay`.
    - Row actions are in the context menu — swipe actions don't work outside a `List`.
    - On future days the Up Next card is titled "Scheduled" and lists every timed entry; there
      is no Passed area. Past days skip both and show the Flight Report instead.
    - An earlier version had a combined "Past" area with Passed/Missed tags, held ended Calendar
      events, and excluded routines. Dropped after trying it: tags were redundant, events
      belong in their segment, and open routines in an ended segment read as inconsistent.
    - Because timed entries moved out of the sections, the per-section AI summaries cover only
      what remains in each section.
- **✅ Past-day Flight Report**: any day before today shows a read-only report instead of the live
  layout. Same on-the-page style as Up Next, with sections for Completed, Missed (open items;
  orange like Passed) and Canceled. Empty sections are omitted, and a collapsed header's count
  isn't highlighted. Calendar events and Reminders are left out entirely. The flight card's
  caption reads "Flight Report" above the flight number, and the briefing row recaps
  "N done · N missed". Hidden on past days: the Add item button, ROUTE line, DESTINATION label
  (the note itself stays editable), NOW marker, "Next up" line, countdown, and Open drop target.
  - *Done:* `DayViewModel.isPastDay` and `pastDayReport(items:)` (`DayViewModel+Agenda.swift`,
    covered by `DayAgendaTests`); `CockpitView.pastDayReportView`. **Deviations:** `PlanItem`
    stores no completion time, so rows show the item's scheduled deadline, if any. The Completed
    filter is forced on for a past day (Flagged Only, Maintenance, search and category filters
    still apply). The flight name stays editable. The View Options menu disables Completed,
    Calendar Events, Reminders and Empty Segments on a past day, since the report ignores them.
- **✅ Toolbar rework — separate categories from view settings** *(priority — do second)*:
  split the Cockpit toolbar's current single filter entry point into two distinct controls.
  - **Categories selection**: its own toolbar button, opening the existing category selection
    flow (Phase 0.2.3's `CategoriesSelectFlow`) and nothing else.
  - **View settings menu**: a simple `Menu` of toggles for what the view shows — routines
    (Maintenance), completed items, and similar display options — so they can be flipped in
    one tap without opening the filter sheet. Candidates: Routines, Completed, Calendar
    events, Reminders, Flagged only. Reuses the existing filter state in `DayViewModel`;
    the filter sheet keeps whatever doesn't fit a quick toggle. Also a view option to toggle
    UPPERCASEd items on/off.
  - Replaces the earlier generic "Clean up toolbar" bullet; coordinate with "Clean up
    filtering" below.
  - *Done:* `CategoriesToolbarButton` (a `tag` icon opening `CategoriesSelectFlow` alone in a
    popover) and `CockpitViewMenu` (a `camera.filters` `Menu` with Flagged Only, Completed,
    Maintenance, Calendar Events, Reminders, and UPPERCASE toggles) replace the Cockpit's
    `FilterToolbarButton`. Both icons accent-fill when non-default. **Deviations:** the menu
    toggles share the existing `@AppStorage` keys rather than going through `DayViewModel`;
    `FilterToolbarButton`/`FilterSheetView` remain for Maintenance and Nav Log. The new
    `uppercaseText` key drives a `cockpitUppercase()` modifier (`ViewExtensions.swift`) that
    replaced every hard-coded `.textCase(.uppercase)` in `CockpitView`; `CategoryCapsule`'s own
    uppercasing is unchanged.
    Follow-up to declutter: Export Day Plan moved into a leading "More" menu (with Settings and
    Import), and the toolbar date picker was removed in favor of tapping the date heading
    (`DatePickerToolbarButton` generalized and renamed `DatePickerButton`, taking a label closure).
    The trailing toolbar is now Search, View, and Categories (Search was later replaced by a
    pull-down gesture, below).
- **✅ Move the date** (e.g. "OCT 20") *above* the day of week in the title area, next to
  yesterday/today/tomorrow if applicable. This creates a more consistent and space-efficient
  layout. Done in `CockpitView.dayLabelText(for:)`: the date and the relative-day label now
  share one `HStack` row above the weekday; the date stays muted and the label keeps its
  existing styling.
- **✅ Visual treatment of recurring items / habits**: make habits stand out in a more intuitive way;
  switched to a wrench icon that matches the Maintenance tab with a wrench icon.
- **✅ Call the routine items area "Maintenance"**: the recurring-items row in each segment
  (currently
  marked with the `∞` icon) gets the user-facing label "Maintenance", in keeping with the flight
  analogy.
- **✅ Search: swipe-down gesture and focus**: replace the Cockpit toolbar's Search button with a
  swipe-down (pull-to-reveal) gesture that brings up the inline search bar, then remove the
  button so the trailing toolbar is just View and Categories. While search and filters are
  active, hide unmatched segments.
  - *Done:* overscrolling the Cockpit's `ScrollView` past 70 pt (`onScrollGeometryChange`)
    reveals `InlineSearchField` and focuses it. The Search button is gone, so the trailing toolbar
    is now just View and Categories. **Deviations:** the field gained an optional Cancel button
    (`onCancel`, which clears the text; Esc triggers it) since there's no toolbar toggle to
    dismiss it. Because a gesture alone isn't reachable by keyboard, mouse, or VoiceOver users,
    there are also a "Search" item in the leading More menu, a Cmd+F shortcut (hidden button, as
    with the tab shortcuts), and a "Search" accessibility action on the date heading. While
    searching, or with Flagged Only or a category filter on, only segments with matches show
    (overriding the Empty Segments setting and the always-visible current segment). Maintenance
    and Nav Log keep their toolbar search toggle. Needs on-device testing for threshold feel and
    for any interaction with the Liquid Glass bar tracking.
- **✅ Clean up filtering**: The filtering needs some UX updates
- **✅ Day intention note**: a short freeform text field on the Day view for what the user wants to
  get out of the day — consolidates the "Day note area" and "Today's Destination" ideas previously
  tracked separately under Phase 0.8.2 (now cross-referenced there, not duplicated); pulled
  forward here since it's a small, self-contained addition.
  - *Done (persisted; see [day-model-plan.md](plans/day-model-plan.md)):* the Flight Status
    card has a tap-to-edit flight name (inline `TextField` in the "FLIGHT" caption, pre-filled
    with the computed `DFP YYYYMMDD` as real text so the date needn't be retyped; blank or
    unchanged text keeps tracking the default) and an editable "DESTINATION" field for the
    intention (multi-line, up to 3 lines) that replaces the old "Plan active" / "All done!" /
    "No items planned" status line, beside the progress box. Both are stored in a new `Day`
    SwiftData model (CloudKit-synced) and appear in the Markdown day export header
    ("Flight:" / "Destination:"). Settings' "delete items" leaves `Day` rows alone, since its
    alert doesn't mention them.

### Phase 0.2.7 - Import UX Refinements
**Shared Intake Review** *(added 2026-12-26)*: paste import, Luggage (Phase 0.2.17) and the
missed-items review (Phase 0.2.9) are one idea with three sources: take a batch of candidate items
and selectively commit them to a day, usually today. This phase builds the shared review step by
extracting it from `MarkdownImportView` / `MarkdownImportViewModel`, and paste import is its first
source.
- **Candidates**: a source-agnostic model for one reviewable item: title, note, contexts, segment,
  flag, target date, a possible-duplicate link, and the per-item choice. Each source only produces
  candidates; the review list doesn't know where they came from.
- **Sources differ in two places only**: how candidates are produced (text sources run the
  parser, Foundation Models with the regex fallback; missed items are already structured
  `PlanItem`s, so no parsing) and how they're committed (text sources *create* new items; missed
  items *mutate* existing ones: pull forward sets the date, cancel cancels, leave does nothing).
  So a source supplies its own per-item actions and its own commit.
- **Everything below that touches the review list is shared**, so the missed-items review gets it
  for free: notes, flag toggle, context and segment pickers (including the drag-and-drop views),
  duplicate flagging, and the target date. Batch operations should also line up with Phase
  0.2.16's select mode.
- **Decided 2026-12-26 — design needs a proper spec first**: a first pass at the shared review
  (paper-style list, segment cards, per-row controls) was built and reverted. The Check In
  flow below replaces it; the decisions below hold regardless.
  - **No "set for all" bulk actions.** They weren't helpful; don't build them. Bulk editing, if
    any, comes from Phase 0.2.16's select mode.
  - **No routine options anywhere in this import**: no Routine toggle, weekday stamps or
    recurring handling in the review list or its parser output. Routine import is a separate
    view (see the next bullet).
- **Built 2026-12-27 — Check In** *(paste import; the phase is not done yet, see "Still
  open")*: step two of `MarkdownImportView` is now `ImportReviewView` (`Views/Import/`), restyled
  in the Cockpit's paper look.
  - Parsed items become `ImportDraft` value types (not unsaved `PlanItem`s, which could leak into
    the store through the `categories` relationship) and start in the AI's guessed segment.
  - Four fixed, strictly sequential steps (Back / Next only; the step indicator is display-only
    and shows just the current step's name):
    1. *Security* (`ImportDuplicatesStep`): the duplicates screen.
    2. *Schedule* (`ImportSegmentBoard`): the day segments.
    3. *Baggage Tags* (`ImportContextBoard`): contexts. A tag says where a bag belongs, as a
       context does for an item.
    4. *Boarding* (`ImportBoardingStep`): a read-only final list of everything, grouped by
       segment, with times, flags, notes and tags. Tap a row to fix it. **Add N** lives only
       here (not in the toolbar), so the sequence can't be bypassed.
  - **Security** (`DuplicateDetector`: normalized title, same day ±1) always shows: keep or discard
    each possible duplicate, or **Drop all** (the usual case). Next and Add stay disabled until
    the pile is empty; with no duplicates it reads "security clear".
    Editing a draft's title or day rechecks it against the stored items, and a new duplicate
    sends the flow back to Security. Draft edits never fire the routine-refresh hook.
  - **Schedule**: one collapsible, blue-banded Cockpit-style card per segment (all six, plus
    Open), pills in an `HFlow`. Drag a pill between cards or use its "Move to" menu. A small
    **Select** mode (Schedule only) checks several pills, then a card's "Move N here" button or
    the bottom bar's "Move to…" menu moves the batch; leaving the step ends it. (Cockpit select
    mode stays in Phase 0.2.16.)
  - **Baggage Tags**: one card per context plus "No context". Many-to-many, so a drop *adds* the
    context and a card's "+" opens a multi-select picker. No counts on cards and no context
    chips on pills.
  - Tapping a pill opens the normal item form in a draft mode (`ItemFormMode.draft`) that hands
    the edit back instead of saving; nothing is stored until **Add N**.
  - The AI also suggests contexts, limited to the user's existing ones (unknown names dropped).
  - Routine handling is gone from the day import (parser, commit, review).
  - *Follow-up, rename*: "Baggage Tags" is now the aviation name for contexts. Carry it through
    the rest of the app (context picker and filter labels, Settings, the Cockpit's Context
    button, the context management screen, Maintenance, docs) once the name is confirmed on a
    device.
  - *Still open*: a context-capsule tray, and extracting the board's state from
    `MarkdownImportViewModel` into a source-agnostic review for Phases 0.2.9 and 0.2.17. Still to
    check on a device: drag and drop with many pills, and larger Dynamic Type in the step
    indicator. Known rough edge: in the simulator the paste box shows the system font rather than
    IBM Plex Mono. A bare preview renders it correctly, but the running sheet didn't in the
    simulator with `TextEditor`, a multi-line `TextField`, or system monospaced, so check it on a
    device before spending more time on it.
- Build order: this phase first, then Phase 0.2.9, then Phase 0.2.17.

- **Import via the Share Sheet → Luggage** *(moved to Phase 0.2.17 on 2026-12-26)*: shared
  text becomes another source for the Intake Review above; the extension infrastructure is its
  own phase.
- **Flag dups on import**: This seems to be a common source of dups - re-importing items from
  Things. Let's flag those as possible dups and maybe even show the other item.
- **Detect duplicates in import**: It's going to be fairly common for me to defer an item to the next
  day and then also import that same item the next day via Things. Flag/detect the resulting dup.
- **Allow for notes in import**: Maybe you want to manually add a note, or pull one from the
  markdown
  - *Manual* *(added 2026-12-26)*: add or edit a note per item in the review list, without
    leaving the import (e.g. an expandable "Add note" field on each row), so notes don't have to
    be filled in afterward from the item form.
- **Add a flag toggle on import**: The import can't automatically know if this item should be
  flagged, but make it easy.
- **Add context on import** *(UI term "Context"; see Phase 0.2.12)*: allow tagging items with
  contexts on import, automatically or manually.
  - *Manual:* a per-item context chip/menu in the review list (multi-select, same
    `CategoriesSelectFlow` look as elsewhere).
  - *Automatic:* extend the `@Generable ParsedTask` with a `contexts` field, constrained to the
    user's *existing* context names (e.g. `@Guide(.anyOf(...))`, built per request) so the model
    can't invent new ones; the user's contexts are passed in the instructions. Auto picks show as
    editable chips in the review list, so the user confirms or fixes them before "Add N". When
    Foundation Models is unavailable, the fallback parser leaves contexts empty (manual only).
  - Open question: should the model ever *propose* a new context, or only pick existing ones?
  - *Drag and drop* *(added 2026-12-26)*: ideally a dedicated context-assignment view, not just
    per-row menus. The user's contexts show as a tray of capsules; drag a capsule onto an item
    (or several selected items) to tag it. Provide a menu alternative for accessibility, as with
    segments below. Open: how it fits alongside the per-item chip menu (likely a complement for
    speed on large imports).
- **Import Calendar events as a plan item**: long-press a `CalendarEventRow` to import it as a
  `PlanItem`, the same way Reminders already can (see "Import Reminder as PlanItem" in Phase 0.1.14)
  — a Calendar event is read-only, so this turns it into something that can be checked off.
- **Remove 'routine' options from import** *(decided 2026-12-26: remove them entirely, don't
  add any)*: the day import has no routine options at all. Routine import is a completely
  separate import view for the Maintenance tab that works with the Maintenance tab's export
  format (`RoutineMarkdownExporter`) — see "Routine Markdown import" in Phase 0.7.1. It is no
  longer a prerequisite for this phase; until it exists, the existing routine handling in
  `MarkdownImportView` / `MarkdownImportViewModel` is simply removed with this phase's rework.
- **Easier way to handle day segments**: Show segments in the import view and allow dragging and
  dropping; provide a menu alternative for accessibility.
  - *Special drag-and-drop view* *(added 2026-12-26)*: a dedicated segment-assignment view
    for import, with the day's segments as drop targets (Morning, Midday, …) and the parsed items
    dragged into them, rather than a per-row picker. Shares its drag-and-drop plumbing with the
    context tray above, and should reuse the Cockpit's segment drop handling where possible.
- **Allow editing like a _normal_ list**: Support swipe-to-delete, animated deletions, and dragging
  items between segments.
- **Single-item AI quick-add** *(the one new-capability exception to this version's scope — see
  the Version 0.2 header note)*: a button on the Day view that takes free text and uses on-device
  Foundation Models to create one `PlanItem` — title/notes/date/deadlineTime/daySection/
  isRecurring/recurringWeekdays/isFlagged, reusing the `@Generable` struct shape originally
  sketched for Phase 0.1.22's chat tab. Grouped here with the rest of Import UX rather than its own
  phase since it's really the single-item, no-paste-needed sibling of Markdown Import's
  multi-item paste-and-review flow — same underlying mechanism, smaller surface.
  **Why this doesn't repeat Phase 0.2.2's removal**: Phase 0.2.2 removed the Comm tab because the
  *chat interface itself* — streaming responses, conversation state, tool-calling plumbing — was
  buggy and not worth the upkeep, not because on-device structured item creation was a bad idea.
  This keeps only that second part: one button, one text field, one `@Generable` call, no
  conversation, no tab, no streaming.

### ✅ Phase 0.2.8 — Maintenance Refinements / paper treatment
- **Give `RoutineView` the "paper" treatment**: adopt `CockpitStyle`/patterns from `CockpitView`
  (Phase 0.2.4) so Maintenance matches the Cockpit tab's (and, once Phase 0.2.10 lands, Nav
  Log's) visual language, rather than being the only tab still on the old card style.
- **Addition (decided during catch-up planning)**: scope beyond "match the paper aesthetic" is
  still open. **Sequencing:** do this together with Nav Log's paper treatment in Phase 0.2.10 —
  factor the shared styling components (cards, headers, rows) out of `CockpitView` once and apply
  them to both tabs, rather than restyling each separately and reconciling afterward. iOS/iPad
  only — the Mac drops the paper look (Phase 0.6.2).
- **Show only segments that actually have a routine**:get rid of all those empty segments; it's a
  lot when combined with all the day combos.
- *Done:* Maintenance uses the **Register (Paper)** design. A first pass (the Cockpit's paper
  look drawn inline) read too much like the Cockpit tab and its nested rectangles were confusing
  on device, so several alternatives were prototyped behind a Settings switch: Logbook, Placard,
  Task Card, a Register layout taken from a Figma Make concept, and that Register layout redrawn
  in the paper look. Register (Paper) won; the rest were deleted. It lives in
  `Views/Maintenance/MaintenanceStyles.swift`, and `RoutineView` feeds it a
  `MaintenanceCardContext` so the design only draws.
  - *Look:* a flat paper hero ("Ground operations", routine/schedule counts, a highlighter
    "New routine" button; later slimmed down, see the 2026-12-29 tweak below), then coded schedule
    cards (`MX-01 / STANDARD`, `MX-C01 / CUSTOM`) with weekday chips, segment bands and
    full-width rows (mono time or "—", title, note line). IBM Plex Mono, `CockpitStyle` colors,
    square borders with the hard offset shadow (the shared `cockpitCard()` modifier in
    `CockpitStyle.swift`), highlighter-yellow for lit weekday chips and flagged routines (a swipe
    behind the title, as in the Cockpit pills, not a flag icon). UPPERCASE option honored.
  - *Behavior kept:* tap to edit, long-press Edit/Delete, drag between segments and schedules,
    collapsing schedules and segments (collapsed segments show the AI/quick summary), and
    custom-schedule delete.
  - *Empty segments no longer render.* A schedule card's `+` goes straight to the new-routine
    form (which has its own segment picker), so an empty segment isn't a drop target; an empty
    schedule card only accepts a drop for the weekday pattern.
  - *Per-platform choice:* `MaintenanceStyle.current` picks the design, with a `macOS` branch
    ready for the dedicated Mac variation planned in Phase 0.6.2 (currently the same design).
  - *Item form:* the same Figma concept also produced **Register (Figma)**, an item form
    (`ItemFormRegister.swift`, Settings → Prototype → Item Form Style): coded header with a close
    button, schedule presets plus Mon–Sun toggles for routines, time and day segment side by side
    (a set time disables the segment picker), notes, and Delete / Save actions. Additions beyond
    the mockup, since the model needs them: date (one-offs), flagged and contexts. Delete is
    offered for routines and one-off items, not per-day occurrences, and a new routine can't be
    saved with no days. It stays one of the item-form prototypes alongside Classic and
    Boarding Pass until one is chosen.
  - *Checked:* reviewed on device and approved.
  - *Follow-up (filters and context):* Maintenance now narrows to what's applicable while a
    filter is active.
    - *Filtering hides empty schedules.* With search text, Flagged Only, or a context selected,
      schedule cards with no matching routines are hidden (hero counts follow what's visible, and
      a "No Results" state shows when nothing matches). With no filter every card still shows,
      empty ones included, so their `+` stays reachable. The rules live in `RoutineFilter`
      (`Views/View Models/RoutineFilter.swift`, unit-tested), which `RoutineView` calls.
    - *Context selector.* The toolbar gains the Cockpit's `CategoriesToolbarButton`; selection is
      shared with the other tabs through `CategorySelectionService`.
    - *Context echo.* While a context is selected, a "Context · Health" row (match-any lists
      "Home, Work", match-all "Home + Work") with a clear button sits above the cards. It's the
      shared `ContextHeaderRow`, extracted from Cockpit focus mode's header, which now uses it
      with no names since its cards already carry each context's name.
    - *Segment bands.* Segment header bars use `routeBlue` at 0.18 opacity, the same blue as the
      Nav Log day header on `navlog-paper-treatment`. Once both land, the duplicated value could
      become a shared `CockpitStyle` constant.
- *Tweak (2026-12-29):* the Maintenance header is minimal like the Nav Log's: form code, title,
  "New" button (labeled "New routine" for VoiceOver; the long label wrapped the title on a phone),
  a rule and a one-line Routines / Schedules count (labels muted, values
  bold, like the Nav Log's Range / Visible / Open) with "7-day cycle" opposite it, with no card,
  subtitle or blurb. The "SCHEDULE REGISTER" divider is gone. Form codes: Maintenance is DFP-2,
  Nav Log DFP-3. The header is pinned above the list like the Nav Log's (it used to scroll with
  the cards), so "New routine" is always reachable.

### Phase 0.2.9 — Missed Items Review & Pull-Forward
**Built on Phase 0.2.7's Intake Review** *(2026-12-26)*: this phase is just the missed-items
*source* for that shared review step: querying past pending items, the indicator, and the
pull-forward / cancel / leave commit. The review list, target date, duplicate flagging and bulk
actions come from 0.2.7, so don't build a second review UI here. Pulled-forward items should run
through the same duplicate check, since re-importing an item that was already deferred is the same
problem.

**Note**: this phase replaces the automatic "Spillover" behavior from Phase 0.1.9, which was removed
entirely (see that phase's note). After a real-world gap in usage (app not opened for several days),
spillover silently moved every pending item from every skipped day onto "today" in one shot, with no
cap on how far back it looked — the result was a today view flooded with old items, including
apparent duplicates (multiple stale per-day instances of the same recurring item all landing on the
same date at once). Every day should now start fresh by default; nothing moves automatically, ever.

- Entry point: a way to review pending items left behind on past days — modeled on the Markdown
  Import flow (Phase 0.1.21)'s paste → review-list → commit shape, but sourced from existing overdue
  items instead of pasted text
- Review list: past pending one-off items (not recurring instances — each day already gets its own
  fresh instance via materialization, so a stale recurring instance isn't a "missed" item in the
  same sense), grouped by original date, most recent first
- Per-item choice, not all-or-nothing: select which items to pull forward to today, which to cancel
  outright, and which to leave alone (still visible/actionable via Nav Log)
- Pulling an item forward sets `date = today`; clear any stale `deadline` the same way spillover
  used to (becomes an "any time" item unless the user re-times it)
- Surface a lightweight indicator (badge on the Cockpit tab, or a banner in the Cockpit view) when
  missed items exist, so the review flow is discoverable without being forced
- Consider whether this should also run automatically prompt-on-launch after a detected gap (e.g.
  "You were away N days — review N missed items?") vs. purely user-initiated via a toolbar button

### ✅ Phase 0.2.10 — Nav Log Refinements
- **✅ The Nav Log should show *all* days, past, present, and future** — a time machine of sorts;
  starts on today (`ScrollViewReader` scrolls to today's section on appear)
- **✅ Past days show a history of what was completed (and canceled)** — all non-template items,
  including materialized routine instances, for any past day within the loaded window
- **Deviation**: future days show only one-off scheduled items, **not** projected recurring items —
  routines could still change before the date arrives, so a "ghost" preview would be misleading;
  revisit if we want a non-interactive preview later
- **✅ Lazy-load past days**: starts with a 7-day pre-cached window behind today; `pastDaysWindow`
  grows by 7 more each time the oldest loaded section scrolls into view
- **✅ Lazy-load future days**: starts with a 7-day pre-cached window ahead of today;
  `futureDaysWindow` grows the same way as the newest loaded section scrolls into view
- **✅ Dropped, then restored, the "Done" filter** — initially removed in favor of always showing
  completed/canceled items by default; once search shipped, using search surfaced real value in
  being able to hide completed/canceled items to cut down noise in results, so the toggle came back,
  defaulting to off/hidden like it did originally
- **✅ Fix: "Done" + "Missed" together showed items, contradicting their apparent meaning**
  - "Missed" isolates (only pending+overdue pass), but "Done" originally only revealed (it never
    excluded pending items) — so with both on, "Done" contributed no restriction and results were
    just whatever "Missed" alone would show, not the empty set a user would expect from two
    seemingly opposite filters
  - First patched at the UX level (tapping either turns the other off)
  - Then properly fixed at the root: "Done" surfaced the exact same mismatch again when combined
    with search (completed *and* pending search results both showing with "Done" on) — because it
    was sharing `AppStorageKeys.showCompleted` with the Day view's reveal-style filter of the same
    name
  - Gave Timeline its own dedicated `showCompletedOnly` key with true isolate semantics (`(status is
    completed/canceled) == showCompletedOnly`), matching Flagged/Missed's isolate-when-on pattern,
    instead of reinterpreting a shared boolean two different ways depending on which screen reads it
  - The mutual-exclusion tap behavior with Missed stays, now redundant-but-harmless since true
    isolation already makes both-on logically show nothing on its own
- **✅ Added a "Missed" filter** — pending items whose deadline, day-section window, or entire day
  has already passed (up to the current time); reuses the same missed-item logic as the Day view
  (`clock.badge.exclamationmark`)
- **✅ Segmented by time of day**: each day's items are grouped under small bold/secondary
  sub-headers ("First Thing", "Morning", … "Open") instead of one flat list, for readability
- **✅ Per-segment "Add item"**: today and future days show every segment (even empty ones) with a
  `+` button to the right of the segment title, opening `ItemForm(date:section:)` pre-filled; past
  days only show segments that already have items, with no add affordance (the log doesn't allow
  adding to the past)
- **✅ Fix: empty future days were invisible**: `groupedByDate` used to only create a section for a
  date if it had items (plus a forced entry for today), so an empty future day never got a section —
  and never got its per-segment add buttons — until something was scheduled on it. Now every day
  from today through the loaded `futureDaysWindow` gets a section unconditionally; past days stay
  sparse (items-only) since a week of "Nothing planned" history rows would just be clutter. This
  also fixed a related bug where, with only one section on screen (e.g. a brand-new log with no
  data), that single section matched both `groupedByDate.first` and `.last`, so its `onAppear` grew
  `pastDaysWindow` and `futureDaysWindow` simultaneously on first render instead of only when
  scrolling to an edge — guarded with `groupedByDate.count > 1`
- **✅ Further break each day into day segments** *(builds on "Segmented by time of day" above; done by the paper treatment below)*: make
  the per-segment grouping a stronger visual unit — e.g. collapsible segments or more distinct
  segment containers — so a day is easier to chunk and process at a glance.
- **✅ Removed dead date-header navigation**: the per-day header's tap-to-navigate + `arrow.up.right`
  icon did nothing in production (`DayView` always passes no-op `onSelectDate`/`onDismiss` since the
  Log view became a permanent tab, not a sheet) — removed the icon, the `Button` wrapper, and the
  now-unused `onSelectDate` parameter
- **✅ Tab naming**: the tab label is "Nav Log" (`DayView.swift`); earlier renames to "Log" and
  "Timeline" were superseded. The view type is still `TimelineView`.
- **✅ Search** *(UI superseded: first built as `.searchable(text:)`, since replaced by the shared
  `InlineSearchField`/`SearchToggleButton` toolbar toggle from Phase 0.2.3, which Nav Log, Cockpit,
  and Maintenance all use now; the behavior below still holds)*: Nav Log search deliberately reaches
  every date. Matches title and notes, case-insensitive, deliberately reaching every date rather
  than just the pre-cached `minLoadedDate...maxLoadedDate` window. Results replace the date-grouped
  list with a flat, date-sorted list (each row shows its date via `TimelineItemRow(showDate:
  true)`); empty state uses `ContentUnavailableView.search(text:)`; tapping a result opens the same
  edit sheet as a normal row. Respects the active Flagged/Done/Missed/category filters.
- **✅ Fix: search field wasn't visible at all** *(historical — moot now that Nav Log uses the
  inline search field instead of `.searchable`)* — two stacked issues. First, `.searchable` was
  attached deep inside the `ScrollViewReader`/`List` chain, where it contended with the filter bar's
  own `.safeAreaInset(edge: .top)` for the same slot; moved it to the outer `NavigationStack`
  instead. Second, even after that, the field was still invisible on a physical device on iOS 26
  (but fine in the iOS 27 simulator) — `.searchable`'s default `.automatic` placement apparently
  resolves differently between those OS builds (always-visible drawer vs. a minimized tap-to-expand
  button). Fixed by forcing an explicit `.navigationBarDrawer(displayMode: .always)` placement
  instead of leaving it to automatic resolution.
- **✅ Search now runs a real database fetch, not an in-memory filter**: `searchResults` used to call
  `.filter` on the `allItems` `@Query` array (already fully materialized in memory). Switched to a
  fresh `FetchDescriptor<PlanItem>` with a `#Predicate` using `localizedStandardContains`
  (case/diacritic-insensitive, pushed down to the store) and `sortBy: [SortDescriptor(\.date)]`, so
  search performance and memory use no longer scale with total item count as the database grows over
  years of use. Verified at runtime (not just compile-time) that the predicate translates correctly
  and both matching and non-matching queries behave as expected.
- *Moved to Phase 0.8.1 (2026-12-26):* editing on today/future items with swipe gestures
  (cancel, defer, flag, delete)
- **✅ Land on *today* + scroll to today**: already covered by the existing `ScrollViewReader`
  auto-scroll-on-appear and a "Go to Today" button — confirmed during catch-up planning that no new
  code was needed here, just closing out the line item. (The button now lives in the Nav Log's
  pinned header; the toolbar `scope` button was removed.)
- **✅ Give `TimelineView` (Nav Log) the "paper" treatment**: rebuilt on the Cockpit's paper look
  from the Figma mocks (an earlier in-place restyle of the `List` was rolled back). The `List` is
  now a `ScrollView` + `LazyVStack` of day cards (new `Views/NavLog/`):
  - *Day card* (`NavLogDayCard`): `cockpitCard()` chrome (thicker border for today), a shaded date
    band with a yellow YESTERDAY / TODAY / TOMORROW chip, the date, a tally ("4 complete / 1
    canceled" for a past day; "1 complete / 9 open" from today on) and a yellow "Add item" button
    for today and future days.
  - *Segment bands* (this also covers "Further break each day into day segments"): a shaded band per
    segment that has items, with its time range, a NOW chip on today's current segment, and the
    per-segment `+` on today/future days. Empty segments no longer render; the day's Add item
    button and each form's own segment picker replace them.
  - *Rows* (`NavLogItemRow`): mono time (or "—"), a square status box (check = completed, empty =
    upcoming, cross = canceled) that still toggles done, uppercase title (strikethrough when not
    pending, highlighter swipe when flagged), a line of context names and notes, and a wrench on
    routine instances. Tap to edit; long-press for Edit / Cancel. Search results use the same rows
    with the date shown.
  - *Pinned header* (`NavLogHeader`): "Form DFP-2 · Continuous record", the NAV LOG title, a yellow
    TODAY button, and a range / visible / open summary. **Deviation:**
    the mock's hero scrolls with the content, but the log has no top (older days keep loading above
    it), so the header is pinned and compact. The mock's always-visible search box and TIME ZONE
    cell were left out: search stays on the toolbar toggle shared with the other tabs, and
    "Completed 07:22" times aren't shown since `PlanItem` stores no completion time.
  - *Collapsing:* tapping a day's date band collapses the card to just that band; tapping a
    segment band hides its rows and shows an item count. The collapsed set lives in `TimelineView`
    (a lazy stack discards a card's own `@State` off screen), so it isn't persisted across launches.
  - *View Options* (`NavLogViewMenu`, an eye icon in the toolbar): Completed / Upcoming / Canceled /
    Maintenance display toggles (all on by default; keys `navLogShow…`) plus the shared UPPERCASE
    option, replacing the header legend. **Deviation:** the Nav Log used to hide completed and
    canceled items unless "Completed Only" was on; that isolate filter is gone, so everything
    shows by default. "Missed Only" and "Flagged Only" remain isolating filters in the Filters
    popover. Covered by `matchingTimelineFilters` tests in `PlanItemFilteringTests`.
  - *Loading:* edge-triggered growth of the past/future windows now waits for the first scroll to
    today to settle, since a lazy stack briefly shows the oldest card at launch. Needs on-device
    checking for scroll jumps when older days load above.
  - Covered by `NavLogSegmentTests`. Not yet checked on device (Xcode previews of the app crash
    in the Cockpit on launch, unrelated to this change). **Still open in this phase:** swipe
    gestures on today/future items (see above) — dropped for now since cards aren't a `List`.
  - *Closed 2026-12-26:* the remaining items (swipe gestures, the on-device scroll-jump check, and
    the future-day recurring preview) moved to the Nav Log bullet in Phase 0.8.1.

### ✅ Phase 0.2.11 — Cockpit Compaction
Small, self-contained, and it's friction on the screen used most every day, so it goes ahead of
the larger open 0.2 phases (0.2.6–0.2.10) despite the higher number.
- ✅ **Merge "Today" (all-day events) and "Up Next" into one section**: the two collapsible areas
  added in Phase 0.2.5 stacked two full headers above the day segments and took too much vertical
  space. `allDayCard` is gone; `upNextCard(allDay:timed:)` lists all-day events first (no time),
  then the timed entries, keeping the next item's highlighter bar and countdown. Resolved open
  questions: the title stays "Up Next" on today and "Scheduled" on other days (all-day events are
  just its first rows), and collapsing hides both groups. While collapsed, the header shows the
  countdown or, with no timed entry coming up, the entry count.
- ✅ **Timed items also stay in their home segment** *(decided 2026-12-13; reverses Phase 0.2.5's
  "entries appear here only … no duplicates" rule)*: Up Next and Passed are now callouts, not the
  item's only home. `DayViewModel.agenda(...)` keeps every plan item in `DayAgenda.sectionItems`
  and adds Up Next / Passed entries on top; `sectionItems(from:)` is gone. A segment lists its
  items through `segmentItems(_:from:)`, where an item's home (`homeSection(of:)`) is its
  assigned segment, else the one its deadline falls in. Every item in a segment is a normal pill
  that opens the editor on tap (the Cockpit's segments no longer use `cardDeadlineRow`), and a
  timed pill shows its time. Completing either copy completes the item, and segment progress
  counts include timed items again. Calendar events and Reminders have no home segment, so they
  stay in Up Next / Passed only. Resolved open question: untimed items whose segment has ended
  also stay in their segment, as well as being called out in Passed. Covers future days too:
  Scheduled calls a timed item out, and its segment still lists it.
- ✅ **Minimize the section heading**: the Up Next / Scheduled title is now a single caption line,
  styled like the Flight card's FLIGHT / DESTINATION labels (`mono(.caption2, weight: .bold)`,
  muted), instead of a `title2` header like a day segment's. The countdown/count chip and the
  chevron shrank to match and stay visible when collapsed. The header is drawn about 28 pt tall
  (down from about 44 pt), but its tap area reaches up into the page's 16 pt gap above
  (`ExtendedHitArea`, a `contentShape`), so it's still a 44 pt touch target. VoiceOver reads the
  title, countdown and entry count.
- **Moved out** *(2026-12-13)*: splitting `CockpitView` into per-mode views went to Phase 0.9.1
  (Tech Debt), and compacting the past-day Flight Report went to Phase 0.8.2 (Fit and Finish).

### ✅ Phase 0.2.12 — Category Focus Mode
Turn category selection into a "focus mode": pick "Laptop", "Home" or "Out and About" and see
everything you can do in that context right now, whatever the time of day. Open questions settled
2026-12-13:
- **Flat view while a category is selected**: when the Cockpit's category filter
  (`CategoriesToolbarButton`, Phase 0.2.5) has one or more categories selected, drop the day
  segments and show the matching items as one completely flat list: no segment labels or other
  grouping, since each pill already shows its time if it has one. Today, the filter only hides
  segments with no matches (Phase 0.2.5's search bullet); this replaces that. The existing
  match-any / match-all filter modes still apply.
- **Which items**: the selected day's plan items only, including ones already passed today.
  Leftovers from earlier days aren't pulled in; that's Phase 0.2.9's pull-forward. Open items
  only by default; completed (and canceled) ones show when the "show completed" View Option is on,
  as in the segments.
- **Order**: flagged items first, then segment order (untimed items before timed ones within a
  segment, as `segmentItems(_:from:)` lists them), so items already passed today sort near the
  top.
- **Calendar events and Reminders are dropped entirely**: they have no categories, so they can't
  match (as the category filter already does today).
- **Rest of the page**: Up Next and Passed are hidden, since every plan item they'd list is already
  in the flat list. An item whose time has passed still looks it in the list (italic, with its due
  time, like a Passed pill). The NOW marker goes away with the segments. The Flight Status card
  (progress box, flight name, Destination) and briefing row stay as they are and keep showing the
  whole day.
- **Clearly in a mode**: a focus header shows which contexts are in focus and their progress,
  e.g. "LAPTOP · 3 OF 7 DONE", with a one-tap way to leave focus mode and get the segmented day
  back. The count includes completed items even while they're hidden, like segment progress.
  (Built as one card per context; see the implementation notes below.)
- **Cockpit only**: Nav Log and Maintenance keep their filter sheets' category filter as is. The
  Cockpit's category selection stays separate from theirs.
- **Rename "Categories" to "Context" in the UI**: "Context" (GTD's term for where or with what you
  can do a task) everywhere the user sees it: the toolbar button, the selection and edit screens,
  the item form, filter sheets, and the docs' user-facing descriptions. Code type names
  (`Category`, `CategoriesSelectFlow`, …) stay for now; renaming them is in Phase 0.9.1 (Tech
  Debt), as with the tab renames (see the Naming note at the top of this plan).

- **Implementation notes** *(2026-12-13)*: `focusView` in `CockpitView`, backed by
  `DayViewModel.focusSections(...)`, `focusItems(_:)`, `isPassed(_:)` and `focusProgress(_:)`
  (covered in `DayAgendaTests`). Deviations and details:
  - Focus mode also applies on **future days** (the selected day's items, as decided), not only
    today. Past days keep the Flight Report.
  - Only *open* flagged items go to the top; a completed flagged item stays in segment order.
  - **One card per selected context** *(added after first try)*: rather than a single list under
    one header, each selected context gets its own card, in name order, with its own header and
    progress ("WORK · 3 OF 7 DONE", or "WORK · NO ITEMS" when it has none). An item with several
    selected contexts is listed in each of their cards. In match-all mode there's one combined
    card ("Home + Work"), since every item would be in every card. A shared "Context" row above
    the cards holds the exit button, which clears the selection.
  - No Add item button or drag-and-drop in focus mode: a new item would have no context, and
    there are no segments to drop on.
  - Not renamed: the Markdown export's "Categories:" field (`DayPlanMarkdownExporter`,
    `RoutineMarkdownExporter`), since it's a data format, and the retired `FlightPlanView` /
    `CardDeckView`.

### ✅ Phase 0.2.13 — Quick Wins: Evening Boundary & Flight Name
Two small, independent changes to the daily screen; same reasoning as Phase 0.2.11 for going
ahead of the larger open 0.2 phases.
- **Evening ends at 9 PM; Bedtime starts at 9 PM**: `DaySection` boundaries become Evening
  5–9 PM and Bedtime 9 PM–midnight (was 5–10 PM / 10 PM–midnight). Update `startMinutes`,
  `endMinutes` and `timeRangeLabel` ("5 – 9 PM", "9 PM – midnight") in `DaySection.swift`, and the
  boundary cases in `DaySectionTests`.
  - No data migration: a deadline item's home segment is derived from its time, so one set for
    9:30 PM simply moves from Evening to Bedtime. Items with an explicit `daySection` keep it.
  - Hard-coded for now; Custom Day Segments & Schedules (Future Plans) would make the boundaries
    user-editable and replace these constants with a default schedule.
  - The Android port is a one-time proof of concept and isn't maintained, so it keeps the old
    boundaries.
- **Default flight name is the three-letter weekday plus the date, `<WEEKDAY> YYYYMMDD`**
  (e.g. "SAT 20261219"; was "DFP YYYYMMDD"): the
  weekday replaces the "DFP" prefix in the computed default shown in the Flight
  Status card, the inline-edit pre-fill, and the Markdown export's "Flight:" header (all share
  the one computed default). Names a user has already typed are stored on `Day` and are
  untouched; only days still tracking the default change. Use a fixed `en_US_POSIX`-style
  weekday abbreviation (SUN/MON/…), uppercase, so it reads like a flight number regardless of
  locale or the UPPERCASE view option. Edge case: a day where the user typed exactly the old
  "DFP 20261219" now counts as a custom name — acceptable. Update the docs that mention the
  `DFP YYYYMMDD` mock flight number (Phase 0.2.4, Phase 0.2.5) and the tests that assert it.
- *Done:* `DaySection` boundaries and `Day.defaultFlightNumber(for:)` changed, with tests
  updated. The older phase notes that mention `DFP YYYYMMDD` were left as history.

### Phase 0.2.14 — Focus Menu & Flagged Focus
Builds on Phase 0.2.12's context focus mode. Splits the Cockpit's controls into two ideas:
**Focus** (what slice of the day you're looking at) and **View Options** (what extras show).
- **Flagged focus mode**: "Flagged" becomes a focus mode that works like context focus — the
  segments collapse into a single card, "FLAGGED · 2 OF 5 DONE", listing the selected day's
  flagged items flat (same ordering, passed-item styling, hidden Up Next / Passed / NOW marker,
  no Add item or drag-and-drop, and exit button as in Phase 0.2.12; Calendar events and Reminders
  are dropped since they can't be flagged). Replaces today's "Flagged Only" View Options toggle,
  which only hides unmatched segments.
  - **Mutually exclusive with context focus** *(decided 2026-12-19)*: choosing Flagged clears any
    selected contexts, and choosing a context clears Flagged. One focus at a time keeps the mode
    and its header unambiguous.
  - Open: does a *completed* flagged item still count in the progress ("2 of 5") and show when
    "Completed" is on? Assume yes, same as segment and context progress.
  - Open: existing `showFlaggedOnly` stored value — migrate it to the new focus state or just
    reset it? Past days keep the Flight Report; Nav Log and Maintenance keep their own flagged
    filters in the filter sheet.
- **Focus menu**: one toolbar control replacing `CategoriesToolbarButton`'s context-only popover.
  It lists Flagged and the user's contexts. Flagged is exclusive with context focus, but
  multiple contexts stay selectable as in Phase 0.2.12 (one card each, plus the existing
  match-any / match-all choice — decide whether match-all survives now that Flagged is
  exclusive), with a "None" / "Whole day" entry to leave focus, and "Edit
  Contexts…" opening `CategoriesEditView`. The icon accent-fills while a focus is active.
  - Because a `Menu` suits a short list better than the old popover but contexts can be many,
    check whether it stays a `Menu` or becomes a small popover list; either way keep it
    one-tap and keyboard/VoiceOver reachable.
  - **"No context" option** *(added 2026-12-26)*: a selectable entry that focuses on plan items
    with no context at all, so uncategorized items are reachable like any context (today they
    only appear in the segmented day). It gets its own card ("NO CONTEXT · 2 OF 4 DONE") and
    follows the same flat-list rules as Phase 0.2.12.
    - Open: is it exclusive (like Flagged) or combinable with real contexts? In match-all mode it
      can't combine with a real context (an item can't be both), so it likely needs to be
      exclusive or ignored there.
    - Open: do the Nav Log and Maintenance filter sheets' context filters get the same entry?
      Probably yes, for consistency, but they're separate selections (Phase 0.2.12).
    - Touches `CategorySelectionService` (selection needs a "no context" sentinel that isn't a
      `Category`), `DayViewModel.focusSections(...)` and its tests in `DayAgendaTests`.
- **View Options menu** (`CockpitViewMenu`): keeps *what you see*: Completed, Maintenance,
  Calendar Events, Reminders, Empty Segments and UPPERCASE. "Flagged Only" leaves it. It stays a
  separate control next to Focus, so the trailing toolbar is Focus and View.
- **Touches**: `CockpitView` / `CockpitFocusView`, `DayViewModel.focusSections(...)` (add a
  flagged source alongside contexts), `CategorySelectionService` (or a new focus-state
  service), `AppStorageKeys`, and the tests in `DayAgendaTests`. Update Phase 0.2.5's toolbar
  bullet's description once shipped.

### ✅ Phase 0.2.15 — Item Form Refresh (Boarding Pass prototype)
Prototyped a redesigned add/edit item form and kept the winner behind a Settings switch. The
story is in [`stories/item-form-prototyping.md`](stories/item-form-prototyping.md).
- **Goals**: compact and glanceable (less scrolling, everything visible, especially context
  picking), the flight-plan metaphor, and the paper-plan look from the Cockpit.
- **Prototyped three designs, picked one**: Clipboard, Boarding Pass and Sentence were built and
  tried on a phone. **Boarding Pass** won; Clipboard and Sentence were deleted afterward (they
  survive only in git history and the story).
- **Boarding Pass** (`ItemFormBoardingPass`): a ticket with the item, date and "Departs" on top,
  a tear line, then context capsules (Map Plus style, "+ Add" menu of unchosen contexts), remarks
  and a decorative barcode. The flag is an "URGENT" toggle in the header; a flagged title gets the
  highlighter. The "Open" segment reads "Any time" in this form only.
  - *Tweak (2026-12-29):* the set time is its own always-visible "AT" field beside the segment
    menu (a dashed "Set time" button, then a time picker with a clear button), instead of an
    "At a set time…" menu entry. A set time still replaces the segment, so the segment menu
    reads "By time" and is disabled while one is set.
- **Kept for now**: the original `ItemForm` (Classic, still the default) and the
  "Item Form Style" picker in Settings (Prototype section), so the Mac can get its own variant (Phase 0.6.2) and
  Boarding Pass can be compared in hand.
- **`ItemFormRouter`**: the single entry point every call site presents (DayView, CockpitView,
  CardDeckView, TimelineView, FlightPlanView, RoutineView). It reads the `itemFormStyle`
  preference, a per-device `@AppStorage` value, so phone and Mac choose separately.
  `ItemFormMode` (`.create`, `.edit`, `.newRoutine`) and a shared `ItemFormSaveFlow` modifier
  (save, "Stop Repeating?" confirmation, routine refresh, dismiss) live in `ItemFormSupport`.
- **Recurring dropped from one-off entry**: Boarding Pass shows weekday scheduling only when
  creating or editing a routine from the Routines view. Classic is unchanged and still offers
  "Make it a routine".
- **`ItemFormViewModel` additions** (with unit tests): `isRoutine`, `showsDate`, `formTitle`,
  `isSelected(_:)`, `toggle(_ category:)`, `toggle(_ weekday:)`.
- **Open follow-ups** (the prototype itself shipped in #82):
  - Decide whether Boarding Pass becomes the default on iPhone and Classic is retired.
  - Not yet checked: larger Dynamic Type sizes, iPad, and the Mac layout (text-field bezels dull
    the highlighter there).
  - IBM Plex Mono appeared as a sans-serif on one phone; looks like a font-loading issue that
    also affects the Cockpit. Not investigated.

### Phase 0.2.16 — Cockpit Select Mode & Batch Actions
A "select" mode on the Cockpit so several items can be acted on at once, instead of long-pressing
each pill in turn (today's cancel / defer / complete are one item at a time; see Phase 0.1.14's
long-press menu). *(Added 2026-12-26.)*
- **Entering and leaving**: a "Select" entry in the Cockpit toolbar (likely the View menu or its
  own button; decide with Phase 0.2.14's Focus menu in mind, since the trailing toolbar is getting
  full). While active, the pills show a selection control, tapping a pill toggles it instead of
  opening the item form, and a "Done" button exits and clears the selection. Works in the
  segmented day and in focus mode (Phase 0.2.12), since both list plan items.
- **Selectable items**: the selected day's plan items only. Calendar events and Reminders aren't
  selectable (read-only / owned elsewhere). Recurring instances are selectable, but "Defer to
  Tomorrow" is skipped for them, as in Phase 0.1.14 (it's only offered for one-off items).
- **Batch actions** in a bottom bar, enabled once at least one item is selected:
  - *Complete*, *Cancel* (with a confirmation, as with "Cancel all" in Phase 0.2.5),
    *Defer to Tomorrow*, and *Context* (assign contexts to all selected items).
  - Open: does the Context action *add* to each item's contexts, *replace* them, or offer both?
    Adding is the safer default, and "No context" (Phase 0.2.14) could clear them.
  - Open: flag / unflag and "move to segment" are natural additions. Include them now or leave
    for later? Phase 0.6.2's Mac planning view already lists "move, categorize, flag" as bulk
    actions, so share the underlying operations.
- **Selection helpers**: a per-segment "select all" on the card header, and a running count
  ("3 selected") in the bar. Items that stop matching after an action (completed with "Completed"
  hidden, deferred, canceled) leave the list and drop out of the selection.
- **Undo**: a batch cancel or defer is easy to fire by mistake, so offer an undo toast (or
  confirm batches over some size). Open: whether single-item actions get undo too.
- **Accessibility**: selection state is announced on each pill ("selected"), the bottom bar's
  actions are labeled with the selection count, and every action also stays reachable from a
  pill's existing long-press menu.
- **Touches**: `CockpitView` and the segment / focus cards (selection state and tap handling in
  `CockpitPill`), `DayViewModel` (selection set plus batch operations, so they're unit-testable
  against in-memory containers with `cloudKitDatabase: .none`), and tests in `DayViewModelTests`.
  Share the batch operations with Phase 0.2.9's missed-items review, which also acts on a chosen
  set of items.

### Phase 0.2.17 — Share Sheet → Luggage
*(Split out of Phase 0.2.7 on 2026-12-26.)* A third source for 0.2.7's shared Intake Review, and
the heaviest one because of the extension target and App Group plumbing. Candidates come from
shared text run through the same parser as paste import; review and commit are 0.2.7's.
- **Import via the Share Sheet → Luggage** *(a new way into the existing import flow)*: share
  text from another app (Things, Notes, Mail, Safari…) and it lands in a new **Luggage** inbox
  in the app (working name; "Inbox" is the plain alternative). Sharing never creates plan items
  by itself: the text just waits there until you open it and review it, the same
  parse-and-review step as the paste import. Pairs with the duplicate detection below, since
  re-importing from Things is the main source of dups.
  - *Share extension target* (iOS, and a separate one for macOS) that accepts plain text
    (`NSExtensionActivationRule`; consider URLs too). It only saves the text and confirms; it
    does no parsing.
  - *Luggage:* a list of pending shared snippets, each with its text, source app if known, and
    the time it was shared. Open one to run Markdown Import's parse and review step on it
    ("Add N" commits, and the snippet is then cleared); delete one to discard it. Pre-fills
    the paste step's editor so the text can still be edited before "Parse".
  - *Handoff:* the extension writes the snippet to an App Group container, and the app picks it
    up on launch/foreground. Needs the App Group entitlement on both the app and the
    extension; the SwiftData store stays in the app only. Whether Luggage should sync across
    devices (so sharing on the iPhone can be reviewed on the Mac) decides whether it lives in
    SwiftData/CloudKit as a small model or stays local in the App Group.
  - *Discoverability:* a badge or count on the entry point when Luggage has unreviewed
    snippets, like the missed-items indicator in Phase 0.2.9. Open question: where it lives (a
    row in the More menu, a Cockpit banner, or a toolbar button).
  - *Parsing stays in the app*, not the extension: extensions have tight memory limits and
    Foundation Models may not be available in one. Falls back to the regex parser when
    Foundation Models is unavailable.
  - Open questions: do reviewed items land on today or on a date picked in the review step?
    Do snippets expire?
  - Related, not part of this item: an App Intent that accepts text for Shortcuts/Siri belongs
    under Future Plans, "Siri & AI".

### ✅ Phase 0.2.18 — Markdown Notes
*(Added 2026-12-28; prioritized next because routine notes are where the value is: links to
reference docs, section titles, and checklists for multi-step routines.)* Item notes become
Markdown: written as Markdown source, rendered formatted wherever they're read.
- **Storage unchanged**: `PlanItem.notes` stays a `String` holding the Markdown source. No schema
  change, no CloudKit migration, and existing plain-text notes render as-is. Export, search, and
  import already treat notes as text, so they keep working.
- **Supported subset**: inline (`**bold**`, `*italic*`, `` `code` ``, `[text](url)`, bare URLs)
  plus block-level headings (`#`–`###`), `- ` bullets, `1.` numbered lists, and `- [ ]` /
  `- [x]` checklists. Inline styling comes from `AttributedString(markdown:)` (with
  `.inlineOnlyPreservingWhitespace`); `Text` doesn't style blocks, so block parsing extends the
  small line-by-line parser behind `MarkdownExportView`'s Preview (Phase 0.7.1), extracted into a
  shared, unit-tested `MarkdownNoteRenderer` (plain data in, view-ready model out).
- **Reading and editing notes** *(decided 2026-12-28)*: notes are a thing of their own, not a
  part of the item form. Tapping an item's note icon opens a dedicated note view in read mode
  (rendered, large: full screen on iPhone, a large sheet elsewhere) with an Edit mode for the
  note text itself, switching back and forth; it never exposes the rest of the item. Tapping
  the rest of the item opens the item form as before, where the notes field is a truncated
  preview with a button that opens the same note view. See "Implemented" below.
- **Checklists** *(decided 2026-12-28)*: tappable. A tap flips `- [ ]` to `- [x]` (and back) in
  the note source, saving immediately without entering edit mode; the toggle is a pure
  function on the note string, keyed by line index, so it is unit-testable. Routine items are
  not special-cased: a checked box simply stays checked, since checking items off in a
  routine's read mode isn't an expected use. A reset action or per-day reset is deliberately
  deferred to avoid the complexity; revisit if it turns out to matter.
- **Links are tappable in read mode** *(decided 2026-12-28)*: every link in the rendered notes,
  including in the expanded view and inside list and checklist lines, opens on tap through
  SwiftUI's `openURL` environment action, so any URL scheme works: `https:` pages open in the
  system browser, and deep links such as `things:///`, `maps:`, `tel:`, `mailto:`, or another
  app's custom scheme hand off to that app. `[text](url)` links come from
  `AttributedString(markdown:)`; bare URLs (`https://…`, and `www.` hosts) are auto-linked by an
  `NSDataDetector` pass, since Markdown parsing doesn't do that. If nothing can handle a URL
  (an app that isn't installed), show a brief "Can't open link" notice rather than failing
  silently. Links are styled as links (accent color, underlined) and are exposed to VoiceOver
  as links. Tapping a link must not toggle a checklist box on the same line, and the box and
  the link are separate tap targets. Tests cover link extraction from inline Markdown, bare-URL
  detection, and custom-scheme URLs surviving unchanged.
- **Out of scope**: images, tables, HTML, and nested lists beyond one level. The importer
  (`MarkdownImportViewModel`) doesn't change in this phase.
- **Tests**: Swift Testing, parameterized (input Markdown → expected blocks/inline runs),
  covering plain text passthrough, each block type, links, malformed or unclosed markup, and an
  empty note.

**Implemented** (2026-12-28), reworked after hands-on testing. Final interaction model:
- **Tap an item** (anywhere but its note icon): opens the item form exactly as before.
- **Tap an item's note icon** (or the note line on Nav Log and Routines rows): opens that note on
  its own (`NoteView`, `Views/ItemNotesViewer.swift`), with no access to the rest of the item.
  A **View / Edit segmented toggle** at the top switches between rendered Markdown (links open,
  checklist boxes toggle) and the raw text; **Cancel** and **Save** are always in the toolbar.
  Changes are held in a draft that both modes show, so an unsaved edit can be previewed: Save
  stores it and closes, Cancel discards it and closes (after a confirmation if there are
  unsaved changes; swiping the sheet down is blocked in that case). Ticking a checklist box
  stores immediately when nothing else is pending, and otherwise joins the unsaved edits. An
  empty note opens in Edit. Full screen on iPhone, a large sheet on iPad and Mac.
- **In the item form** (all three variants): the notes field is a truncated three-line preview
  (`ItemNotesPreviewButton`) that opens the same `NoteView`; edits go to the form's working
  copy and are stored when the form is saved, like every other field.
- Supersedes the earlier idea of an item-level read mode with an Edit button; `ItemReadView` and
  the router change were removed.

Implementation notes and deviations:
- `MarkdownNoteRenderer` (`Views/`) is Foundation-only: `blocks(from:)`, `inline(_:)`,
  `previewText(from:lines:)` and `togglingChecklist(in:line:)`, covered by
  `MarkdownNoteRendererTests`. It is a new parser rather than an extension of
  `MarkdownExportView`'s preview, which is unchanged.
- `MarkdownNotesView` (`Views/Components/`) renders the blocks.
- Rows that showed the raw note now show a plain-text preview of its first line (markers
  stripped): Nav Log and Routines rows.
- A routine occurrence (instance) holds its own copy of the note, so checking a box on today's
  occurrence only affects that day; checking one on the template in the Routines tab changes the
  template. Left as is per the decision above.
- Not done: a formatting toolbar in the note editor (see "Markdown Note Editing Aids" under
  Future Plans), and `.textSelection` on rendered notes (dropped to keep link and checkbox taps
  reliable).
- *Tweak (2026-12-29):* the note view has the paper plan look: page background, IBM Plex Mono
  type, a square View / Edit toggle (the chosen side a highlighter stamp) instead of the system
  segmented control, and the rendered note or the editor on a bordered paper card. Checklist
  boxes use ink, bullets and numbers muted, and links route blue.

---

## Version 0.3 — Rich Item Content

Web links and photo attachments on items.

### Phase 0.3.1 — Rich Item Content
- **Web links**: add an optional `url: URL?` field to `PlanItem`; surface in `ItemForm` as a "Link"
  row (paste or type a URL); display as a tappable row in the day view and nav log (opens in-app
  browser via `SFSafariViewController` or system browser); show a globe icon on pills/rows that have
  a link; include URL in any export/share output
- **Photos**: add photo attachments to items — store images externally (CloudKit `CKAsset` or a
  local file URL referenced from the model, not raw data in SwiftData) to avoid hitting
  SwiftData/CloudKit record size limits; allow one or more photos per item; show a thumbnail strip
  in the edit form and a compact camera icon badge on pills; photo viewer on tap; full iCloud sync
  of assets; consider storage implications and warn the user if iCloud storage is low

---

## Version 0.4 — Local Notifications

Deadline notifications and the app-icon badge for passed items.

### Phase 0.4.1 — Local Notifications
*(Moved from Phase 0.2.6 on 2026-12-26 to keep Version 0.2 focused on the core app.)*
- Request notification permission on first use of a deadline item
- Schedule a `UNUserNotificationCenter` notification when a deadline item is saved
- Cancel/reschedule notifications when item is edited, completed, canceled, or deferred
- Notification times use the `DaySection` boundaries; if Custom Day Segments & Schedules (Future
  Plans) ships, they follow the effective schedule instead
- **App icon badge for passed items**: the badge shows how many of today's items are in Passed
  (Phase 0.2.5's definition: open plan items past their deadline or whose segment has ended), so
  you can see what slipped without opening the app.
  - Needs badge permission (`UNAuthorizationOptions.badge`); ask alongside the notification
    permission above. Set with `UNUserNotificationCenter.setBadgeCount(_:)`.
  - The count changes as time passes, not just when the app is open: an item becomes passed at its
    deadline or when its segment ends. Plan for updating it then — e.g. schedule silent local
    notifications that carry the new badge count at each of today's transition times, and
    recompute on every save, on launch/foreground, and at midnight (when it resets to 0).
  - Open questions: count Reminders past their due time too, or plan items only? Include
    Maintenance items? Should there be a setting to turn the badge off (Phase 0.5.1)?
  - Keep it in sync across devices: a completion on the Mac should clear the iPhone's badge once
    iCloud sync delivers it (recompute on the remote-change notification).

---

## Version 0.5 — Settings & Menu Cleanup

User-configurable settings and a cleanup pass on the app's menus.

### Phase 0.5.1 — Settings
- `SettingsView` navigated to from ⚙ button
- **Calendar settings**: toggle to enable/disable calendar event display; multi-select list of
  available calendars (uses `CalendarService.availableCalendars()` +
  `AppStorageKeys.selectedCalendarIDs`; empty = all); if permission was denied or not yet granted,
  show a link to open Settings
- **Reminders settings**: similar toggle + list picker for reminder lists; same permission recovery
  link
- **Permission prompt on first filter tap**: when the user taps the Calendar or Reminders filter
  pill for the first time, prompt for permission then and there (rather than waiting for the day to
  load); on grant, show the calendar/list selector immediately
- **Day section boundaries** *(would be superseded by Custom Day Segments & Schedules in Future
  Plans, which makes segments fully custom and schedule-based; if that ships, build it instead of
  this `@AppStorage` approach)*: edit start/end hours for each day section; store in `@AppStorage`;
  `DaySection.containing(_:)` reads from stored values instead of hardcoded hours; also update
  `DaySection.timeRangeLabel` to compute dynamically from stored boundaries instead of hardcoded
  strings
- **"Rise & Shine" pre-morning section** *(moot if Custom Day Segments & Schedules in Future Plans
  lets users add segments)*: consider adding an early-morning section (e.g. 5–6 AM) for
  first-thing-out-of-bed habits; or expose Morning's start time as a user-adjustable boundary so the
  section stretches to cover it
- **✅ Rename "Night" → "Bedtime"**: `DaySection` already has no `.night` case — the six cases are
  firstThing/morning/midday/afternoon/evening/bedtime; making section names fully user-editable
  alongside their time boundaries remains open
- Any other preferences surfaced here as phases are completed

### Phase 0.5.2 — Menu Cleanup
*(Placeholder added 2026-12-26; scope to be defined.)* After the Cockpit toolbar work in Version 0.2
(Focus menu, View Options, Select mode) and the Settings screen above, tidy the app's menus so
they're consistent: what lives in the toolbar vs. the More menu vs. Settings, naming, ordering,
and the "developer" button for cleaning and syncing data (hide it in production builds).

---

## Version 0.6 — Device Specialization

Layouts and interactions tuned for each device family: iPad, Mac, and the foldable iPhone.

### Phase 0.6.1 — iPad Extras
- Adopt adaptive layout using `horizontalSizeClass` — on regular width, consider a two-column split
  (e.g. date/section list on left, day detail on right)
- Verify `HFlow` pill layouts scale well on wider screens
- Keyboard navigation and hardware keyboard shortcuts (arrow keys to navigate days, etc.)
- Test with Stage Manager and multitasking split views
- Pointer/cursor hover states for trackpad users

### Phase 0.6.2 — Mac as the Planning App
Lean into the core workflow (see Phase 0.1.17): **plan the day on the Mac, execute it on the
iPhone**. Today the Mac build is the iPhone UI in a window. Give it its own design instead: a
normal-looking Mac app built for planning, without the "paper plan" look.

Two parts. Part 1 is small and independent, so it can ship early on its own. Part 2 is the big
one and needs a design pass (mocks) before code.

- **Part 1 — Mac menus and keyboard shortcuts**
  - Real menu bar commands (SwiftUI `.commands` / `CommandMenu`) instead of hidden zero-size
    buttons, so every shortcut is discoverable in the menus. Replaces the "Mac menu bar
    integration + window minimum size" bullet formerly in Phase 0.8.1.
  - **Cmd+F** for Find in every view. The Cockpit already has a hidden Cmd+F button (Phase 0.2.5);
    move it to the Edit ▸ Find menu and make it work in Maintenance and Nav Log too.
  - **Cmd+Left / Cmd+Right** for previous / next day, **Cmd+T** to go to today.
  - Others to consider: Cmd+N new item, Cmd+I import, Cmd+E export day, Delete to delete the
    selected item, Space or Return to complete/edit it, Cmd+, for Settings.
  - A sensible minimum window size.
- **Part 2 — Mac planning layout**
  - **Native Mac look**: standard sidebar, lists/tables, toolbar and inspector instead of the
    paper-plan cards. Use the system materials and controls; keep the app's accent color and
    icons so it's still recognizably the same app.
  - **Built for planning, not executing**: room to see and arrange more than one day — e.g. a
    sidebar of days (or a week strip), the selected day's segments in the main area, and an
    inspector for the selected item's details. Easy multi-select, drag between days and
    segments, and bulk actions (move, categorize, flag). Live execution features matter less
    here (NOW marker, countdown, Passed).
  - **Shared logic, separate views**: keep `DayViewModel` and the services shared; add
    Mac-specific views behind `#if os(macOS)` (or a separate view tree) rather than more
    conditionals inside `CockpitView`.
  - **Effect on other phases**: the paper treatment phases (0.2.8 Maintenance, 0.2.10 Nav Log)
    become iOS/iPad only. Phase 0.6.1 (iPad) should decide whether iPad on a regular width
    borrows this planning layout or stays with the iPhone one.
  - Open questions: is Mac-only "planning" still the same three tabs, or one window with a
    sidebar? Does the Mac need the Flight Report and Passed views at all?
  - **Dedicated desktop experience, focused on planning**: the Mac stops being the iPhone UI in a
    window and becomes its own desktop-optimized app. The paper plan look is the phone's
    "execute" look, and it doesn't translate well to a desktop window, so the Mac gets a native
    look and standard macOS conventions instead. Same data and logic underneath; completely
    different experience on top.
    - **Same data and logic, separate views**: the SwiftData models, `DayViewModel`, the services
      (Calendar, Reminders, categories), iCloud sync, import/export and the routine
      materialization all stay shared. Only the view layer forks, as a separate Mac view tree
      with its own root, so the iPhone views don't accumulate `#if os(macOS)` conditionals.
    - **A real macOS menu bar**: File (New Item, New Routine, Import…, Export Day…, Export
      Routines…), Edit (Undo/Redo, Find, Delete, Select All), View (sidebar and inspector,
      previous/next day, Go to Today, filters), Window and Help. Settings moves to the standard
      Settings window (Cmd+,) instead of an in-app sheet. Every shortcut shows up in a menu so it
      is discoverable. This builds on Part 1.
    - **Native look and feel**: system fonts, materials and colors; standard window chrome,
      toolbar, sidebar and inspector; lists and tables with the usual selection, context menus
      and drag and drop; light and dark follow the system. No monospaced type, hard borders,
      highlighter or Paper Night. Keep the accent color and app icon so it is still recognizably
      the same app.
    - **Built for planning, not executing**: see more than one day at once, arrange items by
      dragging between days and segments, multi-select with bulk actions, and edit routines as a
      set. Live-execution features (NOW marker, countdown, Passed) are optional here.
    - **Item entry and editing on the Mac**: today the Mac shows the iPhone's item form in a
      sheet, and it looks like a stock form that does not fit a desktop window. Replace it with an
      inspector for the selected item, plus a quick way to add an item inline. Contexts get a
      desktop-appropriate picker, such as tokens or a popover with all of them visible.
      `ItemFormRouter` (added during the item form prototype; see
      `docs/stories/item-form-prototyping.md`) is the place that chooses a form per platform, so
      the Mac can get its own without touching the iPhone forms.
    - **Needs a design pass first**: mocks of the window layout and the inspector before any code,
      as noted for Part 2 above.
    - **Open questions**: one window with a sidebar, or tabs? Multiple windows (for example one
      per day)? Does Undo/Redo apply to item edits? Does the iPad borrow any of this at regular
      width (see Phase 0.6.1)?

### Phase 0.6.3 — iPhone Duo
*(Moved here from Phase 0.8.2 Fit and Finish on 2026-12-26.)*
- **Handle and test the foldable iPhone ("Duo")** *(moved here from Future Plans)*: check every
  tab folded and unfolded, and while switching between them. Layouts should adapt to the wider
  unfolded screen (likely sharing the regular-width work from iPad, Phase 0.6.1) and keep scroll
  position, selection, and open sheets across the change. Test in the simulator, and on a device
  if one is available.

---

## Version 0.7 — Sharing & Export

A general sharing and export pass, including the Routine Markdown import flow.

### Phase 0.7.1 — Sharing & Export
A general look at sharing across the app, rather than one-off share buttons per view.
- **Per-day share icon in the Nav Log view** *(originally tracked in Phase 0.2.10, moved here)*:
  share a day's plan as text (or richer format — TBD) via the standard `ShareLink`/share sheet
- What else is worth sharing? A single item, a date range, search results, a whole routine/schedule
  from the Maintenance view — figure out the right scope(s) rather than just the one Nav Log case
- Decide on output format(s): plain text summary, Markdown, something richer (PDF? image?) —
  consider round-tripping with Markdown Import (Phase 0.1.21) for a plain-text/Markdown format,
  since that's already a supported input format
- Standard `ShareLink` throughout rather than bespoke share-sheet plumbing per view
- See also the "Web links" item in Phase 0.3.1 (Rich Item Content), which mentions including a URL
  in "any export/share output" — make sure that lands here once this phase is scoped
- ✅ *(implemented ahead of this phase being fully scoped)* Maintenance-tab export: a toolbar button
  renders every routine item as Markdown — grouped by schedule (`## Every Day`/`Weekdays`/
  `Weekends`/custom, same as the schedule cards), then by day segment as a `###` subsection
  (`First Thing`…`Bedtime`, then `Open`) — with each item listing flagged status, categories, and
  notes. (Days-of-week and segment are conveyed by the nested headers, not repeated per item.)
  **Round-trip import is not supported**: `MarkdownImportViewModel` cannot reconstruct the
  exported schedule/segment structure or all item metadata. `ProposedItem` only carries
  title/section/recurrence/weekdays (flagged status, categories, and notes aren't read back), and
  its fallback parser (used when Foundation Models is unavailable) would treat every nonempty
  export line — headings and `- ` metadata alike — as its own item rather than reconstructing the
  original ones. Other scopes (Nav Log day, single item, date range, search results) are still
  open.
- **Routine Markdown import** *(not yet implemented)*: a dedicated import flow for the Routine
  tab. The current Markdown Import (Phase 0.1.21) has no parser capable of reconstructing
  `RoutineMarkdownExporter`'s output — it has no concept of the nested `##` schedule / `###`
  segment headers, and its fallback parser would read each `#### Title` heading and each
  `- Flagged:`/`- Categories:`/`- Notes:` metadata line as its own separate item rather than
  folding them into one template. This needs new parsing logic (AI-assisted and/or structural,
  keyed off the heading levels) that reconstructs one template per `####` block — its weekday
  pattern from the enclosing `##` schedule name, its day segment from the enclosing `###` name,
  and its flagged/categories/notes fields from that block's `- ` lines — not just a reuse of the
  existing title-only fallback parser. Also gives Routine the paste-to-import flow that Phase 0.2.7
  already flagged belongs on its own, separate from the Day view's import.
  **Decided 2026-12-26**: this is a completely separate import view, reached from the Maintenance
  tab, built around the Maintenance export format above — not a mode of the day import, which
  carries no routine options at all (Phase 0.2.7).
- ✅ *(implemented ahead of this phase being fully scoped)* Day (Cockpit) export: the same
  pattern as the Routine export above, but for the currently selected day's items — grouped by day
  section only (a single day has no weekday grouping) — including each item's completion status
  (pending/completed/canceled) and whether it's a routine item, alongside flagged status, segment,
  categories, and notes.
- ✅ Shared export sheet (`MarkdownExportView(title:markdown:)`, generalized from an earlier
  Routine-only `RoutineExportView`) adds a Preview/Raw toggle — Preview renders the app's own
  Markdown subset (`#`/`##`/`###`/`####` headers, `- ` bullets) with real heading styles and
  bullets via a small line-by-line parser, since `Text`/`AttributedString` don't apply block-level
  Markdown styling on their own; Raw shows the plain text. Both are text-selectable; Copy and Share
  always act on the underlying raw Markdown regardless of which tab is showing.
- ✅ Extracted the per-tab rendering logic out of `RoutineView`/`CockpitView` into standalone,
  stateless `RoutineMarkdownExporter`/`DayPlanMarkdownExporter` enums (plain data in, `String`
  out — no `@Query`/`@Environment` dependency) so it's unit-testable without a `ModelContainer`;
  covered by `RoutineMarkdownExporterTests`/`DayPlanMarkdownExporterTests`.

---

## Version 0.8 — UX Audit & Polish

Addresses usability findings from real-world use and adds aviation-themed polish, accessibility,
localization, and the user's guide.

**Suggested execution order:** the numbering groups work by theme, not by sequence. Start with
the structural parts of Phase 0.9.1 (the `RoutineTemplate` split, deleting the retired Day/Cards
views, and the section → segment rename) *before* the UX audit (0.8.1), polish (0.8.2), and
performance audit (1.0.1) — otherwise those passes get partly redone against code that's about to
change. That means running the structural part of Version 0.9 ahead of this version despite the
numbering. The test-related items in 0.9.1 (ViewInspector, UI tests) stay late, once the views stop
churning.

### Phase 0.8.1 — Full-App UX Audit
A holistic pass across the three active tabs (Cockpit, Maintenance, and Nav Log), rather than scattering
open-ended "UX audit" items across individual view phases. Best done by using the app for a real
stretch of time (à la Phase 0.1.14) and noting friction points, then fixing what's found.
- **Cockpit tab** (formerly the Paper Plan view): general UX audit and fix
  - *Header:* consider making the Cockpit header look more like the Maintenance and Nav Log
    ones (form code, title, rule, label/value stats; pinned) *(added 2026-12-29)*.
  - *Context selector layout:* the selector is awkward, with extra space around it. Tighten the
    padding and spacing *(added 2026-12-29)*.
- **Maintenance tab**: general UX audit and fix *(originally tracked in Phase 0.2.1)*
- **Nav Log tab**: general UX audit and fix, plus the items left over from Phase 0.2.10 *(moved
  2026-12-26)*:
  - *Swipe gestures on today/future items* (cancel, defer, flag, delete): dropped when the Nav Log
    moved from a `List` to a `ScrollView` of day cards, since swipe actions need a `List`. Decide
    whether to bring them back (custom swipe handling) or keep the long-press menu only, which is
    what the Cockpit does (Phase 0.1.14 retired swipes).
  - *Check on device:* scroll jumps when older days load above, now that edge-triggered growth
    waits for the first scroll to today to settle.
  - *Future days' recurring items:* future days show only one-off items, not projected routine
    instances, since routines can still change. Revisit a non-interactive "ghost" preview.
  - *Left out of the paper redesign:* the mock's always-visible search box and TIME ZONE cell,
    and "Completed 07:22" times (`PlanItem` stores no completion time).
- **Toolbars**: general UX audit and fix for toolbars across the app — are they consistent? Are they
  intuitive? Useful? Ready to ship? For one thing, there may still be a "developer" button for
  cleaning and syncing data — we need to hide that for production builds.
- **Nav Log top area (Liquid Glass pass)**: the current top area (nav title, filter capsules row,
  search field) was hand-rolled before Liquid Glass conventions solidified and reads as visually
  inconsistent with the rest of the app's Liquid Glass toolbars *(moved here from Phase 0.2.10)*.
  Consider: moving Flagged/Done/Missed/category filters into a proper Liquid Glass
  `ToolbarItemGroup` (menu or filter icon, matching `FlightPlanView`'s filter menu pattern) instead
  of a custom `safeAreaInset` capsule row; and exploring whether the search field could live at the
  bottom of the screen instead of the top (closer to thumb reach, similar in spirit to the "Relocate
  '+' button to thumb zone" idea in Phase 0.8.2) — no clean built-in SwiftUI way to do this with
  `.searchable` today, would likely need a custom search bar.
- **Per-filter "only" option**: generalize the Nav Log Missed/Flagged isolate-style toggles (see
  Phase 0.2.10) into a general `FilterSheetView` affordance — each filter (Calendar, Reminders,
  category, etc.) could offer a "show only this" mode, not just show/hide. Originated from wanting
  to view just Calendar events or just Reminders at a glance; audit whether Calendar/Reminders
  specifically need this most, then decide how general to make the underlying mechanism.
- **Per-segment add button on every Cockpit segment**: the Cockpit only offers "Add item" in the
  current segment (Phase 0.2.5), and Nav Log already has a per-segment `+` for today and future
  days (Phase 0.2.10). Extend the Cockpit so every non-ended segment has one, so the user can add an
  item directly into that segment without going through the main Add form and re-selecting the
  segment.
- **Relocate "+" button to thumb zone**: move Add Item out of the top navigation bar and into the
  lower portion of the screen (within thumb reach), similar to the floating compose button in Mail
  and the new-reminder button in Reminders; explore options that don't conflict with the system tab
  bar
- **Progress indicator tweak**: Color-code the main progress indicator based on status/time, e.g.
  green/yellow/red; use the same colors/calculation the segments
- **Visual treatment of Calendar events and Reminders**: make them stand out more (or less) from
  plan items — for example, italic font or a distinct row style

### Phase 0.8.2 — Fit and Finish
- Address findings from Phase 0.1.14 usability testing
- Bug fixes, UX tweaks, visual polish
- **Compact past-day Flight Report** *(moved here from Phase 0.2.11)*: past days (Phase 0.2.5's
  `pastDayReportView`) render items at the same prominent size as the live day, which is too much
  for a read-only recap. Shrink the item text (e.g. footnote/caption instead of body) and tighten
  the row/pill spacing so a whole day fits on screen with little or no scrolling. Look at the rest
  of the past-day layout while there (flight card, section headers) for anything else that can be
  smaller or dropped. Still scale with Dynamic Type — use a smaller text style, not a fixed point
  size.
- **Baggage-tag look for contexts**: context pills (the "baggage tags") should actually look like
  baggage tags (a tag shape with a punched hole and string loop), similar to the tags in the
  Things app, instead of plain capsules. Decide where it applies (item form, Cockpit pills, context
  selector, Intake Review's Baggage Tags board) and check it stays legible at small sizes and
  with Dynamic Type *(added 2026-12-29)*.
- **Categories rework?** Make the categories selector work just like MapsPlus? It's really nice in
  MapsPlus. Decide this together with the Projects support spike (Future Plans), which asks the same
  "fuller category management" question.
- **Aviation-themed day-view additions**: explore "Flight Rules" and "Type of Flight" (work day /
  weekend / vacation?) fields on `Day`. (The editable flight name — "Aircraft Identification" — and
  the "Today's Destination" day intention shipped in Phase 0.2.5, see "Day intention note" there.)
- **Note**: the "Day note area" freeform-intention-field item originally tracked here has moved to
  Phase 0.2.5 ("Day intention note") — same idea, consolidated into one roadmap entry rather than
  two.
- **Readability & accessibility**: Dynamic Type support across all text styles; VoiceOver labels on
  interactive elements (pills, rows, filter toggles, progress ring); minimum tap target sizes;
  sufficient color contrast in all themes; test with Accessibility Inspector. **Immediate concern:
  font sizes and contrast are too small/dim — prioritize this.**
- **Summary vs. full view**: reconsider the collapsed/expanded section toggle as a "summary vs.
  full" mode — the collapsed state could show a compact AI-generated summary card, and the expanded
  state shows the full item list; more flight-plan-like than a simple show/hide
- **Fix all `docs/known-bugs.md` entries** before this phase is considered done
- **Make Calendar and Reminders access read-only**: no need for read/write access anymore
- **Haptics**: `UIImpactFeedbackGenerator` on complete, cancel, and defer actions;
  `UINotificationFeedbackGenerator` on completion celebration
- **Bounce-back animation for refused drops**: dragging an open item (e.g. out of the Cockpit's
  Passed area) onto an already-ended segment is refused in `CockpitView.handlePillDrop` via
  `DayViewModel.canMove`, but the pill still animates as if it landed in the segment before
  reappearing in Passed — the destination accepts the drop at the system level and only declines
  it in the action closure. The polish is to refuse up front so the pill springs back to where it
  started. First attempt (tracking the dragged item with `onDragSessionUpdated`, then returning
  `DropConfiguration(operation: .cancel)` from `dropConfiguration` on ended segments) built fine
  but felt off on device and was rolled back; next candidates are disabling ended-segment
  destinations with `dropDestination(for:isEnabled:action:)` while an open item is dragged, or
  moving the segments to a `DropDelegate` whose `dropUpdated` proposes `.cancel`. Needs on-device
  testing; watch for flicker from re-rendering mid-drag and for a changed default drag badge.
- **High contrast theme**: new `DFPTheme` case with larger text, stronger borders, and high-contrast
  color pairs
- **Completion celebration and day summary**: when the last pending item is checked off for the day,
  trigger a reward moment — confetti burst or similar animation, progress ring transforms into a
  large checkmark (or full green fill), brief haptic feedback — and replace the Open area with a
  summary of everything accomplished that day (an on-device AI summary, falling back to a plain
  list)
- ✅ **Aviation UI spike**: shipped as the Paper Plan Cockpit view in Phase 0.2.4 (monospace type,
  flat borders, hard shadows, "Paper Night" dark mode). Remaining question is whether Maintenance and
  Nav Log adopt it — see Phases 0.2.8 and 0.2.10.
- **Localization**: wrap all user-visible strings in `String(localized:)` or `LocalizedStringKey`;
  add a base `Localizable.xcstrings` catalog; verify date/time formatting uses locale-aware
  formatters (already done via `.dateTime` format style)
- **iCloud sync status indicator**: surface iCloud sync state to the user — detect whether iCloud is
  signed in and whether the CloudKit container is reachable; show a subtle banner or Settings badge
  if sync is unavailable (signed out, iCloud Drive disabled, or network unreachable); explain what
  it means for cross-device data (not lost, just not synced yet); deep-link to Settings for
  remediation
- **iCloud sync error handling**: handle and surface CloudKit error conditions gracefully —
  out-of-storage (prompt to manage iCloud storage), network offline (silent retry with status
  indicator), container initialization failure (fallback to local-only mode with a clear
  explanation); avoid silent data loss or confusing missing-item states
- **Clean up seed data**: personal test habits in `ModelContainers.swift` must be removed or
  replaced with a minimal, generic example set before shipping
- ✅ Add an app icon — see `app-icon.md` for the design description
- **New app icon**: replace the current icon with a fresh design; update `app-icon.md` and the
  asset catalog to match.
- **User's guide**: write a short guide covering the core concepts (flight plan metaphor, sections,
  recurring habits, Markdown import) and the key gestures/actions; ship it as an in-app help sheet
  or a public web page linked from Settings

---

## Version 0.9 — Tech Debt

Pay down structural debt before the launch-prep pass.

### Phase 0.9.1 — Tech Debt
- **Split `PlanItem` into `RoutineTemplate` + `PlanItem`**: see
  `docs/plans/routine-template-refactor-plan.md` for the full plan. `PlanItem` currently plays three
  roles (template / instance / one-off) via `isTemplate`/`template` flags, which is the root cause
  behind several drag-and-drop and dedup bugs fixed in the `day-segment-dup-item-bug` work. Since
  the app hasn't shipped, no CloudKit migration cost to worry about.
- Drop old Focus/Cards view code once no longer needed (CardDeckView, commented-out Cockpit tab,
  etc.)
- **Check whether the retired Day tab is still unused; if so, delete it**: `FlightPlanView.swift`
  and its commented-out `Tab("Day", …)` entry in `DayView.swift` (see Phase 0.2.4) were kept around
  after the Paper Plan view replaced it, in case it was worth reviving. If nobody's gone back to
  it by now, remove `FlightPlanView.swift` and the commented-out tab entry outright instead of
  carrying dead code forward.
- ✅ **Split `CockpitView` into per-mode views** *(moved here from Phase 0.2.11)*: `CockpitView.swift`
  is ~1,800 lines in one struct, with each specialized layout as a private `some View` function.
  Extract each one that's a distinct mode or card into its own SwiftUI view (file under
  `Views/Cockpit/`), passing the data it needs rather than reaching into `CockpitView` state:
  - the past-day Flight Report (`pastDayReportView`, `reportItemRow`)
  - the future-day layout (Up Next titled "Scheduled", no Passed)
  - the live today layout and its cards: `upNextCard`, `passedCard`, `agendaRow`, `openCard`
  - the flight status card (`flightStatusCard`, `flightNameField`, `destinationField`,
    `paperProgressBox`, `briefingRow`, `routeIntentionsLine`)
  - the date header (`dayLabel`, `dayLabelText`, `dayArrowButton`)
  - and, when it's built, Category Focus Mode's flat view (Phase 0.2.12)

  `CockpitView` then just picks which mode to show for the selected date and filters. A pure
  refactor: no visual or behavior changes, existing tests stay green. Consider pulling it forward
  ahead of Focus Mode (Phase 0.2.12) or the Mac layout (Phase 0.6.2), so they touch small files
  instead of one big one. Covers the Cockpit part of the "check and clean up file and class
  organization" bullet below.
  - **Done** *(2026-12-14)*: `CockpitView.swift` went from ~1,900 to ~470 lines; the pieces live
    in `Views/Cockpit/` (`CockpitDateHeader`, `CockpitFlightStatusCard` with `CockpitBriefingRow`,
    `CockpitUpNextCard`, `CockpitPassedCard`, `CockpitSegmentCard`, `CockpitOpenCard`,
    `CockpitFocusView`, `CockpitPastDayReport`, and the shared `CockpitPill`,
    `CockpitDeadlineRow` and `CockpitCardHeaders`). Deviations: the Flight Status card owns its
    own `@Query<Day>` and flight-name/destination editing; Up Next and Passed expansion state
    stays in `CockpitView` (passed as bindings) so it survives a card disappearing, while the
    report sections' state moved into `CockpitPastDayReport`; "move to now" is now
    `DayViewModel.moveToNow(_:in:)`. No separate future-day view was needed, since the live
    layout already covers it (Up Next titled "Scheduled").
- **Unify the Cockpit paper styling shared across tabs**: the Cockpit and Maintenance tabs share
  `CockpitStyle` tokens, but a few treatments are re-stated by hand instead of shared, so they can
  drift apart. A pure refactor with no visual change:
  - *Card chrome*: `CockpitSegmentCard` draws the flat surface, square border and offset shadow
    inline, which `.cockpitCard()` (in `CockpitStyle.swift`) already mirrors for Maintenance. Have
    it use `.cockpitCard(borderColor:lineWidth:)`, and check whether `CockpitOpenCard`,
    `CockpitFlightStatusCard` and `CockpitFocusView` (which also draw the surface and/or shadow
    inline) can do the same.
  - *Flagged-title highlighter*: the `inkOnHighlighter` text, 3 pt horizontal padding and
    `highlighter.opacity(0.8)` background is copied in `CockpitPill` (pill and
    `CockpitDeadlineRow`), `CockpitPastDayReport`, `RoutineView` (two routine rows) and the
    Register (Paper) row in `MaintenanceStyles.swift`. Pull it into one shared view modifier that
    takes the unflagged text color, since each site picks a different one.
- Audit and fix architectural issues — too much logic in views that belongs in view models, or view
  model logic that belongs in services
- Check and clean up file and class organization; update the architecture doc (the Cockpit
  split into per-mode views is its own bullet above)
- Architecture review & refactor
- **Rename code to match final view names**: Rename day "section" to "segment" in the code. Also
  check backing code for Timeline view, Day view, etc.
- **Rename "Category" to "Context" in the code** *(added 2026-12-13)*: the UI says "Context" since
  Phase 0.2.12, but types, files and properties still say category (`Category`,
  `CategoriesSelectFlow`, `CategorySelectionService`, `CategoriesToolbarButton`,
  `PlanItem.categories`, …). The `Category` SwiftData model is synced through CloudKit, so check
  whether renaming the model (or only its Swift type, keeping the stored name) needs a migration.
  Also weigh it against the MapsPlus shared-component idea below, which shares the category
  code by its current names.
- **Shared component library with MapsPlus** *(tech note)*: `DFPTheme`/`DFPThemeViewModifier`,
  `CategoryCapsule`, `CategorySelectionService`/`SelectedCategories`, `CategoriesEditView`, and
  `AppStorageKeys` are near-identical to their MapsPlus counterparts. When the time is right,
  extract these into a local Swift Package (e.g. `AppSharedUI`) shared by both targets. Candidate
  modules: `Theming` (theme enum + modifier), `CategorySelection` (service + views),
  `CommonPreferences` (AppStorageKeys pattern). Do NOT do this until both apps are stable —
  premature extraction adds friction with no user benefit.
- **`DaySectionView` / `DayView` cleanup**: the pill grouping logic (regular / done / cancelled /
  habits rows), summary generation triggers, and section visibility conditions have been iterated
  heavily — audit for redundant conditionals, simplify padding logic, and consider whether any of it
  belongs in `DayViewModel` instead of the view
- **✅ CloudKit dedup for user-created templates**: `deduplicateItems` now performs a second pass
  matching `title + daySection + recurringWeekdays`, merging instances onto the canonical copy
  before deleting duplicates.
- **✅ Unit tests (Swift Testing framework)**: `DaySection`, `DayViewModel`, `ItemFormViewModel`,
  `CategorySelectionService`, `CategoriesEditViewModel`, and `ModelContainers` (dedup/seed logic) —
  154 parameterized test cases across 6 files in `DailyFlightPlanTests/`; ~82% combined line
  coverage on the tested files (~96% on `DaySection`/`ModelContainers`, ~97% on
  `ItemFormViewModel`/`CategorySelectionService`, 58% on `DayViewModel` since its FoundationModels
  AI-summary and live-clock code paths are intentionally untested).
  - **Deviation**: `CalendarService`/`RemindersService` skipped — both are thin EventKit wrappers
    with no independent logic to test; `MockCalendarService`/`MockRemindersService` are the test
    doubles themselves, not test subjects.
  - **Addition**: `ModelContainers` wasn't in the original list but had real, previously-untested
    logic
    (`deduplicateItems`/`deduplicateInstances`/`deduplicateCategories`/`seedSampleDataIfNeeded`)
    worth covering.
  - **Production change for testability**: `DayViewModel.currentTime` gained an `init(currentTime:)`
    parameter (defaults to `.now`) so clock-dependent logic (missed items, current section,
    auto-collapse, past sections) can be tested deterministically instead of racing the real clock.
  - **Environment note**: the default Xcode-autocreated scheme was replaced with an explicit shared
    scheme (`DailyFlightPlan.xcscheme`) to disable the placeholder UI test stubs (slow to run) and
    enable code coverage.
    `ItemFormViewModelTests`/`DayViewModelTests`/`CategoriesEditViewModelTests`/`ModelContainersTests`
    are marked `@Suite(.serialized)` — parallel SwiftData/`@Model` access across suites was crashing
    the test process on this beta OS/Xcode combo.
- **✅ CI unit tests (GitHub Actions)**: `.github/workflows/tests.yml` runs the unit tests on an
  iOS 27 simulator (the `xcode-27` runner image, since the deployment target is now iOS 27) on
  every PR and push to `main`, with a per-file coverage table in each run's summary (mirrors
  MapsPlus). When hosting tests, the app uses an in-memory, non-CloudKit model container so tests
  never need iCloud or touch the real store.
- **View tests (ViewInspector), once the project is more stable**: SwiftUI views are the main
  coverage gap (`FlightPlanView`, `CardDeckView`, `RoutineView`, `MarkdownImportView`, `ItemForm`
  near 0%). Add ViewInspector unit tests as MapsPlus did, but wait until the views stop churning
  so the tests aren't rewritten every phase.
- UI tests (XCUIAutomation), once the project is more stable: core flows — add item, complete
  item, cancel/defer item, navigate days, open settings. Currently disabled in the scheme (see
  note above) pending a real pass at this item.
- **Nightly UI tests**: run the UI test suite on a nightly schedule (e.g. a scheduled GitHub
  Actions workflow) rather than on every PR, since UI tests are too slow for the per-PR unit-test
  workflow.

---

## Version 1.0 — Prep for Launch

The final stretch: a performance and stability audit, then beta testing. This is not an App Store
release — nothing is being sold (see "In-App Purchases POC" under Future Plans).

### Phase 1.0.1 — Performance & Stability Audit
- Performance audit — run through Instruments to find hangs, glitches, memory issues, energy
  efficiency, Core Data issues, etc.
- **Startup freeze** *(moved here from Phase 0.8.2)*: app visibly freezes for a moment on cold
  launch before becoming interactive; profile with Instruments (Time Profiler + SwiftUI) to find the
  bottleneck — likely candidates are SwiftData store initialization, initial `@Query` evaluation, or
  first-run materialization happening on the main thread
- **Calendar/Reminders load delay on day switch** *(moved here from Phase 0.8.2)*: noticeable lag
  when navigating to a new day because `fetchCalendarEvents()` and `fetchReminderItems()` are
  triggered by `.task(id: viewModel.selectedDate)` and run sequentially; consider prefetching
  adjacent days, caching results, or showing a subtle loading state while data arrives
- **Tap-to-complete feels sluggish** *(moved here from Phase 0.8.2)*: tapping an item pill/row to
  mark it complete has a noticeable delay before the checkmark/strikethrough responds. Profile the
  tap path (model mutation, `.animation` modifiers, and surrounding `@Query` re-evaluation) to find
  where the latency is coming from.
- **Section header expand/collapse animation gets sluggish** *(moved here from Phase 0.8.2)*: the
  collapse/expand animation on day-segment headers degrades over time/use. Profile with Instruments
  to see whether it's animation-count buildup, view-identity churn forcing unnecessary re-renders,
  or something else. Re-check against `CockpitView`, since `FlightPlanView`/`CardDeckView` are
  slated for deletion in Phase 0.9.1.
- Make sure it runs well on older phones
- Make sure it runs okay on iPhone SE, which is as slow and small as we're going to support.
- Fix all compile-time warnings 
- Fix all runtime warnings.
- Confirm cross-device syncing is working as expected and bug-free
- **Nav Log browsing view still loads everything in memory** *(moved here from Phase 0.2.10)*:
  `allItems` (the `@Query` backing the normal day-windowed browsing view, not search — search itself
  already runs a proper `FetchDescriptor` predicate against the store) still fetches every
  non-template `PlanItem` regardless of `minLoadedDate`/`maxLoadedDate` — the day-window filtering
  happens in Swift on the full in-memory result, not via a narrower predicate. Not addressed yet
  since `@Query`'s predicate is fixed at initialization time; a real fix means restructuring to a
  dynamic predicate (e.g. a child view whose `init` takes the date range and constructs its own
  `@Query`, recreated when the window grows) or dropping `@Query` here in favor of manual
  `FetchDescriptor` calls like search now uses. Worth revisiting if item counts become large enough
  to matter in practice.

### Phase 1.0.2 — Beta Testing
- **First, complete the CloudKit initialization steps below** — TestFlight builds use the
  Production CloudKit environment, so skipping them means beta testers get sync failures.
- Get this in other people's hands for initial impressions, questions, bugs, and—do they find it
  useful?

#### CloudKit initialization
CloudKit needs its schema initialized once (the `iCloud.com.patmcg.DailyFlightPlan` container and
entitlement were set up in Phase 0.1.17). Steps:

1. Run a DEBUG build on a device signed into a real iCloud account — this creates the record
   types/fields in the Development environment of the CloudKit dashboard automatically, inferred
   from your SwiftData models.
2. Check CloudKit Console → your container → Schema, and confirm the `CD_PlanItem`,
   `CD_PlanCategory`, and `CD_Day` (or similar) record types appear under Development.
3. Before TestFlight or the App Store, use Console's Deploy Schema Changes to Production —
   Production schema doesn't auto-update from a release build.

---

## Future Plans

Platform expansion beyond iPhone and Mac — Siri integration for voice entry and on-device AI
awareness, home screen and lock screen widgets, Live Activity for the Dynamic Island, and an Apple
Watch companion app for wrist-based progress and completion.

### Other Device Support
- Foldable iPhone ("Duo") support moved to Phase 0.6.3
- Apple Watch, Widgets, and Siri are covered by the sections below

### Markdown Note Editing Aids
*(Follow-up to Phase 0.2.18.)* Consider controls in the note view's Edit mode that help write
Markdown without remembering the syntax. Today Edit is a plain monospaced text editor.
- A formatting bar above the keyboard (a keyboard accessory on iOS, a toolbar on Mac) with
  buttons for bold, italic, heading, link, bullet, numbered list, and checklist. Each wraps the
  selection or inserts its markers at the cursor.
- "Add link" helper: prefill the URL from the clipboard when it holds one, and wrap the selected
  text as the link title.
- Pressing Return inside a list or checklist continues it (`- ` or `- [ ] ` on the next line),
  and pressing it on an empty item ends the list. Tab and Shift-Tab to indent on iPad and Mac.
- Open questions: `TextEditor` gives no access to the selection on its own, so this likely needs
  `TextEditor`'s selection binding if available on the minimum OS, or a `UITextView` /
  `NSTextView` wrapper; whether to syntax-highlight the raw text (muted markers, styled
  headings and links) while editing; whether the View / Edit toggle should become a live
  preview on iPad and Mac, with raw text and rendered notes side by side.
- Related: add the formatting bar's insert logic as pure string functions next to
  `MarkdownNoteRenderer`, like `togglingChecklist`, so it is unit-testable.

### Siri & AI
- Support Siri for adding items and asking specific questions
- Opt into iOS AI support so Siri can know about my daily plan

### Widget + Live Activity
- Home screen widget: show today's next upcoming item or a compact progress ring + item count
- Lock screen widget: minimal glanceable version (next item, section, time)
- Live Activity (Dynamic Island + Lock Screen): show the current/next item during the day, update as
  items are completed
- Uses `WidgetKit` + `ActivityKit`; shares SwiftData read access via App Group container

### Apple Watch App
- Companion Watch app showing today's items in a scrollable list
- Complication showing progress ring or next item title
- Tap to complete items directly from the wrist
- Syncs via Watch Connectivity (`WCSession`) or shared CloudKit container (depends on iCloud sync
  status)
- Keep it read + complete only; add/edit stays on iPhone

### In-App Purchases POC

**Proof of concept only — nothing will be sold on the App Store.** Selling apps or in-app content
isn't permitted for this project (per the author's day job), so this is an exploration of how
monetization *would* work via StoreKit 2 — Pro Themes, Unlimited Categories, and Markdown Import as
individual unlocks, bundled as Daily Flight Plan Pro. An `EntitlementManager` service would gate
premium features across the app. Any prototype stays out of release builds.
- **Monetization model TBD** — likely a free tier with limits + optional unlock
- **Pricing model:** three individual unlocks at $0.99 each, bundled as "Daily Flight Plan Pro" at
  $2.49
- **Individual unlocks:**
  - **Pro Themes** ($0.99) — unlocks 8-Bit, Kerby, Flamingo, and any future themes;
    Standard/Cupertino always free
  - **Unlimited Categories** ($0.99) — free tier capped at 5 categories; this removes the cap
  - **Markdown Import** ($0.99) — Foundation Models text-to-plan import (paste any text → AI parses
    titles, sections, and schedules → review and commit); gate the Parse button behind this
    entitlement
- **Daily Flight Plan Pro bundle** ($2.49) — all three unlocks; $0.48 savings vs. buying separately
- **StoreKit 2** for purchase flow (`Product`, `Transaction`, `EntitlementManager` pattern)
- Gate category creation in `CategoriesEditViewModel`: count existing categories, show upsell sheet
  if at limit and no entitlement
- Gate theme picker in the theme menu: dim/lock unpurchased themes, show purchase prompt on tap
- Gate Markdown Import Parse button: show upsell sheet when tapped without entitlement
- `EntitlementManager` service (protocol + live StoreKit + mock) injected via `@Environment` — same
  pattern as `CalendarService` and `RemindersService`
- Restore purchases flow (required for App Store)
- **Note**: a "Comm AI Chat" unlock was originally planned here; dropped when the Comm tab itself
  was removed in Phase 0.2.2

### Custom Day Segments & Schedules
*(Moved here from Phase 0.3.7 on 2026-12-26.)*
Replaces Phase 0.5.1's "Day section boundaries" bullet. Today the six segments are a fixed
`DaySection` enum with hard-coded hours (Phase 0.2.13 nudges the Evening/Bedtime boundary).
Make segments user-defined data, and let different days use different arrangements. Needs a
design/ADR pass before code, because it changes the data model the whole app leans on. *(Scope
decided 2026-12-19: fully custom segments, not just movable boundaries.)*
- **Segments become data**: user-defined count, names and start times (each segment runs until
  the next one starts; the first starts at midnight). `DaySection` stops being an enum.
  Ship with the current six as the default arrangement. Segment identity needs a stable ID
  (UUID) so renaming or moving one doesn't orphan items; keep CloudKit constraints in mind
  (optional fields, no unique constraints, inverses on relationships).
  - **Store only each segment's start; derive the rest.** Today a boundary is written out in
    several places in `DaySection.swift` (`startMinutes`, `endMinutes` and two
    `timeRangeLabel` strings, as Phase 0.2.13 found), and nothing keeps them consistent. In
    the new model keep just the start time, derive a segment's end from the next segment's
    start (minus one minute, or midnight for the last), and generate `timeRangeLabel` from
    the two, so moving a boundary is a one-value edit.
- **Schedules (arrangements)**: a named set of segments. Define e.g. a **Weekday** and a
  **Weekend** schedule and assign each day of the week to one (a day-of-week → schedule map in
  Settings). "Basically any day of week" is covered by the map; no date-specific schedule
  assignments in v1 (the one-off per-day override below is the exception).
- **Override today (or any day)**: change a single day's segments without touching the schedule
  — pick a different schedule for that day, or edit that day's segment boundaries directly. Lives
  on the `Day` model (Phase 0.2.5, CloudKit-synced) as an optional override.
- **History must not shift**: editing a schedule must not re-home items on past days, or
  change past-day Flight Reports and Nav Log. *Decided:* snapshot the effective segments onto
  `Day` when a day starts (or is first edited); past days always read their own snapshot,
  never the live schedule. Resolving by "the schedule in effect at that date" is rejected: it
  would need full schedule version history to be safe.
  - *Closing the "never opened" gap:* a lazy snapshot alone would let a day that was never
    opened pick up a later schedule edit. So (1) **backfill on migration**: the first launch
    with this phase snapshots every existing day that has items, using the original six
    segments with the Phase 0.2.13 boundaries (the only arrangement that has ever existed),
    creating `Day` rows where none exist; and (2) **freeze before edit**: before any schedule
    edit is saved, snapshot every day up to and including today that has items but no
    snapshot yet, so the edit can only affect days that haven't started. Days with no items
    need no snapshot; they take the live schedule when first used.
- **Items and templates**: `PlanItem.daySection` becomes a reference to a segment ID, plus a
  fallback when the item's day uses a schedule that lacks that segment (e.g. an item in
  "Evening" on a weekend with no such segment → home segment by time if it has a deadline, else
  nearest segment or Open). Recurring templates (Maintenance) store a segment *name or slot*
  rather than a per-schedule ID, so one template can land correctly on weekday and weekend
  days — the main open design question.
- **Migration**: map existing enum values to the default segments; existing items, templates,
  Markdown import/export, and `ProposedItem` section mapping (AI outputs section names)
  all change. The import AI must be given the effective day's segment names.
- **UI**: a Settings screen to manage schedules and the day-of-week assignments; a "Segments…"
  override entry from the Cockpit (More menu or date heading). Cockpit, Maintenance, Nav Log,
  `timeRangeLabel`, drag-and-drop, and the Route line read segments from the effective schedule
  instead of `DaySection.allCases`.
- **Dependencies**: Phase 0.4.1 notifications use these boundaries; Phase 0.5.1's Settings
  hosts the UI. The Android port needs matching model and Room migration work (its own phase in
  `android/docs/android-port-plan.md`).
- Open questions: does Maintenance show one set of segments per schedule or the union? Is there
  a cap on segment count (layout, AI summaries per segment)? Do deleted segments move their items
  to the previous segment or to Open?

### Projects support
*(Moved here from Phase 0.3.5 on 2026-12-26.)*
- Spike / POC to determine if supporting the idea of projects would help to organize items into more
  purposeful groupings.
- Does this work with or replace categories? In theory, you could use a category as a project.
- So maybe categories instead of projects, but fuller/dedicated category management?
