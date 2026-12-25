import Foundation
import Testing
import UIKit
@testable import Foulee

@Suite("App icon themes")
struct AppIconThemeTests {
    @Test("Encre is the icon the app ships with, the others are alternates")
    func names() {
        #expect(AppIconTheme.encre.alternateIconName == nil)
        #expect(AppIconTheme.allCases.compactMap(\.alternateIconName) == [
            "AppIcon-Ivoire", "AppIcon-Calanque", "AppIcon-Lavande", "AppIcon-Piste", "AppIcon-Soleil"
        ])
    }

    @Test("The theme is read back from the name iOS reports", arguments: AppIconTheme.allCases)
    func readBack(theme: AppIconTheme) {
        #expect(AppIconTheme(alternateIconName: theme.alternateIconName) == theme)
    }

    @Test("A name this version does not know reads as Encre")
    func unknownName() {
        #expect(AppIconTheme(alternateIconName: "AppIcon-Retired") == .encre)
    }

    @Test("Every theme has its preview in the asset catalogue", arguments: AppIconTheme.allCases)
    func preview(theme: AppIconTheme) {
        #expect(UIImage(named: theme.previewImage) != nil)
    }

    @Test("The bundle declares every alternate icon the settings offer")
    func declared() throws {
        let icons = try #require(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let alternates = try #require(icons["CFBundleAlternateIcons"] as? [String: Any])
        #expect(Set(alternates.keys) == Set(AppIconTheme.allCases.compactMap(\.alternateIconName)))
    }
}
