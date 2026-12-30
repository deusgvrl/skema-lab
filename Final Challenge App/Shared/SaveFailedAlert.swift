import UIKit

/// The alert for changes that could not be saved.
/// It has its own window, so it shows above any sheet or full-screen cover and never blocks one from opening.
@MainActor
final class SaveFailedAlert {
    static let shared = SaveFailedAlert()

    private var window: UIWindow?
    var isShowing: Bool { window != nil }

    /// One action can fail to save several times, so a second call does nothing while the alert shows.
    func show(tryAgain: @escaping () -> Void) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard window == nil,
              let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        else { return }

        let alert = UIAlertController(
            title: "Couldn’t Save Changes",
            message: "Your latest changes will be lost if you close the app. Try again.",
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in self.close() })
        let tryAgainAction = UIAlertAction(title: "Try Again", style: .default) { _ in
            self.close()
            tryAgain()
        }
        alert.addAction(tryAgainAction)
        alert.preferredAction = tryAgainAction

        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        window.rootViewController?.present(alert, animated: true)
        self.window = window
    }

    func close() {
        window?.isHidden = true
        window = nil
    }
}
