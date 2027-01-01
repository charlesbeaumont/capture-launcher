import AppKit
import SwiftUI

/// Flat, calm visual language sharing the colour themes of Second Brain
/// (`packages/core/themes.ts`): three families, each with a light and a dark
/// version. The families share chip hues and contrast steps; only the tint
/// differs. Change colours there first, then copy them here.
///
/// Text runs three solid hex tiers — `foreground` (primary), `secondary`
/// (placeholders and secondary content), `dim` (hints and ms readout). Never
/// bake `.opacity()` into a text colour.
struct Theme: Identifiable {
    enum Family: String, CaseIterable {
        case matcha = "Matcha"
        case washi = "Washi"
        case nami = "Nami"
    }

    let family: Family
    let isDark: Bool
    let background: Color
    let foreground: Color
    let secondary: Color
    let dim: Color
    let accent: Color
    let kindColors: [Destination.Kind: Color]

    var name: String { "\(family.rawValue) \(isDark ? "Dark" : "Light")" }
    var id: String { name }

    /// Flat full-bleed accent wash across the whole row — no radius, no inset.
    /// Same strength as Second Brain's `--accent-bg`.
    var selectionBackground: Color { accent.opacity(isDark ? 0.24 : 0.14) }

    static let cornerRadius: CGFloat = 14
    static let rowHeight: CGFloat = 36
    static let listRows = 8

    /// `secondary` and `dim` are nudged toward the text colour until they reach
    /// the same contrast Second Brain enforces.
    private init(
        _ family: Family, dark: Bool,
        bg: UInt32, fg: UInt32, secondary: UInt32, dim: UInt32, accent: UInt32
    ) {
        self.family = family
        isDark = dark
        background = Color(hex: bg)
        foreground = Color(hex: fg)
        self.secondary = Color(hex: Self.readable(secondary, on: bg, toward: fg, minimum: 5.5))
        self.dim = Color(hex: Self.readable(dim, on: bg, toward: fg, minimum: 4.5))
        self.accent = Color(hex: accent)
        kindColors = (dark ? Self.darkKinds : Self.lightKinds)
            .merging([.inbox: Color(hex: secondary)]) { _, inbox in inbox }
    }

    func font(size: CGFloat) -> Font {
        .system(size: size)
    }

    func badgeColor(for kind: Destination.Kind) -> Color {
        kindColors[kind] ?? dim
    }

    // MARK: - Chip hues

    // person, project, topic and decision (agenda) are Second Brain's own.
    // personal, wiki and oneOnOne exist only in Capture, tuned to sit with them.
    private static let lightKinds: [Destination.Kind: Color] = [
        .person: Color(hex: 0xB0566C),
        .project: Color(hex: 0x4A6596),
        .topic: Color(hex: 0xB0672F),
        .list: Color(hex: 0xB0672F),
        .agenda: Color(hex: 0x77598C),
        .personal: Color(hex: 0x3F7A70),
        .wiki: Color(hex: 0x5C7A40),
        .oneOnOne: Color(hex: 0x3D7590),
    ]

    private static let darkKinds: [Destination.Kind: Color] = [
        .person: Color(hex: 0xD98C9E),
        .project: Color(hex: 0x8DA5D8),
        .topic: Color(hex: 0xD6A066),
        .list: Color(hex: 0xD6A066),
        .agenda: Color(hex: 0xB096C8),
        .personal: Color(hex: 0x86BDB0),
        .wiki: Color(hex: 0xA3BC82),
        .oneOnOne: Color(hex: 0x86B8CF),
    ]

    /// Chip colors for a kind: pastel gradient fill + tinted text, derived
    /// from the kind hue against this theme's background/foreground.
    func chip(for kind: Destination.Kind) -> (text: Color, fillTop: Color, fillBottom: Color) {
        let base = badgeColor(for: kind)
        let (top, bottom) = isDark ? (0.62, 0.74) : (0.87, 0.79)
        return (
            text: base.blended(toward: foreground, fraction: isDark ? 0.35 : 0.25),
            fillTop: base.blended(toward: background, fraction: top),
            fillBottom: base.blended(toward: background, fraction: bottom)
        )
    }

    // MARK: - Themes (synced with Second Brain's THEME_PRESETS)

