#!/usr/bin/env swift
// Writes the colour sets in App/Assets.xcassets from the token tables in docs/DESIGN.md §2.1 and §2.4.
// Run from the repository root: swift scripts/generate-color-assets.swift
import Foundation

struct Variants { var light: String; var dark: String; var lightHC: String; var darkHC: String }

let colors: [String: Variants] = {
    var c: [String: Variants] = [
        "LevelBeginner": .init(light: "2B9A47", dark: "3DD164", lightHC: "16702F", darkHC: "6FE38D"),
        "LevelIntermediate": .init(light: "2470DA", dark: "4C9BFF", lightHC: "0A52B8", darkHC: "8CC0FF"),
        "LevelAdvanced": .init(light: "C25E00", dark: "FF9F2E", lightHC: "8F4300", darkHC: "FFBF70"),
        "LevelExpert": .init(light: "8A4FD8", dark: "B48AFF", lightHC: "6328B5", darkHC: "D0B0FF"),
        // Fills behind white text: ≥4.5:1 with white; dark variants also ≥3:1 against #1E1E1E.
        "LevelBeginnerFill": .init(light: "16702F", dark: "1A7934", lightHC: "16702F", darkHC: "1A7934"),
        "LevelIntermediateFill": .init(light: "0A52B8", dark: "1C66CB", lightHC: "0A52B8", darkHC: "1C66CB"),
        "LevelAdvancedFill": .init(light: "8F4300", dark: "A35408", lightHC: "8F4300", darkHC: "A35408"),
        "LevelExpertFill": .init(light: "6328B5", dark: "7F4ACF", lightHC: "6328B5", darkHC: "7F4ACF"),
        "TerminalBackground": .init(light: "FFFFFF", dark: "1E1E1E", lightHC: "FFFFFF", darkHC: "1E1E1E"),
        "TerminalForeground": .init(light: "1D1D1F", dark: "E5E5E7", lightHC: "000000", darkHC: "FFFFFF"),
    ]
    let light = ["1D1D1F", "C4302B", "2B8A3E", "8F6100", "1F5FBF", "8E3FB5", "0F7585", "6E6E73",
                 "8E8E93", "D63B35", "2E9446", "A06C00", "2C6FD6", "9C4CC4", "12808F", "AEAEB2"]
    let dark = ["48484A", "FF6B61", "5BD07A", "E8C15A", "5CA8FF", "D08CFF", "4FD1DB", "D1D1D6",
                "8E8E93", "FF8A80", "7EE29A", "F5D77E", "85BEFF", "E0AEFF", "7EE3EA", "FFFFFF"]
    let lightHC = ["1D1D1F", "A72925", "1F652D", "785100", "1C56AE", "7E38A1", "0D6270", "58585C",
                   "58585B", "A32D28", "1F6530", "785100", "2257A7", "7B3C9B", "0E616D", "AEAEB2"]
    let darkHC = ["48484A", "FF847C", "5BD07A", "E8C15A", "64ACFF", "D08CFF", "4FD1DB", "D1D1D6",
                  "A8A8AC", "FF8A80", "7EE29A", "F5D77E", "85BEFF", "E0AEFF", "7EE3EA", "FFFFFF"]
    for i in 0..<16 {
        c[String(format: "TerminalAnsi%02d", i)] = .init(light: light[i], dark: dark[i], lightHC: lightHC[i], darkHC: darkHC[i])
    }
    return c
}()

func component(_ hex: String, _ offset: Int) -> String {
    let start = hex.index(hex.startIndex, offsetBy: offset)
    return "0x" + hex[start..<hex.index(start, offsetBy: 2)]
}

func entry(_ hex: String, appearances: [[String: String]]) -> [String: Any] {
    var e: [String: Any] = [
        "color": ["color-space": "srgb", "components": [
            "red": component(hex, 0), "green": component(hex, 2), "blue": component(hex, 4), "alpha": "1.000",
        ]],
        "idiom": "universal",
    ]
    if !appearances.isEmpty { e["appearances"] = appearances }
    return e
}

let catalog = URL(filePath: "App/Assets.xcassets")
let info: [String: Any] = ["author": "xcode", "version": 1]
try FileManager.default.createDirectory(at: catalog, withIntermediateDirectories: true)
try JSONSerialization.data(withJSONObject: ["info": info], options: [.prettyPrinted, .sortedKeys])
    .write(to: catalog.appending(path: "Contents.json"))

let darkAppearance = ["appearance": "luminosity", "value": "dark"]
let highContrast = ["appearance": "contrast", "value": "high"]
for (name, v) in colors.sorted(by: { $0.key < $1.key }) {
    let folder = catalog.appending(path: "\(name).colorset")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let json: [String: Any] = [
        "colors": [
            entry(v.light, appearances: []),
            entry(v.dark, appearances: [darkAppearance]),
            entry(v.lightHC, appearances: [highContrast]),
            entry(v.darkHC, appearances: [darkAppearance, highContrast]),
        ],
        "info": info,
    ]
    try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
        .write(to: folder.appending(path: "Contents.json"))
}
print("Wrote \(colors.count) colour sets to \(catalog.path)")
