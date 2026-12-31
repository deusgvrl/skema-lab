import SwiftUI
import Playgrounds

struct ContentView: View {
    let launch: LaunchViewModel

    var body: some View {
        switch launch.state {
        case .ready(let storageController):
            SetupsView(storageController: storageController)
                .task {
                    // Setups past their 30 days are removed on the first launch after their last day.
                    storageController.purgeExpiredSetups(now: Date())
                }
        case .failed:
            StorageFailedView { launch.tryAgain() }
        }
    }
}

#Preview {
    ContentView(launch: LaunchViewModel { try StorageController.open(inMemory: true) })
}

#Playground {
    _ = 1 + 2
}
