import Foundation
import Testing
@testable import DesignSystem

/// Reads the app's asset catalog JSON directly (actool isn't needed) and checks the contrast
/// promises in docs/DESIGN.md §2.1 and §2.4 for every appearance.
struct ColorAssetTests {
    static let catalog = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "App/Assets.xcassets", directoryHint: .isDirectory)

    enum Appearance: CaseIterable { case light, dark, lightHighContrast, darkHighContrast
        var surface: RGB { self == .light || self == .lightHighContrast ? .white : RGB(hex: "1E1E1E") }
        var isHighContrast: Bool { self == .lightHighContrast || self == .darkHighContrast }
    }

    struct RGB: Equatable {
        var r, g, b: Double
        static let white = RGB(r: 1, g: 1, b: 1)
        init(r: Double, g: Double, b: Double) { (self.r, self.g, self.b) = (r, g, b) }
        init(hex: String) {
            let v = Int(hex, radix: 16)!
            self.init(r: Double((v >> 16) & 0xFF) / 255, g: Double((v >> 8) & 0xFF) / 255, b: Double(v & 0xFF) / 255)
        }
        var luminance: Double {
            func linear(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
        }
        func contrast(with other: RGB) -> Double {
            let (a, b) = (luminance, other.luminance)
            return (max(a, b) + 0.05) / (min(a, b) + 0.05)
        }
    }

    static func load(_ name: String) throws -> [Appearance: RGB] {
        let url = catalog.appending(path: "\(name).colorset/Contents.json")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        var result: [Appearance: RGB] = [:]
        for entry in json["colors"] as! [[String: Any]] {
            let appearances = (entry["appearances"] as? [[String: String]]) ?? []
            let dark = appearances.contains { $0["value"] == "dark" }
            let high = appearances.contains { $0["value"] == "high" }
            let components = (entry["color"] as! [String: Any])["components"] as! [String: String]
            func value(_ key: String) -> Double {
                let text = components[key]!
                return text.hasPrefix("0x") ? Double(Int(text.dropFirst(2), radix: 16)!) / 255 : Double(text)!
            }
            let appearance: Appearance = switch (dark, high) {
            case (false, false): .light
            case (true, false): .dark
            case (false, true): .lightHighContrast
            case (true, true): .darkHighContrast
            }
            result[appearance] = RGB(r: value("red"), g: value("green"), b: value("blue"))
        }
        return result
    }

    @Test func everyNamedColourExistsWithFourAppearances() throws {
        for name in LevelTone.requiredAssetNames + TerminalPalette.requiredAssetNames {
            let variants = try Self.load(name)
            #expect(Set(variants.keys) == Set(Appearance.allCases), "\(name)")
        }
    }

    @Test(arguments: LevelTone.allCases)
    func levelAccentsMeetContrastTargets(level: LevelTone) throws {
        let variants = try Self.load(level.assetBaseName)
        for appearance in Appearance.allCases {
            let ratio = variants[appearance]!.contrast(with: appearance.surface)
            // Graphics and large text need 3:1; increased contrast promises 4.5:1 (body text).
            #expect(ratio >= (appearance.isHighContrast ? 4.5 : 3.0), "\(level) \(appearance): \(ratio)")
        }
    }

    @Test(arguments: LevelTone.allCases)
    func levelFillsCarryWhiteTextAndStayVisible(level: LevelTone) throws {
        let variants = try Self.load(level.assetBaseName + "Fill")
        for appearance in Appearance.allCases {
            let fill = variants[appearance]!
            #expect(fill.contrast(with: .white) >= 4.5, "\(level) fill \(appearance) vs white")
            if appearance == .dark || appearance == .darkHighContrast {
                #expect(fill.contrast(with: appearance.surface) >= 2.995, "\(level) fill \(appearance) vs surface")
            }
        }
    }

    @Test func terminalPaletteIsReadable() throws {
        let background = try Self.load("TerminalBackground")
        let foreground = try Self.load("TerminalForeground")
        for appearance in Appearance.allCases {
            #expect(foreground[appearance]!.contrast(with: background[appearance]!) >= 7)
        }
        for slot in 1...14 {
            let variants = try Self.load(String(format: "TerminalAnsi%02d", slot))
            for appearance in Appearance.allCases {
                let ratio = variants[appearance]!.contrast(with: background[appearance]!)
                #expect(ratio >= (appearance.isHighContrast ? 7.0 : 3.0), "ANSI \(slot) \(appearance): \(ratio)")
            }
        }
    }
}

struct MotionTokenTests {
    @Test func everyAnimationIsUnderTheBudget() {
        for token in [Motion.quick, .standard, .emphasized] {
            #expect(token.duration < 0.35)
            #expect(token.reducedDuration < 0.35)
        }
    }

    @Test func spacingIsOnTheFourPointGrid() {
        for value in [Spacing.xxs, Spacing.xs, Spacing.s, Spacing.m, Spacing.l, Spacing.xl, Spacing.xxl, Spacing.xxxl] {
            #expect(value.truncatingRemainder(dividingBy: 4) == 0)
        }
    }

    @Test func minimumWindowFitsAllPanes() {
        let needed = Layout.sidebarWidth.min + Layout.contentWidth.min + Layout.readingMinWidth + Layout.terminalMinWidth
        #expect(needed <= Layout.windowMinWidth)
    }
}
