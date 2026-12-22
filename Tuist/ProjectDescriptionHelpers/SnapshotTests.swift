import ProjectDescription

/// Pictures of the widgets and the Live Activity checked against committed
/// references (#728). The extensions cannot host tests, so their views are
/// compiled in here, without their `@main` bundles and their `#Preview`s; no
/// host app either, nothing of it is drawn. Run by the `Foulee` scheme, so by
/// CI's existing « Test (iOS) » step.
/// DM Sans comes along as a resource, which `Snapshot` registers: the
/// extensions declare it in their Info.plist, a test bundle cannot (#1421).
public func snapshotTests(settings: SettingsDictionary) -> Target {
    .target(
        name: "FouleeSnapshotTests",
        destinations: [.iPhone],
        product: .unitTests,
        bundleId: "\(bundleIdBase).snapshottests",
        deploymentTargets: .iOS("26.0"),
        sources: [
            "FouleeSnapshotTests/**",
            .glob("FouleeWidget/**", excluding: ["FouleeWidget/FouleeWidgetBundle.swift"]),
            "Foulee/Shared/StartOutingIntent.swift",
            .glob("FouleeLiveActivity/**", excluding: [
                "FouleeLiveActivity/FouleeLiveActivityBundle.swift",
                "FouleeLiveActivity/SessionLiveActivityPreviews.swift"
            ])
        ],
        resources: [embeddedFontsGlob],
        dependencies: [
            .target(name: "FouleeDomain"),
            .target(name: "FouleeDesignSystem"),
            .target(name: "FouleeHealth"),
            .target(name: "FouleeIntents"),
            .target(name: "FouleeLiveActivityModel")
        ],
        settings: .settings(base: settings)
    )
}
