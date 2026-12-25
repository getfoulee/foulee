#!/usr/bin/env swift
// Generates everything drawn from the Foulée symbol (#1550): the app icon
// (1024x1024 PNG, no alpha) of the iOS and watchOS targets, and the vector
// images the iPhone app shows. Run from the repo root:
//
//   swift tools/generate_app_icon.swift
//
// Outputs:
//   Foulee/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png
//   FouleeWatch/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png
//   Foulee/Resources/Assets.xcassets/AppIcon-<Theme>.appiconset (the icons to choose from, #1663)
//   Foulee/Resources/Assets.xcassets/AppIconPreview<Theme>.imageset
//   Foulee/Resources/Assets.xcassets/FouleeMark.imageset
//   Foulee/Resources/Assets.xcassets/FouleeMarkOnInk.imageset
//
// The symbol is a running shoe over a wave, under a sun. Its outline lives
// here and nowhere else: the icon and the in-app images are the same three
// shapes with different fills.

import AppKit
import Foundation

// MARK: - The symbol

/// The three shapes, in the symbol's own coordinates: they span x 131...1114
/// and y 259...997.
enum Symbol {
    static let sun = #"<circle cx="592" cy="321" r="54" fill="{sun}"/>"#
    static let shoe = [
        #"<path d="M190 523 C173 471 262 402 392 288 C431 254 454 269 460 317 C475 428 566 485 662 421"#,
        "C695 399 716 409 739 444 L771 494 L680 541 A20.5 20.5 0 0 0 699 577 L792 529 L815 567 L733 609",
        "A20.5 20.5 0 0 0 752 645 L836 602 C898 702 968 766 1064 798 C1125 818 1120 849 1059 868",
        #"C966 898 821 891 714 802 C650 749 616 699 568 630 C480 503 331 441 190 523 Z" fill="{shoe}"/>"#
    ].joined(separator: " ")
    static let wave = [
        #"<path d="M553 678 C406 538 227 656 330 786 C444 930 688 961 895 934 C988 922 1085 890 1114 861"#,
        #"C1094 934 906 997 704 997 C408 997 131 888 131 696 C131 520 398 406 553 678 Z" fill="{wave}"/>"#
    ].joined(separator: " ")

    static func shapes(_ fills: Fills) -> String {
        (sun + shoe + wave)
            .replacingOccurrences(of: "{sun}", with: fills.sun)
            .replacingOccurrences(of: "{shoe}", with: fills.shoe)
            .replacingOccurrences(of: "{wave}", with: fills.wave)
    }
}

struct Fills {
    var sun: String
    var shoe: String
    var wave: String

    /// Soleil, Piste and Lilas as they read on Encre: the icon, the dark
    /// appearance and the onboarding's Encre card.
    static let onInk = Fills(sun: "#FFE67B", shoe: "#FF6036", wave: "#C5AFFF")
    /// The sun and the wave deepened to stand out on Ivoire.
    static let onIvory = Fills(sun: "#FFAD1F", shoe: "#FF6036", wave: "#805CCE")
}

/// An icon the user can choose (#1663): the symbol on a ground, in the
/// colours of the supplied collection. `AppIconTheme` in the app lists the
/// same names.
struct IconTheme {
    var name: String
    var ground: String
    var fills: Fills

    /// The first is the app's icon, and the watch's; the others are the
    /// iPhone's alternate icons.
    static let all = [
        IconTheme(name: "Encre", ground: "#241731", fills: .onInk),
        IconTheme(name: "Ivoire", ground: "#FFFCF6", fills: Fills(sun: "#FFAC14", shoe: "#F95229", wave: "#7759C4")),
        IconTheme(name: "Calanque", ground: "#0D3C4B", fills: Fills(sun: "#FFBB50", shoe: "#6AE0CD", wave: "#FCF9EB")),
        IconTheme(name: "Lavande", ground: "#C5AFFF", fills: Fills(sun: "#FFF4BD", shoe: "#241731", wave: "#7051B3")),
        IconTheme(name: "Piste", ground: "#FF6036", fills: Fills(sun: "#FFE67B", shoe: "#FBF7F0", wave: "#241731")),
        IconTheme(name: "Soleil", ground: "#FFE67B", fills: Fills(sun: "#F95630", shoe: "#241731", wave: "#F95630"))
    ]
}

