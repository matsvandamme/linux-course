import SwiftUI

/// Spacing on a 4 pt grid (DESIGN.md §2.5).
public enum Spacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let s: CGFloat = 12
    public static let m: CGFloat = 16
    public static let l: CGFloat = 20
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
    public static let xxxl: CGFloat = 48
}

/// Corner radii (DESIGN.md §2.6). Shapes touching a window edge use `ConcentricRectangle` instead.
public enum Radius {
    public static let s: CGFloat = 6
    public static let m: CGFloat = 10
    public static let l: CGFloat = 14
}

/// Strokes and ring geometry.
public enum StrokeWidth {
    public static let hairline: CGFloat = 1
    public static let emphasis: CGFloat = 1.5
}

/// Window and pane metrics (DESIGN.md §2.8).
public enum Layout {
    public static let windowMinWidth: CGFloat = 1100
    public static let windowMinHeight: CGFloat = 700
    public static let windowDefaultWidth: CGFloat = 1280
    public static let windowDefaultHeight: CGFloat = 800
    public static let sidebarWidth = (min: CGFloat(200), ideal: CGFloat(230), max: CGFloat(300))
    public static let contentWidth = (min: CGFloat(220), ideal: CGFloat(280), max: CGFloat(360))
    public static let readingMaxWidth: CGFloat = 720
    public static let readingMinWidth: CGFloat = 340
    public static let terminalMinWidth: CGFloat = 320
    /// 55/45 of the ~770 pt detail column at the default window size.
    public static let readingIdealWidth: CGFloat = 420
    public static let terminalIdealWidth: CGFloat = 350
    public static let statusBarHeight: CGFloat = 28
    public static let terminalInset: CGFloat = Spacing.s
    public static let onboardingWidth: CGFloat = 560
    public static let onboardingIconSize: CGFloat = 96
    public static let onboardingLabelMinWidth: CGFloat = 112
    public static let sheetWidth: CGFloat = 460
    public static let logMaxHeight: CGFloat = 200
    public static let statusSummaryMaxWidth: CGFloat = 260
}

/// Typography (DESIGN.md §2.7). System text styles only; SF Mono through `.monospaced`.
public enum TypeScale {
    public static let lessonTitle = Font.largeTitle.bold()
    public static let h2 = Font.title
    public static let h3 = Font.title2
    public static let h4 = Font.title3.weight(.semibold)
    /// Long-form reading size: one step above `.body` (15 pt on macOS).
    public static let prose = Font.title3
    public static let proseLineSpacing: CGFloat = 6
    public static let ui = Font.body
    public static let meta = Font.callout
    public static let metaSmall = Font.subheadline
    public static let code = Font.body.monospaced()
    public static let inlineCode = Font.title3.monospaced()
    /// SwiftTerm needs a concrete size; this matches `.body` on macOS.
    public static let terminalPointSize: CGFloat = 13

    public static func heading(level: Int) -> Font {
        switch level {
        case 1: lessonTitle
        case 2: h2
        case 3: h3
        default: h4
        }
    }
}
