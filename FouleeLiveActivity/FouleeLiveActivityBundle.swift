import AppIntents
import FouleeLiveActivityModel
import SwiftUI
import WidgetKit

@main
struct FouleeLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        SessionLiveActivity()
    }
}

/// The intents this extension's buttons name (#1317); the app runs them.
/// Here rather than beside the button: the snapshot tests compile the views,
/// not this file.
struct FouleeLiveActivityIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [OutingPauseIntentsPackage.self] }
}
