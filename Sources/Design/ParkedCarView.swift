import SwiftUI

@MainActor
struct ParkedCarView: View {
    let store: ParkedCarStore
    let currentPoint: () -> GeoPoint?
    let onWalk: (RouteWaypoint) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var notes = ""
    @State private var floor = ""
    @State private var confirmation = false

    var body: some View {
        NavigationStack {
            Form {
                if let location = store.location {
                    Section("Saved position") {
                        LabeledContent("Place", value: location.title)
                        LabeledContent("Coordinates", value: location.point.copyText)
                        LabeledContent("Saved", value: location.savedAt.formatted(date: .abbreviated,
                                                                               time: .shortened))
                    }
                    Section {
                        Button {
                            onWalk(RouteWaypoint.coordinate(location.point, title: location.title))
                            dismiss()
                        } label: {
                            Label("Walk to parked car", systemImage: "figure.walk")
                        }
                        .buttonStyle(NovaPrimaryActionStyle())
                    }
                    Section("Details") {
                        TextField("Floor or section", text: $floor)
                        TextField("Parking note", text: $notes, axis: .vertical)
                            .lineLimit(2...5)
                        Button("Save details") {
                            store.update(notes: notes, floor: floor)
                        }
                    }
                    Section {
                        Button("Update to current position", systemImage: "location.fill") {
                            guard let point = currentPoint() else { return }
                            store.save(point: point, notes: notes, floor: floor)
                        }
                        .disabled(currentPoint() == nil)
                        Button("Remove parked car", systemImage: "trash", role: .destructive) {
                            confirmation = true
                        }
                    }
                } else {
                    Section {
                        Text("No parked car is saved.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("Save current position", systemImage: "parkingsign.circle.fill") {
                            guard let point = currentPoint() else { return }
                            store.save(point: point, notes: notes, floor: floor)
                        }
                        .disabled(currentPoint() == nil)
                        .accessibilityIdentifier("saveParkedCar")
                    } footer: {
                        Text("Nova Maps does not automatically detect parking or run background location tracking. Save the position explicitly when you park.")
                        if currentPoint() == nil { Text("Waiting for a reliable GPS fix.") }
                    }
                }
            }
            .navigationTitle("Parked car")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                notes = store.location?.notes ?? ""
                floor = store.location?.floor ?? ""
            }
            .confirmationDialog("Remove the parked-car location?", isPresented: $confirmation) {
                Button("Remove parked car", role: .destructive) {
                    store.remove()
                    notes = ""
                    floor = ""
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}
