import SwiftUI
import WidgetKit

/// The widget has to ship inside an app. This one only explains how to add it;
/// it never needs to be running.
@main
struct SalahApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(alignment: .leading, spacing: 12) {
                Text("Salah Widget").font(.title2.bold())
                Text("Right-click the desktop, choose Edit Widgets, and search for “Masjid Al-Falah”. Once the widget is added you can quit this app. It does not need to stay open.")
                    .fixedSize(horizontal: false, vertical: true)
                Button("Refresh widget now") { WidgetCenter.shared.reloadAllTimelines() }
            }
            .padding(24)
            .frame(width: 380)
        }
        .windowResizability(.contentSize)
    }
}
