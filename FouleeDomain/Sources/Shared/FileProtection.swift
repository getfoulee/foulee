import Foundation

/// The Data Protection class of every file Foulée writes (#714): encrypted at
/// rest until the first unlock after a restart, then readable while the device
/// is locked, which background deliveries, MetricKit and WatchConnectivity
/// need. Every app and extension also declares it as their default class
/// (`com.apple.developer.default-data-protection`), which covers the
/// `UserDefaults` stores; the files below say it themselves.
nonisolated public enum FileProtection {
    public static let type = FileProtectionType.completeUntilFirstUserAuthentication

    /// How a file is written: atomically, with the class above.
    public static let writingOptions: Data.WritingOptions = [.atomic, .completeFileProtectionUntilFirstUserAuthentication]

    /// Gives `url`, a file another process wrote, the class above: a moved
    /// file keeps the one it was created with.
    public static func apply(to url: URL, manager: FileManager = .default) throws {
        try manager.setAttributes([.protectionKey: type], ofItemAtPath: url.path(percentEncoded: false))
    }
}
