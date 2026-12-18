import SwiftUI
import AppKit

/// Level identity colours (DESIGN.md §2.1). Values live in the app's asset catalog with
/// light, dark and increased-contrast variants; nothing here hard-codes a colour.
public enum LevelTone: String, Sendable, CaseIterable {
    case beginner, intermediate, advanced, expert

    public var assetBaseName: String {
        "Level" + rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }

    /// Accent for rings, symbols, strokes and large bold text.
    public var accent: Color { Color(assetBaseName) }

    /// Fill behind white text (prominent buttons); meets 4.5:1 with white in every appearance.
    public var fill: Color { Color(assetBaseName + "Fill") }

    /// Every colour-set name the asset catalog must provide.
    public static var requiredAssetNames: [String] {
        allCases.flatMap { [$0.assetBaseName, $0.assetBaseName + "Fill"] }
    }
}

/// Semantic surfaces: thin aliases over system colours so views never pick raw colours.
public enum Surface {
    public static let reading = Color(nsColor: .textBackgroundColor)
    public static let raised = Color(nsColor: .controlBackgroundColor)
    public static let window = Color(nsColor: .windowBackgroundColor)
    public static let terminal = Color("TerminalBackground")
}

/// Background for `inline code` inside prose.
extension Surface {
    public static let inlineCode = Color(nsColor: .quaternarySystemFill)
    public static let callout = Color(nsColor: .quaternarySystemFill)
}

public enum Stroke {
    public static let hairline = Color(nsColor: .separatorColor)
}

/// Container status colours, always paired with a label and a symbol.
public enum StatusTone {
    public static let ready = Color.green
    public static let starting = Color.yellow
    public static let stopped = Color.secondary
    public static let unavailable = Color.orange
}

/// Shell highlighting roles (DESIGN.md §2.3), mapped to adaptive system colours.
public enum SyntaxRole: Sendable, CaseIterable {
    case prompt, command, keyword, flag, string, variable, comment, `operator`, output, plain

    public var color: Color {
        switch self {
        case .prompt, .comment, .output: .secondary
        case .command, .plain: .primary
        case .keyword: Color(nsColor: .systemPink)
        case .flag: Color(nsColor: .systemTeal)
        case .string: Color(nsColor: .systemRed)
        case .variable: Color(nsColor: .systemPurple)
        case .operator: Color(nsColor: .systemOrange)
        }
    }

    public var isBold: Bool { self == .command || self == .keyword }
    public var isItalic: Bool { self == .comment }
}

/// Terminal colours resolved as `NSColor` for SwiftTerm (DESIGN.md §2.4).
public enum TerminalPalette {
    public static var background: NSColor { named("TerminalBackground", fallback: .textBackgroundColor) }
    public static var foreground: NSColor { named("TerminalForeground", fallback: .textColor) }
    public static var selection: NSColor { .selectedTextBackgroundColor }

    /// The 16 ANSI colours, slot 0…15.
    public static var ansi: [NSColor] {
        (0..<16).map { named(String(format: "TerminalAnsi%02d", $0), fallback: .textColor) }
    }

    public static var requiredAssetNames: [String] {
        ["TerminalBackground", "TerminalForeground"] + (0..<16).map { String(format: "TerminalAnsi%02d", $0) }
    }

    static func named(_ name: String, fallback: NSColor) -> NSColor {
        NSColor(named: name) ?? fallback
    }
}
