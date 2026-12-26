//
//  NavLogViewMenu.swift
//  DailyFlightPlan
//
import SwiftUI

/// Nav Log toolbar menu of quick display toggles — which kinds of rows the log lists (Completed,
/// Upcoming, Canceled, Maintenance) plus the UPPERCASE text option. Like `CockpitViewMenu`, the
/// icon fills when anything differs from its default.
struct NavLogViewMenu: View {

    @AppStorage(AppStorageKeys.navLogShowCompleted.rawValue)
    private var showCompleted: Bool = true

    @AppStorage(AppStorageKeys.navLogShowUpcoming.rawValue)
    private var showUpcoming: Bool = true

    @AppStorage(AppStorageKeys.navLogShowCanceled.rawValue)
    private var showCanceled: Bool = true

    @AppStorage(AppStorageKeys.navLogShowRoutine.rawValue)
    private var showRoutine: Bool = true

    @AppStorage(AppStorageKeys.uppercaseText.rawValue)
    private var uppercaseText: Bool = true

    private var isNonDefault: Bool {
        !showCompleted || !showUpcoming || !showCanceled || !showRoutine || !uppercaseText
    }

    var body: some View {
        Menu {
            Toggle(isOn: $showCompleted) { Label("Completed", systemImage: "checkmark.square") }
            Toggle(isOn: $showUpcoming) { Label("Upcoming", systemImage: "square") }
            Toggle(isOn: $showCanceled) { Label("Canceled", systemImage: "xmark.square") }
            Toggle(isOn: $showRoutine) { Label("Maintenance", systemImage: "wrench") }

            Divider()

            Toggle(isOn: $uppercaseText) { Label("UPPERCASE", systemImage: "textformat") }
        } label: {
            Image(systemName: isNonDefault ? "eye.circle.fill" : "eye.circle")
                .foregroundStyle(isNonDefault ? Color.accentColor : Color.primary)
        }
        .accessibilityLabel("View Options")
    }
}
