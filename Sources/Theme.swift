import AppKit
import SwiftUI

/// Flat, calm visual language sharing the exact 15 colour schemes from
/// Second Brain (`packages/core/themes.ts`), so Capture and Second Brain look
/// like one unified suite.
///
/// Text runs three solid hex tiers — `foreground` (primary), `secondary`
/// (placeholders and secondary content), `dim` (hints and ms readout). Never
/// bake `.opacity()` into a text colour.
///
/// Each theme carries its own curated chip hues (`person`, `project`, `topic`,
/// `personal`, `wiki`, `oneOnOne`, `inbox`) with a soft pastel gradient fill
/// and tinted text derived against the theme's background and foreground.
struct Theme: Identifiable {
    let name: String
    let background: Color
    let foreground: Color
    let secondary: Color
    let dim: Color
    let accent: Color
    /// Multiplier on `accent` for the selected row's fill.
    var selectionOpacity: Double = 0.22
    var kindColors: [Destination.Kind: Color] = Theme.defaultKinds

    var id: String { name }

    /// Flat full-bleed accent wash across the whole row — no radius, no inset.
    var selectionBackground: Color { accent.opacity(selectionOpacity) }

    static let cornerRadius: CGFloat = 14
    static let rowHeight: CGFloat = 36
    static let listRows = 8

    func font(size: CGFloat) -> Font {
        .system(size: size)
    }

    func badgeColor(for kind: Destination.Kind) -> Color {
        kindColors[kind] ?? dim
    }

    // MARK: - Chip hues

    static let defaultKinds: [Destination.Kind: Color] = makeKinds(
        person: 0xE64980,
        project: 0x6B4EE6,
        topic: 0xF76707,
        decision: 0x9C36B5
    )

    private static func makeKinds(
        person: UInt32,
        project: UInt32,
        topic: UInt32,
        decision: UInt32,
        personal: UInt32 = 0x0CA678,
        wiki: UInt32 = 0x2F9E44,
        oneOnOne: UInt32 = 0x0C8CE9,
        inbox: UInt32 = 0x6E6A63
    ) -> [Destination.Kind: Color] {
        [
            .person: Color(hex: person),
            .project: Color(hex: project),
            .topic: Color(hex: topic),
            .personal: Color(hex: personal),
            .wiki: Color(hex: wiki),
            .oneOnOne: Color(hex: oneOnOne),
            .inbox: Color(hex: inbox),
            .list: Color(hex: topic),
            .agenda: Color(hex: decision),
        ]
    }

    var isDark: Bool {
        let ns = NSColor(background).usingColorSpace(.sRGB) ?? .white
        let luminance = 0.299 * ns.redComponent + 0.587 * ns.greenComponent + 0.114 * ns.blueComponent
        return luminance < 0.5
    }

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

    // MARK: - Themes (synced verbatim with Second Brain's THEME_PRESETS)

    static let emberDark = Theme(
        name: "Ember Dark",
        background: Color(hex: 0x120C10),
        foreground: Color(hex: 0xFBF3EC),
        secondary: Color(hex: 0xA89B91),
        dim: Color(hex: 0x6B5E54),
        accent: Color(hex: 0xF97316),
        kindColors: makeKinds(person: 0xE64980, project: 0x6B4EE6, topic: 0xF76707, decision: 0x9C36B5)
    )

    static let emberLight = Theme(
        name: "Ember Light",
        background: Color(hex: 0xFDF8F4),
        foreground: Color(hex: 0x2B1D16),
        secondary: Color(hex: 0x6E5D52),
        dim: Color(hex: 0x9C8A7D),
        accent: Color(hex: 0xE2620A),
        selectionOpacity: 0.18,
        kindColors: makeKinds(person: 0xE64980, project: 0x6B4EE6, topic: 0xF76707, decision: 0x9C36B5)
    )

    static let washiBengara = Theme(
        name: "Washi Bengara",
        background: Color(hex: 0xFCFAF2),
        foreground: Color(hex: 0x2B2623),
        secondary: Color(hex: 0x6A6158),
        dim: Color(hex: 0x9A9084),
        accent: Color(hex: 0x9A5034),
        selectionOpacity: 0.16,
        kindColors: makeKinds(
            person: 0xC46B7A, project: 0x3B5B8A, topic: 0xC86D3B, decision: 0x5E7A52,
            personal: 0x3D7A6E, wiki: 0x5E7A52, oneOnOne: 0x3B6E8C, inbox: 0x6A6158
        )
    )