    static let all: [Theme] = [
        Theme(.matcha, dark: false, bg: 0xF5F6EE, fg: 0x232A22, secondary: 0x586252, dim: 0x848D7C, accent: 0x4D734F),
        Theme(.matcha, dark: true, bg: 0x121511, fg: 0xE9ECE2, secondary: 0xA3AB99, dim: 0x6F7768, accent: 0x9CB987),
        Theme(.washi, dark: false, bg: 0xF9F5EC, fg: 0x2B2520, secondary: 0x675D52, dim: 0x958A7C, accent: 0x9A4B34),
        Theme(.washi, dark: true, bg: 0x161311, fg: 0xEFE8DE, secondary: 0xAEA297, dim: 0x786D63, accent: 0xD0806A),
        Theme(.nami, dark: false, bg: 0xF3F5F8, fg: 0x1F2733, secondary: 0x556073, dim: 0x838D9E, accent: 0x3A5A8C),
        Theme(.nami, dark: true, bg: 0x11141A, fg: 0xE6E9EF, secondary: 0x9EA7B6, dim: 0x6B7484, accent: 0x85A0D6),
    ]

    static func preset(_ family: Family, dark: Bool) -> Theme {
        all.first { $0.family == family && $0.isDark == dark }!
    }

    /// Names saved by earlier versions: Second Brain's `RENAMED_PRESETS`, plus
    /// Capture's own older `Ember` and `Nord`.
    private static let renamed: [String: String] = [
        "Kyoto Matcha": "Matcha Light",
        "Washi Bengara": "Washi Light",
        "Kanagawa Lotus": "Washi Light",
        "Claude Warm": "Washi Light",
        "Rosé Pine Dawn": "Washi Light",
        "Ember Light": "Washi Light",
        "Ember Dark": "Washi Dark",
        "Ember": "Washi Dark",
        "Catppuccin Latte": "Nami Light",
        "Things Paper": "Nami Light",
        "Kanagawa Wave": "Nami Dark",
        "Tokyo Night": "Nami Dark",
        "Linear Dark": "Nami Dark",
        "Catppuccin Mocha": "Nami Dark",
        "Rosé Pine Moon": "Nami Dark",
        "Nord Soft": "Nami Dark",
        "Nord": "Nami Dark",
    ]

    static let storageKey = "themeName"
    /// When on, `themeName` is ignored and the pair below is used instead.
    static let followSystemKey = "themeFollowsSystem"
    static let lightThemeKey = "themeNameLight"
    static let darkThemeKey = "themeNameDark"

    static func named(_ name: String) -> Theme {
        let current = renamed[name] ?? name
        return all.first { $0.name == current } ?? preset(.matcha, dark: true)
    }

    /// The saved family in the given appearance. Earlier versions allowed a
    /// dark theme in the light slot and the reverse.
    static func named(_ name: String, dark: Bool) -> Theme {
        preset(named(name).family, dark: dark)
    }

    /// The theme for a given appearance, honouring the follow-system pairing.
    static func resolved(dark: Bool) -> Theme {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: followSystemKey) else {
            return named(defaults.string(forKey: storageKey) ?? "")
        }
        return named(defaults.string(forKey: dark ? darkThemeKey : lightThemeKey) ?? "", dark: dark)
    }

    /// AppKit-side lookup for code with no SwiftUI environment to read.
    @MainActor
    static var current: Theme {
        resolved(dark: NSApp.effectiveAppearance
            .bestMatch(from: [.darkAqua, .aqua]) == .darkAqua)
    }

    // MARK: - Contrast (ported from `readable` in themes.ts)

    private static func readable(
        _ color: UInt32, on background: UInt32, toward foreground: UInt32, minimum: Double
    ) -> UInt32 {
        var out = color
        var step = 1
        while step <= 50, contrast(out, background) < minimum {
            out = mix(color, toward: foreground, fraction: Double(step) / 50)
            step += 1
        }
        return out
    }

    private static func mix(_ from: UInt32, toward: UInt32, fraction: Double) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            let a = Double((from >> shift) & 0xFF), b = Double((toward >> shift) & 0xFF)
            return UInt32((a + (b - a) * fraction).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }

    private static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func luminance(_ hex: UInt32) -> Double {
            func linear(_ shift: UInt32) -> Double {
                let c = Double((hex >> shift) & 0xFF) / 255
                return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
        }
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    /// Blend toward another color in sRGB (0 = self, 1 = other).
    func blended(toward other: Color, fraction: CGFloat) -> Color {
        let a = NSColor(self).usingColorSpace(.sRGB) ?? .black
        let b = NSColor(other).usingColorSpace(.sRGB) ?? .black
        return Color(a.blended(withFraction: fraction, of: b) ?? a)
    }
}
