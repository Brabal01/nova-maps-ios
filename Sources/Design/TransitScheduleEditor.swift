import SwiftUI

struct TransitScheduleEditor: View {
    private enum Choice: String, CaseIterable {
        case now, depart, arrive

        var title: LocalizedStringKey {
            switch self {
            case .now: "Leave now"
            case .depart: "Depart at"
            case .arrive: "Arrive by"
            }
        }
    }

    let onApply: (RouteSchedule) -> Void
    private let minimumDate: Date
    @State private var choice: Choice
    @State private var date: Date
    @Environment(\.timeZone) private var timeZone
    @Environment(\.dismiss) private var dismiss

    init(schedule: RouteSchedule, onApply: @escaping (RouteSchedule) -> Void) {
        let now = Date()
        let earliest = now.addingTimeInterval(60)
        minimumDate = earliest
        self.onApply = onApply
        _choice = State(initialValue: schedule.date == nil ? .now : schedule.isArriveBy ? .arrive : .depart)
        _date = State(initialValue: max(earliest, schedule.date ?? now.addingTimeInterval(30 * 60)))
    }

    var body: some View {
        Form {
            Picker("Connection time", selection: $choice) {
                ForEach(Choice.allCases, id: \.self) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.inline)
            .accessibilityIdentifier("transitScheduleChoice")

            if choice != .now {
                Section {
                    DatePicker("Date and time", selection: $date, in: minimumDate...,
                               displayedComponents: [.date, .hourAndMinute])
                        .accessibilityIdentifier("transitScheduleDate")
                } footer: {
                    Text("Times use \(timeZone.identifier).")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(NovaPalette.canvas)
        .navigationTitle("Connection time")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Apply time") {
                    switch choice {
                    case .now: onApply(.now)
                    case .depart: onApply(.depart(date))
                    case .arrive: onApply(.arrive(date))
                    }
                    dismiss()
                }
                .accessibilityIdentifier("applyTransitSchedule")
            }
        }
    }
}
