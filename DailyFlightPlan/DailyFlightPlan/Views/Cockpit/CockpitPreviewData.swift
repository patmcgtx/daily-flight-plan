//
//  CockpitPreviewData.swift
//  DailyFlightPlan
//
// Sample data for the Cockpit views' previews. Items aren't inserted into a store, so each
// preview builds its own.
#if DEBUG
import SwiftUI

enum CockpitPreviewData {

    /// A spread of today's items: untimed, timed, flagged, recurring, completed and canceled.
    static func items() -> [PlanItem] {
        let cal = Calendar.current
        func at(_ hour: Int) -> Date {
            cal.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
        }
        // A routine's day instance, linked to its template, as the app generates them.
        func routine(_ title: String, _ section: DaySection, status: ItemStatus = .pending) -> PlanItem {
            let template = PlanItem(
                title: title, daySection: section,
                recurringWeekdays: [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday],
                isTemplate: true
            )
            let instance = PlanItem(title: title, daySection: section, status: status)
            instance.template = template
            return instance
        }
        return [
            routine("Slow breathing", .firstThing, status: .completed),
            PlanItem(title: "Plan the day", isFlagged: true, daySection: .morning),
            PlanItem(title: "Stand-up notes", notes: "Blockers first", deadline: at(9), daySection: .morning),
            routine("Stretch", .morning),
            PlanItem(title: "Call the dentist", deadline: at(14), daySection: .afternoon),
            PlanItem(title: "Water the plants", daySection: .evening, status: .canceled),
            routine("Read", .bedtime),
            PlanItem(title: "Pick up parcel"),
        ]
    }

    static var event: CalendarEvent {
        let start = Calendar.current.date(bySettingHour: 15, minute: 0, second: 0, of: .now) ?? .now
        return CalendarEvent(
            id: "preview-event", title: "Team sync", startDate: start,
            endDate: start.addingTimeInterval(1800), calendarTitle: "Work", calendarColor: .blue
        )
    }

    static var allDayEvent: CalendarEvent {
        CalendarEvent(
            id: "preview-all-day", title: "Conference", startDate: .now, endDate: .now,
            calendarTitle: "Work", calendarColor: .purple, isAllDay: true
        )
    }

    static var reminder: ReminderItem {
        ReminderItem(
            id: "preview-reminder", title: "Renew passport", notes: nil, dueDate: nil,
            listTitle: "Reminders", listColor: .orange, isCompleted: false
        )
    }
}

/// A page-colored, padded canvas so previews look like they do on the Cockpit page.
struct CockpitPreviewCanvas<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 16) { content }
                .padding(16)
        }
        .background(CockpitStyle.background)
    }
}
#endif
