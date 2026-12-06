import Combine
import SwiftUI
import UIKit

@main
struct NovaMapsApp: App {
    @State private var settings: MapSettings

    init() {
        #if DEBUG
        // The UI-test runner reuses the simulator app container. Reset the standard domain before
        // MapSettings is constructed so a layer/consent/selection from a previous test cannot leak.
        if ProcessInfo.processInfo.arguments.contains("--nova-uitest-reset"),
           let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
            for suite in [
                "cz.novamaps.ios.ui-fixtures",
                "cz.novamaps.ios.ui-layer-fixtures",
                "cz.novamaps.ios.ui-recovery-fixtures"
            ] {
                UserDefaults.standard.removePersistentDomain(forName: suite)
            }
        }
        #endif
        _settings = State(initialValue: MapSettings())
        CrashBreadcrumbs.beginSession()
    }

    var body: some Scene {
        WindowGroup {
            AppearanceHost(settings: settings, content: ExplorerView(settings: settings))
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.willTerminateNotification)) { _ in
                    CrashBreadcrumbs.mark("app.terminate")
                }
        }
    }
}

private struct AppearanceHost<Content: View>: View {
    let settings: MapSettings
    let content: Content

    var body: some View {
        // Avoid full-tree once-per-minute TimelineView invalidations unless scheduled night mode is active.
        if settings.appearance == .scheduled {
            TimelineView(.everyMinute) { context in
                content.preferredColorScheme(settings.appearance.colorScheme(at: context.date))
            }
        } else {
            content.preferredColorScheme(settings.appearance.colorScheme(at: Date()))
        }
    }
}
