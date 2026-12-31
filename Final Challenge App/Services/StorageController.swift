import SwiftData
import SwiftUI
import Foundation

/// The only place that talks to SwiftData. ViewModels read and write through this.
@MainActor
final class StorageController {
    let container: ModelContainer
    let context: ModelContext
    /// Tells the user about a failed save. It receives the action that tries the save again.
    private let onSaveFailed: (_ tryAgain: @escaping () -> Void) -> Void

    /// `onSaveFailed` replaces the alert (tests that count failed saves).
    init(container: ModelContainer, onSaveFailed: ((_ tryAgain: @escaping () -> Void) -> Void)? = nil) {
        self.container = container
        self.context = container.mainContext
        self.onSaveFailed = onSaveFailed ?? { SaveFailedAlert.shared.show(tryAgain: $0) }
    }

    static func open(inMemory: Bool = false, url: URL? = nil) throws -> StorageController {
        StorageController(container: try makeContainer(inMemory: inMemory, url: url))
    }

    /// `url` stores the data in that file instead of the default one (tests that need a store on disk).
    static func makeContainer(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema([Setup.self, Equipment.self, ReferenceImage.self])
        let config = url.map { ModelConfiguration(schema: schema, url: $0) }
            ?? ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: [config])
    }

    func fetchAllSetups() -> [Setup] {
        // Setups in Recently Deleted are hidden everywhere else.
        let descriptor = FetchDescriptor<Setup>(
            predicate: #Predicate { $0.deletedDate == nil },
            sortBy: [SortDescriptor(\.setupName)]
        )
        do {
            return try context.fetch(descriptor)
        } catch {
            print("Failed to fetch setups: \(error)")
            return []
        }
    }

    func addSetup(_ setup: Setup) {
        context.insert(setup)
        save()
    }

    /// Deletes a setup for good, with its equipment and photos. They are taken off the setup first, so a view
    /// still holding it reads none of them (reading a deleted item's fields stops the app).
    func deleteSetup(_ setup: Setup) {
        let nodes = setup.nodes
        let images = setup.referenceImages
        setup.nodes = []
        setup.referenceImages = []
        nodes.forEach(context.delete)
        images.forEach(context.delete)
        context.delete(setup)
        save()
    }

    /// Hides a setup in Recently Deleted. Its data stays until `purgeExpiredSetups` removes it.
    /// Returns whether the change was saved.
    @discardableResult
    func moveToRecentlyDeleted(_ setup: Setup, at date: Date) -> Bool {
        setup.deletedDate = date
        return save()
    }

    /// Returns whether the change was saved.
    @discardableResult
    func recover(_ setup: Setup) -> Bool {
        setup.deletedDate = nil
        return save()
    }

    func fetchRecentlyDeleted() -> [Setup] {
        let descriptor = FetchDescriptor<Setup>(predicate: #Predicate { $0.deletedDate != nil })
        do {
            return try context.fetch(descriptor)
        } catch {
            print("Failed to fetch recently deleted setups: \(error)")
            return []
        }
    }

    /// Removes for good every setup past its last day. The delete rules also remove its equipment and photos.
    func purgeExpiredSetups(now: Date, calendar: Calendar = .current) {
        for setup in fetchRecentlyDeleted() {
            guard let deletedDate = setup.deletedDate,
                  RecentlyDeleted.isExpired(deletedOn: deletedDate, now: now, calendar: calendar) else { continue }
            context.delete(setup)
        }
        save()
    }

    func addEquipment(_ equipment: Equipment, to setup: Setup) {
        setup.nodes.append(equipment)
        save()
    }

    func deleteEquipment(_ equipment: Equipment) {
        context.delete(equipment)
        save()
    }

    func updateEquipment(_ equipment: Equipment) {
        save()
    }

    func addReferenceImage(_ image: ReferenceImage, to setup: Setup) {
        setup.referenceImages.append(image)
        save()
    }

    func deleteReferenceImage(_ image: ReferenceImage) {
        context.delete(image)
        save()
    }

    /// Saves when there are changes and tells the caller if it fails.
    func trySave() throws {
        if context.hasChanges {
            try context.save()
        }
    }

    /// Saves, and tells the user if it fails. Returns whether it worked.
    /// After a failure the changes stay in memory, so the next save tries them again.
    @discardableResult
    func save() -> Bool {
        do {
            try trySave()
            return true
        } catch {
            print("Failed to save context: \(error.localizedDescription)")
            onSaveFailed { self.save() }
            return false
        }
    }
}