    static let kyotoMatcha = Theme(
        name: "Kyoto Matcha",
        background: Color(hex: 0xF7F5EE),
        foreground: Color(hex: 0x252A26),
        secondary: Color(hex: 0x5D665F),
        dim: Color(hex: 0x8D958E),
        accent: Color(hex: 0x4D734F),
        selectionOpacity: 0.16,
        kindColors: makeKinds(
            person: 0xB56576, project: 0x4B678A, topic: 0xB86443, decision: 0x6B7F59,
            personal: 0x3B7A68, wiki: 0x4D734F, oneOnOne: 0x4B678A, inbox: 0x5D665F
        )
    )

    static let kanagawaWave = Theme(
        name: "Kanagawa Wave",
        background: Color(hex: 0x1F1F28),
        foreground: Color(hex: 0xDCD7BA),
        secondary: Color(hex: 0xA6A69C),
        dim: Color(hex: 0x727169),
        accent: Color(hex: 0xE46876),
        kindColors: makeKinds(
            person: 0xD27E99, project: 0x7E9CD8, topic: 0xFFA066, decision: 0x957FB8,
            personal: 0x6A9589, wiki: 0x98BB6C, oneOnOne: 0x7FB4CA, inbox: 0x727169
        )
    )

    static let kanagawaLotus = Theme(
        name: "Kanagawa Lotus",
        background: Color(hex: 0xF2ECBC),
        foreground: Color(hex: 0x43436C),
        secondary: Color(hex: 0x6F6F8C),
        dim: Color(hex: 0x8A8980),
        accent: Color(hex: 0xC84053),
        selectionOpacity: 0.16,
        kindColors: makeKinds(
            person: 0xB35B79, project: 0x4D699B, topic: 0xCC6D00, decision: 0x624C83,
            personal: 0x597B75, wiki: 0x6F894E, oneOnOne: 0x4D699B, inbox: 0x6F6F8C
        )
    )

    static let catppuccinLatte = Theme(
        name: "Catppuccin Latte",
        background: Color(hex: 0xEFF1F5),
        foreground: Color(hex: 0x4C4F69),
        secondary: Color(hex: 0x6C6F85),
        dim: Color(hex: 0x8C8FA1),
        accent: Color(hex: 0x1E66F5),
        selectionOpacity: 0.18,
        kindColors: makeKinds(
            person: 0xEA76CB, project: 0x8839EF, topic: 0xFE640B, decision: 0x7287FD,
            personal: 0x179299, wiki: 0x40A02B, oneOnOne: 0x1E66F5, inbox: 0x6C6F85
        )
    )

    static let catppuccinMocha = Theme(
        name: "Catppuccin Mocha",
        background: Color(hex: 0x1E1E2E),
        foreground: Color(hex: 0xCDD6F4),
        secondary: Color(hex: 0xA6ADC8),
        dim: Color(hex: 0x6C7086),
        accent: Color(hex: 0x89B4FA),
        kindColors: makeKinds(
            person: 0xF5C2E7, project: 0xCBA6F7, topic: 0xFAB387, decision: 0xB4BEFE,
            personal: 0x94E2D5, wiki: 0xA6E3A1, oneOnOne: 0x89B4FA, inbox: 0x6C7086
        )
    )

    static let thingsPaper = Theme(
        name: "Things Paper",
        background: Color(hex: 0xF8F9FB),
        foreground: Color(hex: 0x1F242D),
        secondary: Color(hex: 0x5B6472),
        dim: Color(hex: 0x8E97A6),
        accent: Color(hex: 0x2F7CF6),
        selectionOpacity: 0.16,
        kindColors: makeKinds(
            person: 0xD94B7B, project: 0x5E5CE6, topic: 0xE67E22, decision: 0x8E44AD,
            personal: 0x0CA678, wiki: 0x2E8B57, oneOnOne: 0x2F7CF6, inbox: 0x5B6472
        )
    )

    static let claudeWarm = Theme(
        name: "Claude Warm",
        background: Color(hex: 0xF8F5F0),
        foreground: Color(hex: 0x2D2722),
        secondary: Color(hex: 0x6B6056),
        dim: Color(hex: 0x9A8E82),
        accent: Color(hex: 0xC96442),
        selectionOpacity: 0.16,
        kindColors: makeKinds(
            person: 0xC85579, project: 0x6D5BD0, topic: 0xC96442, decision: 0x8B5A9E,
            personal: 0x2F8570, wiki: 0x4D7C56, oneOnOne: 0x3B76A8, inbox: 0x6B6056
        )
    )

