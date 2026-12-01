import SwiftUI

@main
struct NovaMapsApp: App {
    @State private var settings = MapSettings()

    var body: some Scene {
        WindowGroup {
            AppearanceHost(settings: settings, content: ExplorerView(settings: settings))
        }
    }
}

private struct AppearanceHost<Content: View>: View {
    let settings: MapSettings
    let content: Content

    var body: some View {
        TimelineView(.everyMinute) { context in
            content.preferredColorScheme(settings.appearance.colorScheme(at: context.date))
        }
    }
}
