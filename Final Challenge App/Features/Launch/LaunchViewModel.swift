import Observation

@Observable
final class LaunchViewModel {
    enum State {
        case ready(StorageController)
        case failed
    }

    private(set) var state: State
    @ObservationIgnored private let open: @MainActor () throws -> StorageController

    init(open: @escaping @MainActor () throws -> StorageController = { try StorageController.open() }) {
        self.open = open
        state = Self.result(of: open)
    }

    func tryAgain() {
        state = Self.result(of: open)
    }

    private static func result(of open: @MainActor () throws -> StorageController) -> State {
        do {
            return .ready(try open())
        } catch {
            print("Failed to open the stored setups: \(error)")
            return .failed
        }
    }
}
