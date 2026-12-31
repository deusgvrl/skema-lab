import Foundation
@testable import Skema_Photo

extension StorageController {
    convenience init(inMemory: Bool = false, url: URL? = nil,
                     onSaveFailed: ((_ tryAgain: @escaping () -> Void) -> Void)? = nil) {
        do {
            self.init(container: try Self.makeContainer(inMemory: inMemory, url: url), onSaveFailed: onSaveFailed)
        } catch {
            fatalError("The test store did not open: \(error)")
        }
    }
}
