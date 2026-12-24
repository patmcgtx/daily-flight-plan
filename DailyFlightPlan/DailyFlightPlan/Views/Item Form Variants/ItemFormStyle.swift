//
//  ItemFormStyle.swift
//  DailyFlightPlan
//
import SwiftUI

/// The item form designs available. `classic` is the original `ItemForm`.
enum ItemFormStyle: String, CaseIterable, Identifiable {

    case classic
    case boardingPass
    case register

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .classic: "Classic (current)"
        case .boardingPass: "Boarding Pass"
        case .register: "Register (Figma)"
        }
    }
}
