import SwiftUI

struct TransitRoutePreferencesView: View {
    @Binding var preferences: TransitRoutePreferences
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section {
                ForEach(TransitModeFilter.allCases, id: \.self) { mode in
                    Toggle(isOn: includes(mode)) {
                        Label(mode.vehicle.title, systemImage: mode.vehicle.symbol)
                    }
                }
            } header: {
                Text("Transport modes")
            } footer: {
                Text("Leave every mode off to search all modes available from the provider.")
            }

            Section {
                Picker("Maximum transfers", selection: $preferences.maximumTransfers) {
                    Text("Any").tag(nil as Int?)
                    Text("Direct").tag(0 as Int?)
                    Text("1").tag(1 as Int?)
                    Text("2").tag(2 as Int?)
                }
                Picker("Walk to or from transit", selection: $preferences.accessMinutes) {
                    Text("Provider default").tag(nil as Int?)
                    ForEach([5, 10, 15], id: \.self) { minutes in
                        Text("Up to \(minutes) min").tag(minutes as Int?)
                    }
                }
            } footer: {
                Text("The walking limit applies to the first and last walk of the journey.")
            }

            Section {
                Toggle("Wheelchair access reported", isOn: $preferences.wheelchairAccess)
            } footer: {
                Text("Uses the provider’s wheelchair walking profile and shows only vehicle legs with reported wheelchair access.")
            }
        }
        .navigationTitle("Transit filters")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Reset") { preferences = .init() }
                    .disabled(!preferences.isFiltered)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }

    private func includes(_ mode: TransitModeFilter) -> Binding<Bool> {
        Binding(get: { preferences.modes.contains(mode) }, set: { enabled in
            if enabled { preferences.modes.insert(mode) } else { preferences.modes.remove(mode) }
        })
    }
}
