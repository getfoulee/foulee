import Foundation
import ProjectDescription
import ProjectDescriptionHelpers

let deploymentTargets: DeploymentTargets = .iOS("26.0")

/// The tests read figures and dates the way a French device writes them —
/// « 4 218 », « 1,5 km », « 20:05 » — whatever the Mac or simulator running
/// them is set to (issue #586).
let frenchTests: TestActionOptions = .options(language: "fr", region: "FR")

// Main-actor isolation by default (issue #407, ADR 0006): code is on the main
// actor unless it says otherwise, so what leaves it is marked `nonisolated` or
// `@concurrent` where it is declared. Enabled target by target; a target
// without it keeps the Swift default (nonisolated).
let mainActorByDefault: SettingsDictionary = [
    "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
    "SWIFT_APPROACHABLE_CONCURRENCY": "YES"
]

// The kit's macOS build exists for its tests alone (issue #425): signed to run
// locally, so it needs no team, on CI or on a developer's Mac.
let kitMacSigning: SettingsDictionary = [
    "CODE_SIGN_IDENTITY[sdk=macosx*]": "-",
    "CODE_SIGN_STYLE[sdk=macosx*]": "Manual"
]

// Per-developer signing — read DEVELOPMENT_TEAM from Local.xcconfig if it
// exists (gitignored). On CI the file is absent and the build targets the
// simulator with no signing, so the default empty value is fine.
let manifestDirectory = (#filePath as NSString).deletingLastPathComponent
let localXcconfigPath = "\(manifestDirectory)/Local.xcconfig"
let hasLocalXcconfig = FileManager.default.fileExists(atPath: localXcconfigPath)

let configurations: [Configuration] = hasLocalXcconfig
    ? [
        .debug(name: "Debug", xcconfig: "Local.xcconfig"),
        .release(name: "Release", xcconfig: "Local.xcconfig")
    ]
    : [
        .debug(name: "Debug"),
        .release(name: "Release")
    ]

let project = Project(
    name: "Foulee",
    organizationName: "EnO33",
    options: .options(
        defaultKnownRegions: ["fr", "en"],
        developmentRegion: "fr"
    ),
    packages: [
        // 1.17 is the floor: it depends on swift-issue-reporting 2, whose
        // reading of Swift Testing's private layout matches Swift 6.4. Older
        // releases pull in xctest-dynamic-overlay, which crashed the test host
        // on Xcode 27 below 1.10.0 (issues #404, #414).
        .remote(
            url: "https://github.com/pointfreeco/swift-dependencies",
            requirement: .upToNextMajor(from: "1.17.0")
        ),
        // Garmin Connect IQ companion SDK — a binary xcframework, iOS-only.
        // Linked to the iPhone app target exclusively (issue #187).
        .remote(
            url: "https://github.com/garmin/connectiq-companion-app-sdk-ios",
            requirement: .upToNextMinor(from: "1.8.0")
        )
    ],
    settings: .settings(
        base: [
            // Language mode, not compiler version: Swift 6.4 (Xcode 27) compiles
            // in the Swift 6 mode, which has no minor versions.
            "SWIFT_VERSION": "6",
            "SWIFT_STRICT_CONCURRENCY": "complete",
            "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
            // Zero warnings, kept at zero (#1494): a new one fails the Debug
            // build that CI and tools/check_build.sh run, instead of hiding
            // among the old. Release is spared, so a newer Xcode's warnings
            // never block a release on the day.
            "SWIFT_TREAT_WARNINGS_AS_ERRORS[config=Debug]": "YES",
            // Version + build number shared by every target. The release CI
            // overrides these on the xcodebuild command line (version from the
            // git tag, build number from the commit count); locally they stay
            // at the values below. Targets reference them via $(…) in Info.plist.
            "MARKETING_VERSION": "0.1.0",
            "CURRENT_PROJECT_VERSION": "1",
            // String catalog: extract Text("…") into Localizable.xcstrings at
            // build-time and generate type-safe Swift symbols for each key.
            "SWIFT_EMIT_LOC_STRINGS": "YES",
            "STRING_CATALOG_GENERATE_SYMBOLS": "YES",
            "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES"
        ],
        configurations: configurations
    ),
    targets: [
        // The pure logic and the models every target shares (issue #425, ADR
        // 0007): one module, compiled once per platform, instead of the same
        // files listed in each target. macOS is there for the tests alone:
        // they run on the runner itself, with no simulator to boot.
        sharedFramework(
            name: "FouleeDomain",
            // Its name before #725: the identifier stays, as every shipped one does.
            bundleSuffix: "kit",
            onMac: true,
            // The text the kit writes itself — activity names, highlights —
            // read through `kitText` (issue #587).
            resources: ["FouleeDomain/Resources/**"],
            settings: kitMacSigning
        ),
        // The HealthKit and CoreMotion adapters the apps and extensions share
        // (issues #725, #726): the kit stays free of both (ADR 0007), this
        // module holds what reads and writes them the same way on each device.
        sharedFramework(
            name: "FouleeHealth",
            bundleSuffix: "health",
            dependencies: [
                .target(name: "FouleeDomain"),
                .sdk(name: "HealthKit", type: .framework),
                .sdk(name: "CoreMotion", type: .framework)
            ]
        ),
        // The colours, type, icons and palettes every screen draws with (#725):
        // the phone, its widgets and the watch read one table, so a figure
        // cannot change colour between the wrist and the home screen.
        sharedFramework(
            name: "FouleeDesignSystem",
            bundleSuffix: "designsystem",
            dependencies: [.target(name: "FouleeDomain")]
        ),
        // The App Intents the app and its widget extension both run (#724):
        // declared once, registered by each through `FouleeIntentsPackage`.
        sharedFramework(
            name: "FouleeIntents",
            bundleSuffix: "intents",
            onWatch: false,
            dependencies: [.target(name: "FouleeDomain"), .target(name: "FouleeHealth")]
        ),
        // The Live Activity's attributes, read by the app that starts it and the
        // extension that draws it (#818). ActivityKit, which the kit does not
        // import: neither the Mac nor the watch has it. No HealthKit either.
        sharedFramework(
            name: "FouleeLiveActivityModel",
            bundleSuffix: "liveactivitymodel",
            onWatch: false,
            dependencies: [.target(name: "FouleeDomain")]
        ),
        .target(
            name: "FouleeDomainTests",
            destinations: [.mac],
            product: .unitTests,
            bundleId: "\(bundleIdBase).kit.tests",
            deploymentTargets: .macOS("15.0"),
            // The instant the phone's suite runs at, shared (#1493).
            sources: ["FouleeDomainTests/**", "FouleeTests/ReferenceNoon.swift"],
            // Recorded outings the detection is replayed against (#727), and
            // one document per format two builds exchange or one keeps for
            // good, in a folder of its own so the traces' sweep skips them.
            resources: ["FouleeDomainTests/Traces/**", .folderReference(path: "FouleeDomainTests/References")],
            dependencies: [
                .target(name: "FouleeDomain")
            ],
            settings: .settings(base: kitMacSigning.merging([
                // No host app embeds the framework on macOS: the bundle finds
                // it next to itself, in the build products directory.
                "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@loader_path/../../.."]
            ]) { $1 })
        ),
        .target(
            name: "Foulee",
            destinations: [.iPhone],
            product: .app,
            bundleId: bundleIdBase,
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: fouleeAppInfoPlist),
            sources: ["Foulee/**"],
            resources: [
                .glob(pattern: "Foulee/Resources/**", excluding: ["Foulee/Resources/Foulee.entitlements"])
            ],
            entitlements: .file(path: "Foulee/Resources/Foulee.entitlements"),
            dependencies: [
                .target(name: "FouleeDomain"),
                .target(name: "FouleeDesignSystem"),
                .target(name: "FouleeHealth"),
                .target(name: "FouleeIntents"),
                .target(name: "FouleeLiveActivityModel"),
                .package(product: "Dependencies"),
                // iPhone app only — the widget and watch targets must never
                // link the Connect IQ framework (iOS-only binary, and the
                // BLE session belongs to the app process).
                .package(product: "ConnectIQ"),
                .target(name: "FouleeLiveActivity"),
                .target(name: "FouleeWidget"),
                // Embeds the watchOS companion app into the iOS app so it
                // ships in the same App Store submission.
                .target(name: "FouleeWatch")
            ],
            settings: .settings(base: mainActorByDefault.merging([
                // The Connect IQ framework ships Objective-C categories; without
                // -ObjC the linker drops them and the SDK crashes at runtime on
                // unrecognised selectors (SDK guide, "Add required linker flags").
                "OTHER_LDFLAGS": ["$(inherited)", "-ObjC"],
                "ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS": "YES" // the icons Réglages offers (#1663)
            ]) { $1 })
        ),
        .target(
            name: "FouleeWidget",
            destinations: [.iPhone],
            product: .appExtension,
            bundleId: "\(bundleIdBase).widget",
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: phoneWidgetExtensionInfoPlist(displayName: "Foulée")),
            sources: [
                "FouleeWidget/**",
                // Declared in each process rather than in FouleeIntents: Siri's
                // training of its phrases needs its `AppEnum` in the app (#724).
                "Foulee/Shared/StartOutingIntent.swift"
            ],
            resources: [
                .glob(
                    pattern: "FouleeWidget/Resources/**",
                    excluding: ["FouleeWidget/Resources/FouleeWidget.entitlements"]
                ),
                embeddedFontsGlob
            ],
            entitlements: .file(path: "FouleeWidget/Resources/FouleeWidget.entitlements"),
            dependencies: [
                .target(name: "FouleeDomain"),
                .target(name: "FouleeDesignSystem"),
                .target(name: "FouleeHealth"),
                .target(name: "FouleeIntents")
            ],
            settings: .settings(base: mainActorByDefault)
        ),
        .target(
            name: "FouleeLiveActivity",
            destinations: [.iPhone],
            product: .appExtension,
            bundleId: "\(bundleIdBase).liveactivity",
            deploymentTargets: deploymentTargets,
            // Surfaced by Réglages and by Stockage/Batterie next to the app.
            // "Séance" names any session, indoors too (#1297); "Marche" named
            // an activity the user may not do (#222).
            infoPlist: .extendingDefault(with: phoneWidgetExtensionInfoPlist(displayName: "Foulée Séance")),
            sources: [
                "FouleeLiveActivity/**"
            ],
            resources: [
                .glob(
                    pattern: "FouleeLiveActivity/Resources/**",
                    excluding: ["FouleeLiveActivity/Resources/FouleeLiveActivity.entitlements"]
                ),
                embeddedFontsGlob
            ],
            entitlements: .file(path: "FouleeLiveActivity/Resources/FouleeLiveActivity.entitlements"),
            dependencies: [
                .target(name: "FouleeDomain"),
                .target(name: "FouleeDesignSystem"),
                .target(name: "FouleeLiveActivityModel")
            ],
            settings: .settings(base: mainActorByDefault)
        ),
        .target(
            name: "FouleeWatch",
            destinations: [.appleWatch],
            product: .app,
            bundleId: "\(bundleIdBase).watchkitapp",
            deploymentTargets: .watchOS("26.0"),
            infoPlist: .extendingDefault(with: fouleeWatchInfoPlist),
            sources: [
                "FouleeWatch/**"
            ],
            resources: [
                .glob(
                    pattern: "FouleeWatch/Resources/**",
                    excluding: ["FouleeWatch/Resources/FouleeWatch.entitlements"]
                )
            ],
            entitlements: .file(path: "FouleeWatch/Resources/FouleeWatch.entitlements"),
            dependencies: [
                .target(name: "FouleeDomain"),
                .target(name: "FouleeDesignSystem"),
                .target(name: "FouleeHealth"),
                .target(name: "FouleeWatchWidget"),
                .package(product: "Dependencies")
            ],
            settings: .settings(base: mainActorByDefault)
        ),
        .target(
            name: "FouleeWatchWidget",
            destinations: [.appleWatch],
            product: .appExtension,
            bundleId: "\(bundleIdBase).watchkitapp.widget",
            deploymentTargets: .watchOS("26.0"),
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "Foulée",
                "CFBundleShortVersionString": "$(MARKETING_VERSION)",
                "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
                "NSExtension": [
                    "NSExtensionPointIdentifier": "com.apple.widgetkit-extension"
                ]
            ]),
            // With the intents its Controls run, declared in each process (#1327).
            sources: ["FouleeWatchWidget/**", "FouleeWatch/Shared/**"],
            resources: [
                .glob(
                    pattern: "FouleeWatchWidget/Resources/**",
                    excluding: ["FouleeWatchWidget/Resources/FouleeWatchWidget.entitlements"]
                )
            ],
            entitlements: .file(path: "FouleeWatchWidget/Resources/FouleeWatchWidget.entitlements"),
            dependencies: [
                .target(name: "FouleeDomain"),
                .target(name: "FouleeDesignSystem"),
                .target(name: "FouleeHealth")
            ],
            settings: .settings(base: mainActorByDefault)
        ),
        .target(
            name: "FouleeTests",
            destinations: [.iPhone],
            product: .unitTests,
            bundleId: "\(bundleIdBase).tests",
            deploymentTargets: deploymentTargets,
            sources: ["FouleeTests/**"],
            dependencies: [
                .target(name: "Foulee")
            ],
            settings: .settings(base: mainActorByDefault)
        ),
        snapshotTests(settings: mainActorByDefault),
        // App Store capture target (issue #235). A UI test bundle, not a unit
        // one: it drives the shipped app from another process, launches it with
        // `-FouleeScreenshotMode` and photographs each screen. Deliberately
        // absent from the `Foulee` scheme's test action — CI's "Test (iOS)"
        // step must keep running the unit suite only, not boot a simulator to
        // take pictures on every pull request.
        .target(
            name: "FouleeScreenshots",
            destinations: [.iPhone],
            product: .uiTests,
            bundleId: "\(bundleIdBase).screenshots",
            deploymentTargets: deploymentTargets,
            sources: ["FouleeScreenshots/**"],
            dependencies: [
                .target(name: "Foulee")
            ]
        ),
        // Xcode's accessibility audit on the main screens (issue #602). A UI
        // test bundle like `FouleeScreenshots`, whose capture mode and
        // plumbing it reuses so every screen shows the same seeded day; its
        // own scheme and CI job, so the unit suite stays fast.
        .target(
            name: "FouleeAccessibilityAudit",
            destinations: [.iPhone],
            product: .uiTests,
            bundleId: "\(bundleIdBase).accessibilityaudit",
            deploymentTargets: deploymentTargets,
            sources: [
                "FouleeAccessibilityAudit/**",
                "FouleeScreenshots/ScreenshotCapture.swift"
            ],
            resources: ["FouleeAccessibilityAudit/AccessibilityAuditBaseline.json"],
            dependencies: [
                .target(name: "Foulee")
            ]
        ),
        // The cold launch time of the iPhone app (issue #613). A UI test
        // bundle on the capture mode, like `FouleeAccessibilityAudit`, with
        // its own scheme and CI job: it launches the app seven times.
        .target(
            name: "FouleeLaunchTime",
            destinations: [.iPhone],
            product: .uiTests,
            bundleId: "\(bundleIdBase).launchtime",
            deploymentTargets: deploymentTargets,
            sources: [
                "FouleeLaunchTime/**",
                "FouleeScreenshots/ScreenshotCapture.swift"
            ],
            dependencies: [
                .target(name: "Foulee")
            ]
        ),
        // A walk through the iPhone app on the iPhone Duo's inner screen
        // (issue #665): main screens, then an outing started and ended; the
        // onboarding and the Bilan shared (#737). A UI
        // test bundle on the capture mode, like `FouleeLaunchTime`, with its
        // own scheme and CI job.
        .target(
            name: "FouleeSmoke",
            destinations: [.iPhone],
            product: .uiTests,
            bundleId: "\(bundleIdBase).smoke",
            deploymentTargets: deploymentTargets,
            sources: [
                "FouleeSmoke/**",
                "FouleeScreenshots/ScreenshotCapture.swift"
            ],
            dependencies: [
                .target(name: "Foulee")
            ]
        ),
        // The watch half of the capture set (issue #239). Same shape as
        // `FouleeScreenshots`, and absent from the `FouleeWatch` scheme's test
        // action for the same reason: CI's "Test (watchOS)" step runs the unit
        // suite, it does not boot a watch to take pictures on every pull
        // request.
        .target(
            name: "FouleeWatchScreenshots",
            destinations: [.appleWatch],
            product: .uiTests,
            bundleId: "\(bundleIdBase).watchkitapp.screenshots",
            deploymentTargets: .watchOS("26.0"),
            sources: ["FouleeWatchScreenshots/**"],
            dependencies: [
                .target(name: "FouleeWatch")
            ]
        ),
        .target(
            name: "FouleeWatchTests",
            destinations: [.appleWatch],
            product: .unitTests,
            bundleId: "\(bundleIdBase).watchkitapp.tests",
            deploymentTargets: .watchOS("26.0"),
            sources: [
                "FouleeWatchTests/**",
                // The SwiftUI tree walker the phone suite uses (issue #221).
                // Shared rather than copied: the watch's own start flow is now
                // a routed view too (issue #224), and two divergent probes
                // would be two things to keep true.
                "FouleeTests/ViewTreeProbe.swift",
                // Its assumptions about SwiftUI's internals, checked on the
                // watch's SDK too (#1604).
                "FouleeTests/ViewTreeProbeTests.swift",
                // The one wait the two suites share (#1493).
                "FouleeTests/WaitUntil.swift",
                // The picture checks of the phone's suite (#728).
                "FouleeSnapshotTests/Snapshot.swift"
            ],
            dependencies: [
                .target(name: "FouleeWatch")
            ],
            settings: .settings(base: mainActorByDefault)
        )
    ],
    schemes: [
        // The kit's tests, on macOS (issue #425): no simulator, seconds.
        .scheme(
            name: "FouleeDomain",
            shared: true,
            buildAction: .buildAction(targets: ["FouleeDomain"]),
            testAction: .targets(["FouleeDomainTests"], options: frenchTests)
        ),
        .scheme(
            name: "Foulee",
            shared: true,
            buildAction: .buildAction(targets: ["Foulee"]),
            testAction: .targets(["FouleeTests", "FouleeSnapshotTests"], options: frenchTests),
            runAction: .runAction(executable: "Foulee")
        ),
        .scheme(
            name: "FouleeScreenshots",
            shared: true,
            buildAction: .buildAction(targets: ["Foulee", "FouleeScreenshots"]),
            testAction: .targets(["FouleeScreenshots"]),
            runAction: .runAction(executable: "Foulee")
        ),
        .scheme(
            name: "FouleeAccessibilityAudit",
            shared: true,
            buildAction: .buildAction(targets: ["Foulee", "FouleeAccessibilityAudit"]),
            testAction: .targets(["FouleeAccessibilityAudit"])
        ),
        .scheme(
            name: "FouleeLaunchTime",
            shared: true,
            buildAction: .buildAction(targets: ["Foulee", "FouleeLaunchTime"]),
            testAction: .targets(["FouleeLaunchTime"])
        ),
        .scheme(
            name: "FouleeSmoke",
            shared: true,
            buildAction: .buildAction(targets: ["Foulee", "FouleeSmoke"]),
            testAction: .targets(["FouleeSmoke"])
        ),
        .scheme(
            name: "FouleeWatch",
            shared: true,
            buildAction: .buildAction(targets: ["FouleeWatch"]),
            testAction: .targets(["FouleeWatchTests"], options: frenchTests),
            runAction: .runAction(executable: "FouleeWatch")
        ),
        .scheme(
            name: "FouleeWatchScreenshots",
            shared: true,
            buildAction: .buildAction(targets: ["FouleeWatch", "FouleeWatchScreenshots"]),
            testAction: .targets(["FouleeWatchScreenshots"]),
            runAction: .runAction(executable: "FouleeWatch")
        )
    ]
)