/// The symbol centred on a full-bleed square: the system rounds the corners,
/// and the watch cuts a circle the symbol stays inside.
func iconSVG(_ theme: IconTheme) -> String {
    [
        #"<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1254 1254">"#,
        #"<rect width="1254" height="1254" fill="\#(theme.ground)"/>"#,
        #"<g transform="translate(5.016 -5.016)">\#(Symbol.shapes(theme.fills))</g></svg>"#,
        "\n"
    ].joined()
}

/// The symbol alone, cropped to its bounds, on a transparent background.
func markSVG(_ fills: Fills) -> String {
    [
        #"<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="746" viewBox="0 0 1000 746">"#,
        #"<g transform="translate(-122 -259)">\#(Symbol.shapes(fills))</g></svg>"#,
        "\n"
    ].joined()
}

// MARK: - Rendering

let canvasSize = 1024

/// The icon as an opaque PNG: App Store Connect refuses an alpha channel.
func iconPNG(_ theme: IconTheme) -> Data {
    guard let image = NSImage(data: Data(iconSVG(theme).utf8)) else {
        fatalError("The icon's SVG did not load")
    }
    guard
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
        let context = CGContext(
            data: nil,
            width: canvasSize,
            height: canvasSize,
            bitsPerComponent: 8,
            bytesPerRow: canvasSize * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )
    else {
        fatalError("CGContext creation failed")
    }
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    image.draw(in: NSRect(x: 0, y: 0, width: canvasSize, height: canvasSize))
    NSGraphicsContext.current = nil
    guard
        let rendered = context.makeImage(),
        let data = NSBitmapImageRep(cgImage: rendered).representation(using: .png, properties: [:])
    else {
        fatalError("PNG encoding failed")
    }
    return data
}

/// An image set of vector files: one for every appearance, or one for light
/// and one for dark.
func imageSetContents(light: String, dark: String?) throws -> Data {
    var images: [[String: Any]] = [["filename": light, "idiom": "universal"]]
    if let dark {
        images.append([
            "appearances": [["appearance": "luminosity", "value": "dark"]],
            "filename": dark,
            "idiom": "universal"
        ])
    }
    let contents: [String: Any] = [
        "images": images,
        "info": ["author": "xcode", "version": 1],
        "properties": ["preserves-vector-representation": true]
    ]
    return try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys]) + Data("\n".utf8)
}

/// An icon set of one 1024 px image, from which Xcode derives every size.
func iconSetContents(filename: String) throws -> Data {
    let contents: [String: Any] = [
        "images": [["filename": filename, "idiom": "universal", "platform": "ios", "size": "1024x1024"]],
        "info": ["author": "xcode", "version": 1]
    ]
    return try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys]) + Data("\n".utf8)
}

func write(_ data: Data, to relative: String) throws {
    let url = URL(fileURLWithPath: relative)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
    print("Wrote \(relative) (\(data.count) bytes)")
}

// MARK: - Outputs

let assets = "Foulee/Resources/Assets.xcassets"
for (index, theme) in IconTheme.all.enumerated() {
    let icon = iconPNG(theme)
    if index == 0 {
        try write(icon, to: "\(assets)/AppIcon.appiconset/AppIcon.png")
        try write(icon, to: "FouleeWatch/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
    } else {
        let name = "AppIcon-\(theme.name)"
        try write(icon, to: "\(assets)/\(name).appiconset/\(name).png")
        try write(iconSetContents(filename: "\(name).png"), to: "\(assets)/\(name).appiconset/Contents.json")
    }
    // What the settings draw: the icon as a vector, its corners rounded there.
    let preview = "AppIconPreview\(theme.name)"
    try write(Data(iconSVG(theme).utf8), to: "\(assets)/\(preview).imageset/\(preview).svg")
    try write(imageSetContents(light: "\(preview).svg", dark: nil), to: "\(assets)/\(preview).imageset/Contents.json")
}

try write(Data(markSVG(.onIvory).utf8), to: "\(assets)/FouleeMark.imageset/FouleeMark.svg")
try write(Data(markSVG(.onInk).utf8), to: "\(assets)/FouleeMark.imageset/FouleeMark-dark.svg")
try write(
    imageSetContents(light: "FouleeMark.svg", dark: "FouleeMark-dark.svg"),
    to: "\(assets)/FouleeMark.imageset/Contents.json"
)
try write(Data(markSVG(.onInk).utf8), to: "\(assets)/FouleeMarkOnInk.imageset/FouleeMarkOnInk.svg")
try write(
    imageSetContents(light: "FouleeMarkOnInk.svg", dark: nil),
    to: "\(assets)/FouleeMarkOnInk.imageset/Contents.json"
)
