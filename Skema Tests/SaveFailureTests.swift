import Testing
import SwiftData
import SQLite3
import Foundation
@testable import Skema_Photo

@Suite("A failed save is not shown as a success (SKE-1)")
@MainActor
struct SaveFailureTests {

    /// A real store on disk that can refuse every save and still be read. SwiftData writes each save to the
    /// ATRANSACTION table too, so without that table SwiftData itself throws.
    /// It holds one saved setup, "Shoe shoot".
    @MainActor
    private final class BreakableStore {
        private let folder: URL
        let storage: StorageController
        let setup = Setup(setupName: "Shoe shoot")

        init(deletedDate: Date? = nil, onSaveFailed: ((_ tryAgain: @escaping () -> Void) -> Void)? = nil) throws {
            folder = FileManager.default.temporaryDirectory
                .appendingPathComponent("SaveFailureTests-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            storage = StorageController(
                url: folder.appendingPathComponent("store.sqlite"), onSaveFailed: onSaveFailed)
            setup.firstSavedDate = Date(timeIntervalSince1970: 0)
            setup.deletedDate = deletedDate
            storage.context.insert(setup)
            try storage.trySave()
        }

        deinit {
            try? FileManager.default.removeItem(at: folder)
        }

        func breakSaving() throws {
            try run("ALTER TABLE ATRANSACTION RENAME TO ATRANSACTION_AWAY")
        }

        func repairSaving() throws {
            try run("ALTER TABLE ATRANSACTION_AWAY RENAME TO ATRANSACTION")
        }

        /// Reads from a fresh context, so it only sees what was really saved to the store.
        func savedSetup() throws -> Setup? {
            try ModelContext(storage.container).fetch(FetchDescriptor<Setup>()).first
        }

        private func run(_ sql: String) throws {
            var database: OpaquePointer?
            defer { sqlite3_close(database) }
            try #require(sqlite3_open(folder.appendingPathComponent("store.sqlite").path, &database) == SQLITE_OK)
            try #require(sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK)
        }
    }

    @Test("Case 1: a recover that is not saved does not show \"Setup recovered\"")
    func failedRecoverShowsNoSuccess() throws {
        // Arrange
        let store = try BreakableStore(deletedDate: Date(timeIntervalSince1970: 0), onSaveFailed: { _ in })
        let viewModel = RecentlyDeletedViewModel(storageController: store.storage)
        try store.breakSaving()

        // Act
        viewModel.recover(store.setup)

        // Assert
        #expect(throws: (any Error).self, "The store must really refuse the save.") { try store.storage.trySave() }
        #expect(viewModel.lastRecovered == nil, "Nothing was saved, so there is no success to show.")
    }

    @Test("Case 2: a delete that is not saved does not show the deleted message")
    func failedDeleteShowsNoSuccess() throws {
        // Arrange
        let store = try BreakableStore(onSaveFailed: { _ in })
        let viewModel = SetupsViewModel(storageController: store.storage)
        viewModel.deleteTapped(store.setup)
        try store.breakSaving()

        // Act
        viewModel.confirmDelete()

        // Assert
        #expect(throws: (any Error).self, "The store must really refuse the save.") { try store.storage.trySave() }
        #expect(viewModel.lastDeleted == nil, "Nothing was saved, so there is no success to show.")
    }

    /// Every way to change a setup through StorageController. Add new ones here.
    enum Change: CaseIterable {
        case addSetup, deleteSetup, moveToRecentlyDeleted, recover, purge
        case addEquipment, updateEquipment, deleteEquipment, addReferenceImage, deleteReferenceImage, save

        @MainActor
        func make(to setup: Setup, in storage: StorageController) {
            switch self {
            case .addSetup: storage.addSetup(Setup(setupName: "New Setup"))
            case .deleteSetup: storage.deleteSetup(setup)
            case .moveToRecentlyDeleted: storage.moveToRecentlyDeleted(setup, at: Date())
            case .recover: storage.recover(setup)
            case .purge:
                setup.deletedDate = .distantPast
                storage.purgeExpiredSetups(now: Date())
            case .addEquipment: storage.addEquipment(Equipment(category: .light, name: "Key light"), to: setup)
            case .updateEquipment: storage.updateEquipment(Equipment(category: .light, name: "Key light"))
            case .addReferenceImage: storage.addReferenceImage(ReferenceImage(imageData: Data([1])), to: setup)
            case .deleteEquipment:
                let equipment = Equipment(category: .light, name: "Key light")
                storage.context.insert(equipment)
                storage.deleteEquipment(equipment)
            case .deleteReferenceImage:
                let image = ReferenceImage(imageData: Data([1]))
                storage.context.insert(image)
                storage.deleteReferenceImage(image)
            case .save: storage.save()
            }
        }
    }

    @Test("Case 3: every change that is not saved tells the user", arguments: Change.allCases)
    func everyFailedChangeIsReported(change: Change) throws {
        // Arrange
        var reports = 0
        let store = try BreakableStore(onSaveFailed: { _ in reports += 1 })
        // An unsaved edit, so there is always something to save.
        store.setup.notes = "My notes"
        try store.breakSaving()

        // Act
        change.make(to: store.setup, in: store.storage)

        // Assert
        #expect(reports == 1, "The user should hear about the failed save once.")
    }

    @Test("Case 4: with no other setting, a failed save shows the alert")
    func failedSaveShowsTheAlert() throws {
        // Arrange
        let store = try BreakableStore()
        defer { SaveFailedAlert.shared.close() }
        store.setup.notes = "My notes"
        try store.breakSaving()
        #expect(!SaveFailedAlert.shared.isShowing)

        // Act
        store.storage.save()

        // Assert
        #expect(SaveFailedAlert.shared.isShowing)
    }

    @Test("Case 5: Try Again saves the changes that failed")
    func tryAgainSaves() throws {
        // Arrange
        var tryAgain: (() -> Void)?
        let store = try BreakableStore(onSaveFailed: { tryAgain = $0 })
        store.setup.notes = "My notes"
        try store.breakSaving()
        #expect(!store.storage.save())
        try store.repairSaving()

        // Act
        let action = try #require(tryAgain)
        action()

        // Assert
        #expect(try store.savedSetup()?.notes == "My notes", "The changes should be in the store.")
    }
}
