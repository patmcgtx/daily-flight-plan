//
//  ItemFormRouter.swift
//  DailyFlightPlan
//
import SwiftUI

/// The single entry point call sites present for adding or editing an item. Picks which form
/// design to show from the `itemFormStyle` preference (switchable in Settings while prototyping).
struct ItemFormRouter: View {

    let mode: ItemFormMode

    @AppStorage(AppStorageKeys.itemFormStyle.rawValue)
    private var style: ItemFormStyle = .classic

    /// New one-off item
    init(date: Date, section: DaySection? = nil) {
        mode = .create(date: date, section: section)
    }

    /// Edit an existing item or routine
    init(item: PlanItem) {
        mode = .edit(item)
    }

    /// New routine (from the Routines view)
    init(templateWeekdays: Set<Locale.Weekday>, section: DaySection? = nil) {
        mode = .newRoutine(weekdays: templateWeekdays, section: section)
    }

    /// Edit an import draft; `onSave` gets the edited copy and nothing is stored
    init(draft: ImportDraft, onSave: @escaping (ImportDraft) -> Void) {
        mode = .draft(draft, onSave: onSave)
    }

    var body: some View {
        switch style {
        case .classic: classic
        case .boardingPass: ItemFormBoardingPass(mode: mode)
        case .register: ItemFormRegister(mode: mode)
        }
    }

    @ViewBuilder
    private var classic: some View {
        switch mode {
        case .create(let date, let section): ItemForm(date: date, section: section)
        case .edit(let item): ItemForm(item: item)
        case .newRoutine(let weekdays, let section):
            ItemForm(templateWeekdays: weekdays, section: section)
        case .draft(let draft, let onSave): ItemForm(draft: draft, onSave: onSave)
        }
    }
}
