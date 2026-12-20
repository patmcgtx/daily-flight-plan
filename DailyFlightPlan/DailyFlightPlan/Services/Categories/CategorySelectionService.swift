//
//  CategorySelectionService.swift
//  DailyFlightPlan
//
import Foundation

/// Determines how multiple selected categories are combined when filtering plan items.
enum CategoryFilterMode: String {
    /// Show items that match ANY of the selected categories (OR logic)
    case matchAny
    /// Show items that match ALL of the selected categories (AND logic)
    case matchAll
}

/// Which categories are selected for filtering plan items, and how multiple selections combine.
/// Injected via `@Environment(\.categorySelectionService)`; `UserDefaultsCategorySelectionService`
/// is the live implementation. Conformers are `@Observable` so views and view models that read
/// these properties through the protocol still update when the selection changes.
protocol CategorySelectionService: AnyObject {

    /// Names of the selected categories.
    var selectedNames: Set<String> { get }

    /// How multiple selected categories are combined.
    var filterMode: CategoryFilterMode { get set }

    var hasSelectedCategories: Bool { get }

    /// Whether the filter mode picker should be shown (only relevant when 2+ categories selected)
    var shouldShowFilterModePicker: Bool { get }

    func setFilterMode(_ mode: CategoryFilterMode)
    func isSelected(_ category: PlanCategory) -> Bool
    func toggle(_ category: PlanCategory)
    func clearAllSelections()

    /// Items matching the current selection, or `items` unchanged when nothing is selected.
    func filterItems(_ items: [PlanItem]) -> [PlanItem]
}
