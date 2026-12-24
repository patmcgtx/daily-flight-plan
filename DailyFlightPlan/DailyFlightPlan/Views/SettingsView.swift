//
//  SettingsView.swift
//  DailyFlightPlan
//
import SwiftUI

struct SettingsView: View {

    @Environment(\.dismiss) private var dismiss

    let onDeleteItems: () -> Void
    let onDeleteCategories: () -> Void
    let onSeedData: () -> Void
    let onDeduplicate: () -> Void

    @AppStorage(AppStorageKeys.itemFormStyle.rawValue)
    private var itemFormStyle: ItemFormStyle = .classic

    @AppStorage(AppStorageKeys.maintenanceStyle.rawValue)
    private var maintenanceStyle: MaintenanceStyle = .paper

    @State private var showDeleteItemsAlert = false
    @State private var showDeleteCategoriesAlert = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Item Form Style", selection: $itemFormStyle) {
                        ForEach(ItemFormStyle.allCases) { style in
                            Text(style.localizedName).tag(style)
                        }
                    }
                    Picker("Maintenance Style", selection: $maintenanceStyle) {
                        ForEach(MaintenanceStyle.allCases) { style in
                            Text(style.localizedName).tag(style)
                        }
                    }
                } header: {
                    Text("Prototype")
                } footer: {
                    Text("Which designs the add/edit item form and the Maintenance tab use while they are being compared.")
                }
                Section {
                    Button("Seed Sample Data") {
                        onSeedData()
                        dismiss()
                    }
                    Button("De-duplicate Items") {
                        onDeduplicate()
                        dismiss()
                    }
                    Button("Delete All Items", role: .destructive) {
                        showDeleteItemsAlert = true
                    }
                    Button("Delete All Contexts", role: .destructive) {
                        showDeleteCategoriesAlert = true
                    }
                } header: {
                    Text("Developer")
                } footer: {
                    Text("Seed adds sample data only when none exists. Deletions sync to all devices via iCloud.")
                }
            }
            .navigationTitle("Settings")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Delete All Items?", isPresented: $showDeleteItemsAlert) {
                Button("Delete All", role: .destructive) {
                    onDeleteItems()
                    dismiss()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("All items and routines will be permanently deleted from every device.")
            }
            .alert("Delete All Contexts?", isPresented: $showDeleteCategoriesAlert) {
                Button("Delete All", role: .destructive) {
                    onDeleteCategories()
                    dismiss()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("All contexts will be permanently deleted from every device.")
            }
        }
        #if os(macOS)
        .frame(minWidth: 360, minHeight: 260)
        #endif
    }
}

#Preview {
    SettingsView(onDeleteItems: {}, onDeleteCategories: {}, onSeedData: {}, onDeduplicate: {})
}
