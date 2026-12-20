//
//  ItemFormStyle.swift
//  DailyFlightPlan
//
import SwiftUI

/// The item form designs being prototyped. `classic` is the original `ItemForm`.
enum ItemFormStyle: String, CaseIterable, Identifiable {

    case classic
    case clipboard
    case boardingPass
    case sentence

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .classic: "Classic (current)"
        case .clipboard: "A · Clipboard"
        case .boardingPass: "B · Boarding Pass"
        case .sentence: "C · Sentence"
        }
    }
}
