import Dependencies
import Foundation
import UIKit

/// The icons the app can wear on the Home Screen (#1663): the symbol on six
/// grounds, drawn by `tools/generate_app_icon.swift`, which lists the same
/// names. Encre is the icon the app ships with; the watch keeps it, watchOS
/// having no alternate icons.
nonisolated enum AppIconTheme: String, CaseIterable, Identifiable, Sendable {
    case encre = "Encre"
    case ivoire = "Ivoire"
    case calanque = "Calanque"
    case lavande = "Lavande"
    case piste = "Piste"
    case soleil = "Soleil"

    var id: String { rawValue }

    /// The icon set iOS switches to, `nil` for the one the app ships with.
    var alternateIconName: String? {
        self == .encre ? nil : "AppIcon-\(rawValue)"
    }

    /// The icon as an image, for the settings.
    var previewImage: String { "AppIconPreview\(rawValue)" }

    var label: String {
        switch self {
        case .encre: String(localized: "Encre")
        case .ivoire: String(localized: "Ivoire")
        case .calanque: String(localized: "Calanque")
        case .lavande: String(localized: "Lavande")
        case .piste: String(localized: "Piste")
        case .soleil: String(localized: "Soleil")
        }
    }

    /// The theme iOS reports under `alternateIconName`: Encre for none, and
    /// for a name this version no longer knows.
    init(alternateIconName: String?) {
        self = Self.allCases.first { $0.alternateIconName == alternateIconName } ?? .encre
    }
}

/// The Home Screen icon, as closures, so the settings are tested without
/// iOS's confirmation alert.
nonisolated struct AppIconClient: Sendable {
    var current: @MainActor @Sendable () -> AppIconTheme
    /// Whether iOS took the icon: it refuses on a device that has none to
    /// offer, and while the app is not in front.
    var choose: @MainActor @Sendable (AppIconTheme) async -> Bool
}

nonisolated extension AppIconClient: DependencyKey {
    static let liveValue = AppIconClient(
        current: { AppIconTheme(alternateIconName: UIApplication.shared.alternateIconName) },
        choose: { theme in
            guard UIApplication.shared.supportsAlternateIcons else { return false }
            return (try? await UIApplication.shared.setAlternateIconName(theme.alternateIconName)) != nil
        }
    )
    static let previewValue = AppIconClient(current: { .encre }, choose: { _ in true })
    static let testValue = previewValue
}

nonisolated extension DependencyValues {
    var appIcon: AppIconClient {
        get { self[AppIconClient.self] }
        set { self[AppIconClient.self] = newValue }
    }
}
