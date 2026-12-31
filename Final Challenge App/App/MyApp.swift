import SwiftUI
import TipKit

@main struct MyApp: App {

    @State private var launch = LaunchViewModel()

    init() {
        try? Tips.configure([
            .displayFrequency(.immediate),
            .datastoreLocation(.applicationDefault)
        ])
    }

    var body: some Scene {
        WindowGroup {
            ContentView(launch: launch)
        }
    }
}
