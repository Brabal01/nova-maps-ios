import SwiftUI

struct TransitRoutePreferencesView: View {
    @Binding var preferences: TransitRoutePreferences
    @Environment(\.dismiss) private var dismiss
    @State private var draft = TransitRoutePreferences()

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
                Picker("Maximum transfers", selection: $draft.maximumTransfers) {
                    Text("Any").tag(nil as Int?)
                    Text("Direct").tag(0 as Int?)
                    Text("1").tag(1 as Int?)
                    Text("2").tag(2 as Int?)
                }
                Picker("Walk to or from transit", selection: $draft.accessMinutes) {
                    Text("Provider default").tag(nil as Int?)
                    ForEach([5, 10, 15], id: \.self) { minutes in
                        Text("Up to \(minutes) min").tag(minutes as Int?)
                    }
                }
            } footer: {
                Text("The walking limit applies to the first and last walk of the journey.")
            }

            Section {
                Toggle("Wheelchair access reported", isOn: $draft.wheelchairAccess)
            } footer: {
                Text("Uses the provider’s wheelchair walking profile and shows only vehicle legs with reported wheelchair access.")
            }
        }
        .onAppear { draft = preferences }
        .navigationTitle("Transit filters")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", role: .cancel) { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Apply") {
                    preferences = draft
                    dismiss()
                }
            }
        }
    }

    private func includes(_ mode: TransitModeFilter) -> Binding<Bool> {
        Binding(get: { draft.modes.contains(mode) }, set: { enabled in
            if enabled { draft.modes.insert(mode) } else { draft.modes.remove(mode) }
        })
    }
}
