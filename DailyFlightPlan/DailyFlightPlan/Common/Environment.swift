//
//  Environment.swift
//  DailyFlightPlan
//
import SwiftUI

extension EnvironmentValues {

    // MARK: Service dependency injection
    //
    // Services are injected via InjectLiveServicesModifier (or InjectMockServicesModifier in
    // DEBUG). Views that use a service should declare it as an optional @Environment property;
    // the service will be nil only in previews that don't call injectMockServices().

    @Entry var categorySelectionService: CategorySelectionService? = nil
    @Entry var calendarService: CalendarService? = nil
    @Entry var remindersService: RemindersService? = nil

    // MARK: Actions

    /// Invoke to open the edit form for the given item. Set by DayView via .environment(\.editItem, ...).
    @Entry var editItem: ((PlanItem) -> Void)? = nil

    /// Invoke to import a Reminders item as a new PlanItem on the currently viewed day.
    @Entry var importReminderItem: ((ReminderItem) -> Void)? = nil

    /// Invoke after a routine template is added or has its schedule edited, so DayView can
    /// dedupe/materialize today's instances without needing a live `@Query` over all templates
    /// (expensive to keep subscribed — see the performance sprint notes in known-bugs.md).
    @Entry var recurringTemplatesChanged: (() -> Void)? = nil

    // MARK: Default settings

    @Entry var dfpTheme: DFPTheme = .cupertino
}

extension View {
    func injectLiveServices() -> some View {
        self.modifier(InjectLiveServicesModifier())
    }
}

/// Injects all live services into the environment. Add new services here as phases are completed.
struct InjectLiveServicesModifier: ViewModifier {
    @State private var categoryService = UserDefaultsCategorySelectionService()

    func body(content: Content) -> some View {
        content
            .environment(\.categorySelectionService, categoryService)
            .environment(\.calendarService, EventKitCalendarService())
            .environment(\.remindersService, EventKitRemindersService())
    }
}

#if DEBUG

struct InjectMockServicesModifier: ViewModifier {
    @State private var categoryService = UserDefaultsCategorySelectionService()

    func body(content: Content) -> some View {
        content
            .environment(\.categorySelectionService, categoryService)
            .environment(\.calendarService, MockCalendarService())
            .environment(\.remindersService, MockRemindersService())
    }
}

extension View {
    func injectMockServices() -> some View {
        self.modifier(InjectMockServicesModifier())
    }
}

#endif
