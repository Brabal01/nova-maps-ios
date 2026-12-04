import MapKit
import SwiftUI

/// A map feature selected during active navigation. The placeholder is shown immediately from the
/// annotation; richer MapKit metadata is filled in asynchronously without interrupting guidance.
@MainActor
struct NavigationPlaceCandidate: Identifiable, Equatable {
    let id: UUID
    var waypoint: RouteWaypoint
    var subtitle: String?
    var category: MKPointOfInterestCategory?
    var isResolved = false

    init(id: UUID = UUID(), waypoint: RouteWaypoint, subtitle: String?,
         category: MKPointOfInterestCategory?, isResolved: Bool = false) {
        self.id = id
        self.waypoint = waypoint
        self.subtitle = subtitle
        self.category = category
        self.isResolved = isResolved
    }
}

@MainActor
struct NavigationPlaceActionSheet: View {
    let candidate: NavigationPlaceCandidate
    let session: NavigationSession
    let units: DistanceUnits
    let locale: Locale
    @Environment(\.dismiss) private var dismiss
    @State private var additionalTime: TimeInterval?
    @State private var estimating = true
    @State private var confirmDestination = false

    private var bestIndex: Int {
        guard let point = candidate.waypoint.point else { return 0 }
        return session.bestInsertionIndex(for: point)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if let point = candidate.waypoint.point {
                        HStack(spacing: 12) {
                            Label(units.navigationDistance(meters: distanceTo(point), locale: locale),
                                  systemImage: "location")
                            if estimating {
                                Label("Calculating added time", systemImage: "clock")
                            } else if let additionalTime {
                                Label("About +\(duration(additionalTime))", systemImage: "clock.badge.plus")
                            } else {
                                Label("Added time unavailable", systemImage: "clock")
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    }
                    actions
                    Text("Your current route and live guidance stay active while you decide.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(NovaLayout.gutter)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Selected place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.height(390), .medium])
        .presentationBackgroundInteraction(.enabled(upThrough: .height(390)))
        .task(id: candidate.id) {
            estimating = true
            additionalTime = await session.estimateInsertionDelay(
                for: candidate.waypoint, before: bestIndex
            )
            estimating = false
        }
        .confirmationDialog("Set a new destination?", isPresented: $confirmDestination,
                            titleVisibility: .visible) {
            Button("Keep remaining stops") {
                if session.setDestinationQuick(candidate.waypoint) { dismiss() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Remaining required stops will be preserved where a valid route exists.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(candidate.waypoint.title)
                .font(.title3.weight(.bold))
                .accessibilityIdentifier("navigationPlaceTitle")
            if let subtitle = candidate.subtitle, !subtitle.isEmpty {
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            if let category = candidate.category {
                Label(categoryTitle(category), systemImage: categorySymbol(category))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(NovaPalette.accent)
            }
            if !candidate.isResolved {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("Loading place details").font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard(radius: 18)
    }

    private var actions: some View {
        VStack(spacing: 8) {
            Button {
                _ = session.addStopQuick(candidate.waypoint, before: 0)
                dismiss()
            } label: {
                actionLabel("Add as next stop", icon: "arrow.down.to.line.compact",
                            prominent: true)
            }
            .buttonStyle(.plain)
            .disabled(!session.canQuickEdit)
            .accessibilityIdentifier("navigationAddNextStop")

            Button {
                _ = session.addStopQuick(candidate.waypoint, before: bestIndex)
                dismiss()
            } label: {
                actionLabel("Insert at best position", icon: "arrow.triangle.branch",
                            prominent: false)
            }
            .buttonStyle(.plain)
            .disabled(!session.canQuickEdit)
            .accessibilityIdentifier("navigationInsertBestStop")

            Button {
                confirmDestination = true
            } label: {
                actionLabel("Set as new destination", icon: "mappin.and.ellipse",
                            prominent: false)
            }
            .buttonStyle(.plain)
            .disabled(!session.canQuickEdit)
            .accessibilityIdentifier("navigationSetNewDestination")

            if !session.canQuickEdit {
                Text("Stop editing is unavailable until the current route is active.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func actionLabel(_ title: LocalizedStringKey, icon: String,
                             prominent: Bool) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(prominent ? Color.white : NovaPalette.accent)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                prominent ? AnyShapeStyle(NovaPalette.accentGradient)
                    : AnyShapeStyle(NovaPalette.accent.opacity(0.12)),
                in: RoundedRectangle(cornerRadius: 15, style: .continuous)
            )
    }

    private func distanceTo(_ point: GeoPoint) -> Double {
        session.frame?.position.distance(to: point) ?? 0
    }

    private func duration(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        if minutes >= 60 {
            let hours = minutes / 60
            let remainder = minutes % 60
            return remainder == 0 ? "\(hours) h" : "\(hours) h \(remainder) min"
        }
        return "\(minutes) min"
    }

    private func categoryTitle(_ category: MKPointOfInterestCategory) -> LocalizedStringKey {
        switch category {
        case .restaurant: "Restaurant"
        case .cafe: "Café"
        case .gasStation: "Fuel station"
        case .evCharger: "EV charging"
        case .parking: "Parking"
        case .supermarket: "Supermarket"
        case .pharmacy: "Pharmacy"
        case .hotel: "Hotel"
        case .restroom: "Restroom"
        case .park: "Park"
        case .hospital: "Hospital"
        default: "Place"
        }
    }

    private func categorySymbol(_ category: MKPointOfInterestCategory) -> String {
        switch category {
        case .restaurant: "fork.knife"
        case .cafe: "cup.and.saucer.fill"
        case .gasStation: "fuelpump.fill"
        case .evCharger: "bolt.car.fill"
        case .parking: "parkingsign"
        case .supermarket: "cart.fill"
        case .pharmacy: "cross.case.fill"
        case .hotel: "bed.double.fill"
        case .restroom: "figure.dress.line.vertical.figure"
        case .park: "tree.fill"
        case .hospital: "cross.fill"
        default: "mappin"
        }
    }
}
