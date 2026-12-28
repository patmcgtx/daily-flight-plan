//
//  ItemFormViewModel.swift
//  DailyFlightPlan
//
import SwiftUI
import SwiftData

@Observable @MainActor final class ItemFormViewModel {

    var title: String
    var notes: String
    var isFlagged: Bool
    var date: Date
    var daySection: DaySection?
    var hasDeadline: Bool
    var deadline: Date
    var recurringWeekdays: [Locale.Weekday]
    var selectedCategories: [PlanCategory]

    private let editingItem: PlanItem?
    private let isNewRoutine: Bool

    /// Set when editing an import draft: saving hands the edited draft back instead of touching
    /// the store, so an import edit isn't committed until the import itself is.
    private let draft: ImportDraft?
    private let onDraftSave: ((ImportDraft) -> Void)?

    /// True when editing an import draft rather than a stored item.
    var isDraft: Bool { draft != nil }

    var isValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// True when editing a per-day instance (not a template or one-off item).
    var isEditingInstance: Bool { editingItem?.template != nil }

    /// True when editing a recurring template.
    var isEditingTemplate: Bool { editingItem?.isTemplate == true }

    /// True when creating or editing a routine (recurring template). Only routines expose the
    /// weekday schedule; one-off items and per-day instances never do.
    var isRoutine: Bool { isNewRoutine || isEditingTemplate }

    /// Whether the form should offer a date picker (one-offs only: templates repeat on weekdays
    /// and instances inherit their date).
    var showsDate: Bool { !isRoutine && !isEditingInstance }

    /// Title for the form's header or navigation bar.
    var formTitle: String {
        if isDraft { return "Edit Item" }
        if editingItem == nil { return isNewRoutine ? "New Routine" : "New Item" }
        return isEditingTemplate ? "Edit Routine" : "Edit Item"
    }

    /// True when saving would demote a template to a one-off item (all weekdays cleared).
    var willDemoteTemplate: Bool { editingItem?.isTemplate == true && recurringWeekdays.isEmpty }

    init(date: Date, section: DaySection? = nil) {
        editingItem = nil
        isNewRoutine = false
        draft = nil
        onDraftSave = nil
        title = ""
        notes = ""
        isFlagged = false
        self.date = Calendar.current.startOfDay(for: date)
        daySection = section
        hasDeadline = false
        deadline = date
        recurringWeekdays = []
        selectedCategories = []
    }

    init(templateWeekdays: Set<Locale.Weekday>, section: DaySection? = nil) {
        editingItem = nil
        isNewRoutine = true
        draft = nil
        onDraftSave = nil
        title = ""
        notes = ""
        isFlagged = false
        self.date = Calendar.current.startOfDay(for: .now)
        daySection = section
        hasDeadline = false
        deadline = .now
        recurringWeekdays = Array(templateWeekdays)
        selectedCategories = []
    }

    init(item: PlanItem) {
        editingItem = item
        isNewRoutine = false
        draft = nil
        onDraftSave = nil
        title = item.title
        notes = item.notes
        isFlagged = item.isFlagged
        date = item.date
        daySection = item.daySection
        hasDeadline = item.deadline != nil
        deadline = item.deadline ?? item.date
        // Instances inherit their schedule from the template; show nothing in the picker.
        recurringWeekdays = item.isTemplate ? item.recurringWeekdays : []
        selectedCategories = item.categories ?? []
    }

    /// Edit an import draft in the normal form. `onSave` receives the edited copy.
    init(draft: ImportDraft, onSave: @escaping (ImportDraft) -> Void) {
        editingItem = nil
        isNewRoutine = false
        self.draft = draft
        onDraftSave = onSave
        title = draft.title
        notes = draft.notes
        isFlagged = draft.isFlagged
        date = draft.date
        daySection = draft.section
        hasDeadline = draft.deadline != nil
        deadline = draft.deadline ?? draft.date
        recurringWeekdays = []
        selectedCategories = draft.categories
    }

    // MARK: Context selection

    func isSelected(_ category: PlanCategory) -> Bool {
        selectedCategories.contains { $0.persistentModelID == category.persistentModelID }
    }

    func toggle(_ category: PlanCategory) {
        if isSelected(category) {
            selectedCategories.removeAll { $0.persistentModelID == category.persistentModelID }
        } else {
            selectedCategories.append(category)
        }
    }

    func toggle(_ weekday: Locale.Weekday) {
        if recurringWeekdays.contains(weekday) {
            recurringWeekdays.removeAll { $0 == weekday }
        } else {
            recurringWeekdays.append(weekday)
        }
    }

    func save(in context: ModelContext) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
        guard !trimmedTitle.isEmpty else { return }

        let cal = Calendar.current
        let day = cal.startOfDay(for: date)
        let alignedDeadline: Date? = {
            guard hasDeadline else { return nil }
            let hour = cal.component(.hour, from: deadline)
            let minute = cal.component(.minute, from: deadline)
            return cal.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }()

        if var edited = draft, let onDraftSave {
            edited.title = trimmedTitle
            edited.notes = notes
            edited.isFlagged = isFlagged
            edited.date = day
            edited.deadline = alignedDeadline
            edited.section = hasDeadline ? nil : daySection
            edited.categories = selectedCategories
            onDraftSave(edited)
            return
        }

        if let item = editingItem {
            item.title = trimmedTitle
            item.notes = notes
            item.isFlagged = isFlagged
            item.deadline = alignedDeadline
            item.daySection = hasDeadline ? nil : daySection
            item.categories = selectedCategories
            // Only templates and one-off items own their date and recurring schedule.
            if !isEditingInstance {
                item.date = day
                item.recurringWeekdays = recurringWeekdays
                let becomingNonTemplate = item.isTemplate && recurringWeekdays.isEmpty
                if becomingNonTemplate {
                    // Sever back-references so instances become standalone historical records.
                    for instance in item.instances ?? [] {
                        instance.template = nil
                    }
                }
                item.isTemplate = !recurringWeekdays.isEmpty
            }
        } else {
            let isRecurring = !recurringWeekdays.isEmpty
            let newItem = PlanItem(
                title: trimmedTitle,
                notes: notes,
                isFlagged: isFlagged,
                date: day,
                deadline: alignedDeadline,
                daySection: hasDeadline ? nil : daySection,
                recurringWeekdays: recurringWeekdays,
                isTemplate: isRecurring
            )
            newItem.categories = selectedCategories
            context.insert(newItem)
            // If this new item is a template, `ItemForm` calls `\.recurringTemplatesChanged`
            // after this save returns, which materializes today's instance for it.
        }

        try? context.save()
    }
}
