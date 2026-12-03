import Foundation
import Testing
@testable import FouleeDomain

/// Every file Foulée writes is encrypted at rest until the first unlock, and
/// stays readable to the background work that runs while the phone is locked
/// (#714).
@Suite("File protection")
struct FileProtectionTests {
    @Test("Files are written atomically, encrypted until the first unlock")
    func writingOptions() {
        #expect(FileProtection.writingOptions.contains(.atomic))
        #expect(FileProtection.writingOptions.contains(.completeFileProtectionUntilFirstUserAuthentication))
        // Not `.completeFileProtection`: a locked phone could not write
        // a delivery, and the widgets could not read.
        #expect(!FileProtection.writingOptions.contains(.completeFileProtection))
    }

    @Test("A file moved in takes the same class as a written one")
    func attributeClass() {
        #expect(FileProtection.type == .completeUntilFirstUserAuthentication)
    }
}