    static let rosePineDawn = Theme(
        name: "Rosé Pine Dawn",
        background: Color(hex: 0xFAF4ED),
        foreground: Color(hex: 0x575279),
        secondary: Color(hex: 0x797593),
        dim: Color(hex: 0x9893A5),
        accent: Color(hex: 0xD7827E),
        selectionOpacity: 0.18,
        kindColors: makeKinds(
            person: 0xB4637A, project: 0x907AA9, topic: 0xEA9D34, decision: 0x286983,
            personal: 0x56949F, wiki: 0x286983, oneOnOne: 0x56949F, inbox: 0x797593
        )
    )

    static let rosePineMoon = Theme(
        name: "Rosé Pine Moon",
        background: Color(hex: 0x232136),
        foreground: Color(hex: 0xE0DEF4),
        secondary: Color(hex: 0x908CAA),
        dim: Color(hex: 0x6E6A86),
        accent: Color(hex: 0xEA9A97),
        kindColors: makeKinds(
            person: 0xEB6F92, project: 0xC4A7E7, topic: 0xF6C177, decision: 0x9CCFD8,
            personal: 0x3E8FB0, wiki: 0x9CCFD8, oneOnOne: 0x3E8FB0, inbox: 0x6E6A86
        )
    )

    static let linearDark = Theme(
        name: "Linear Dark",
        background: Color(hex: 0x101114),
        foreground: Color(hex: 0xEDEEF0),
        secondary: Color(hex: 0x9CA0AC),
        dim: Color(hex: 0x676B78),
        accent: Color(hex: 0x5E6AD2),
        kindColors: makeKinds(
            person: 0xE06C9F, project: 0x6E7BF2, topic: 0xE5954A, decision: 0x9B7BF2,
            personal: 0x45B39D, wiki: 0x56B870, oneOnOne: 0x5E9BF2, inbox: 0x676B78
        )
    )

    static let tokyoNight = Theme(
        name: "Tokyo Night",
        background: Color(hex: 0x1A1B26),
        foreground: Color(hex: 0xC0CAF5),
        secondary: Color(hex: 0x9AA5CE),
        dim: Color(hex: 0x565F89),
        accent: Color(hex: 0x7AA2F7),
        kindColors: makeKinds(
            person: 0xF7768E, project: 0x7AA2F7, topic: 0xE0AF68, decision: 0xBB9AF7,
            personal: 0x73DACA, wiki: 0x9ECE6A, oneOnOne: 0x7DCFFF, inbox: 0x565F89
        )
    )

    static let nordSoft = Theme(
        name: "Nord Soft",
        background: Color(hex: 0x242933),
        foreground: Color(hex: 0xECEFF4),
        secondary: Color(hex: 0xA8B3C5),
        dim: Color(hex: 0x738096),
        accent: Color(hex: 0x88C0D0),
        kindColors: makeKinds(
            person: 0xB48EAD, project: 0x81A1C1, topic: 0xD08770, decision: 0xA3BE8C,
            personal: 0x8FBCBB, wiki: 0xA3BE8C, oneOnOne: 0x88C0D0, inbox: 0x738096
        )
    )

    static let all: [Theme] = [
        emberDark, emberLight,
        washiBengara, kyotoMatcha,
        kanagawaWave, kanagawaLotus,
        catppuccinLatte, catppuccinMocha,
        thingsPaper, claudeWarm,
        rosePineDawn, rosePineMoon,
        linearDark, tokyoNight, nordSoft,
    ]

    static let storageKey = "themeName"
    /// When on, `themeName` is ignored and the pair below is used instead.
    static let followSystemKey = "themeFollowsSystem"
    static let lightThemeKey = "themeNameLight"
    static let darkThemeKey = "themeNameDark"

    static func named(_ name: String) -> Theme {
        // Migrate legacy Capture theme names smoothly.
        switch name {
        case "Ember": return .emberDark
        case "Nord": return .nordSoft
        default: return all.first { $0.name == name } ?? .emberDark
        }
    }

    /// The theme for a given appearance, honouring the follow-system pairing.
    static func resolved(dark: Bool) -> Theme {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: followSystemKey) else {
            return named(defaults.string(forKey: storageKey) ?? "")
        }
        let key = dark ? darkThemeKey : lightThemeKey
        return named(defaults.string(forKey: key) ?? (dark ? emberDark.name : emberLight.name))
    }

    /// AppKit-side lookup for code with no SwiftUI environment to read.
    @MainActor
    static var current: Theme {
        resolved(dark: NSApp.effectiveAppearance
            .bestMatch(from: [.darkAqua, .aqua]) == .darkAqua)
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
