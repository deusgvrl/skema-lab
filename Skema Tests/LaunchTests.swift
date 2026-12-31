import Foundation
import Testing
@testable import Skema_Photo

@Suite("The app starts when the stored setups can't be opened (SKE-16)")
@MainActor
struct LaunchTests {
    private let damagedBytes = Data(repeating: 0x5A, count: 8192)

    private func damagedStore() throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: "LaunchTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "default.store")
        try damagedBytes.write(to: url)
        return url
    }

    @Test("A damaged database shows the error screen and stays on the iPhone")
    func damagedDatabaseShowsErrorScreen() throws {
        let url = try damagedStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let viewModel = LaunchViewModel { try StorageController.open(url: url) }
        viewModel.tryAgain()

        guard case .failed = viewModel.state else {
            Issue.record("The error screen should show.")
            return
        }
        #expect(try Data(contentsOf: url) == damagedBytes, "The file should not change.")
    }

    @Test("Try Again opens the setups once the database can be read")
    func tryAgainOpensRepairedDatabase() throws {
        let url = try damagedStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let viewModel = LaunchViewModel { try StorageController.open(url: url) }
        try FileManager.default.removeItem(at: url)

        viewModel.tryAgain()

        guard case .ready(let storage) = viewModel.state else {
            Issue.record("Setups should show.")
            return
        }
        #expect(storage.fetchAllSetups().isEmpty)
    }
}
