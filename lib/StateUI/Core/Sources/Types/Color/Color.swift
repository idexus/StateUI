// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A color, held as four 8-bit sRGB channels, and as a pair where the two
// themes want different colors.
// Design: docs/design/types/color-and-theme.md#four-channels

/// A color.
///
///     Color(hex: 0x512BD4)
///     Color.cornflowerBlue
///     Color(light: .white, dark: .black)
///
/// Written as a hex number or by name, and as a pair where the two themes want
/// different colors - `Color(light:dark:)` is one value that goes wherever a
/// color goes. Held as four 8-bit channels, so two spellings of one color
/// are equal and hash alike.
public struct Color: Hashable, Sendable, HostRepresentable {
    /// The four sRGB channels of one color, 0-255 each.
    struct Rgba: Hashable, Sendable {
        let red: UInt8
        let green: UInt8
        let blue: UInt8
        let alpha: UInt8
    }

    /// The color in force unless the theme is dark and there is a dark half.
    let light: Rgba

    /// The dark theme's half of a pair; the differ picks the half in force.
    /// Design: docs/design/types/color-and-theme.md#a-pair-for-each-theme
    let dark: Rgba?

    /// The color of the system's each half is rather than its channels, the half keeping only its alpha - the
    /// differ reads it as the view wearing it is built; nil where the half is its channels.
    let lightSystem: SystemColor?
    let darkSystem: SystemColor?

    /// A color of the system's, by its number in the value a host never sees (`MemberValue.systemColor`).
    enum SystemColor: Int32, Hashable, Sendable {
        /// The accent in force.
        case accent = 0
        /// The color the platform writes words in.
        case text = 1
    }

    /// A color from its hex number, the digits a design gives - `0xRRGGBB` - and how opaque it is, from 0,
    /// invisible, to 1, opaque - the default.
    ///
    ///     Color(hex: 0x512BD4)
    ///     Color(hex: 0x000000, opacity: 0.4)
    ///
    /// Six digits: a number past `0xFFFFFF` stops the program with a message, since what is not seen through is
    /// `opacity`. A color's name is `Color.red` and its kin.
    public init(hex: UInt32, opacity: Double = 1) {
        precondition(
            hex <= 0xFFFFFF,
            "0x\(String(hex, radix: 16, uppercase: true)) is not a color's hex number: write six digits, 0xRRGGBB, "
                + "and the alpha as opacity:")
        self.init(Rgba(
            red: UInt8(hex >> 16 & 0xFF), green: UInt8(hex >> 8 & 0xFF), blue: UInt8(hex & 0xFF),
            alpha: Color.alpha(of: opacity)))
    }

    /// A color read from text that data holds - "#RGB", "#ARGB", "#RRGGBB" or "#AARRGGBB", with or without the
    /// leading `#`, the alpha, when it is written, first - or nil where the text is not one.
    ///
    ///     let brand = Color(parsing: theme["brand"] ?? "") ?? .accent
    ///
    /// A color written in code is `Color(hex:)`.
    public init?(parsing text: String) {
        guard let parsed = Color.channels(of: text) else { return nil }
        self.init(parsed)
    }

    /// The same color named twice, once for each theme.
    ///
    ///     static let surface = Color(light: .white, dark: AppColors.offBlack)
    ///
    /// It goes anywhere a color goes - a `Style`, a control, a page's background,
    /// a state - and follows the theme in force, the application's else the
    /// system's, wherever it is written.
    ///
    /// Design: docs/design/types/color-and-theme.md#a-pair-for-each-theme
    public init(light: Color, dark: Color) {
        // A pair handed as a half gives the half of that theme; a color of the system's stays one.
        self.light = light.light
        self.dark = dark.dark ?? dark.light
        lightSystem = light.lightSystem
        darkSystem = dark.dark == nil ? dark.lightSystem : dark.darkSystem
    }

    /// The channels themselves, and the ones for dark mode when there are any.
    init(_ light: Rgba, dark: Rgba? = nil, lightSystem: SystemColor? = nil, darkSystem: SystemColor? = nil) {
        self.light = light
        self.dark = dark
        self.lightSystem = lightSystem
        self.darkSystem = darkSystem
    }

    /// The system's color `system`, let through to `alpha`: a half keeping its alpha alone.
    private init(_ system: SystemColor, alpha: UInt8) {
        self.init(Rgba(red: 0, green: 0, blue: 0, alpha: alpha), lightSystem: system)
    }

    /// The accent in force: the one the user chose for the system - or, on a
    /// platform with none, the application's own tint - read as the view
    /// wearing it is built, so a change in the system's settings builds again
    /// exactly the views wearing it, in a style too.
    ///
    ///     Toggle($on).tint(.accent)
    ///     Text("Saved").textColor(.accent.opacity(0.7))
    public static let accent = Color(.accent, alpha: 255)

    /// The color the platform writes words in, in the theme in force - as
    /// each platform draws its own words, dark on a light page and light on a
    /// dark one - for words and glyphs that read as the platform's own where
    /// a control would otherwise wear its tint.
    ///
    ///     Style<Button>(StyleKey<Button>("save")).textColor(.text)
    ///     Text("Draft").textColor(.text.opacity(0.6))
    public static let text = Color(.text, alpha: 255)

    /// A color from its channels: red, green and blue, each 0-255, and how
    /// opaque it is, from 0, invisible, to 1, opaque - the default - as
    /// `Color(hex:opacity:)` and `opacity(_:)` say it.
    ///
    ///     Color(red: 81, green: 43, blue: 212)
    ///     Color(red: 81, green: 43, blue: 212, opacity: 0.5)
    ///
    /// The channels are whole numbers, as a channel holds them, so a fraction
    /// is refused where it is written. A channel outside 0-255, or an opacity
    /// outside 0-1, is held to the range rather than refused.
    public init(red: Int, green: Int, blue: Int, opacity: Double = 1) {
        self.init(Rgba(
            red: Color.channel(red),
            green: Color.channel(green),
            blue: Color.channel(blue),
            alpha: Color.alpha(of: opacity)))
    }

    /// The color let through: its alpha scaled by `fraction`, from 0,
    /// invisible, to 1, as it is - in both halves of a pair.
    ///
    ///     accent.opacity(0.15)   // a light wash of it
    public func opacity(_ fraction: Double) -> Color {
        let kept = Color.fraction(fraction)
        func scaled(_ channels: Rgba) -> Rgba {
            Rgba(red: channels.red, green: channels.green, blue: channels.blue,
                 alpha: UInt8((Double(channels.alpha) * kept).rounded()))
        }
        return Color(scaled(light), dark: dark.map(scaled), lightSystem: lightSystem, darkSystem: darkSystem)
    }

    /// A share held to 0-1, nothing for what is no number.
    private static func fraction(_ value: Double) -> Double {
        value.isNaN || value < 0 ? 0 : (value > 1 ? 1 : value)
    }

    /// The alpha channel of how opaque a color is, from 0 to 1.
    private static func alpha(of opacity: Double) -> UInt8 {
        UInt8((255 * fraction(opacity)).rounded())
    }

    /// Four bytes under the color kind, both halves as a themed pair, or a
    /// color of the system's the differ resolves.
    public var memberValue: MemberValue {
        let lightHalf = Color.half(light, lightSystem)
        guard let dark else { return lightHalf }

        return .themed(light: lightHalf, dark: Color.half(dark, darkSystem))
    }

    /// One half's value: the system's color it is, at its alpha, else its four channels.
    private static func half(_ channels: Rgba, _ system: SystemColor?) -> MemberValue {
        system.map { .systemColor($0.rawValue, alpha: channels.alpha) } ?? tagged(channels)
    }

    /// A color back: four channels, or a pair of them - nil for anything
    /// else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        switch memberValue {
        case .systemColor(let number, let alpha):
            guard let system = SystemColor(rawValue: number) else { return nil }
            self.init(system, alpha: alpha)
        case .color(let red, let green, let blue, let alpha):
            self.init(Rgba(red: red, green: green, blue: blue, alpha: alpha))

        case .themed(let lightHalf, let darkHalf):
            guard let light = Color(memberValue: lightHalf), let dark = Color(memberValue: darkHalf),
                  light.dark == nil, dark.dark == nil
            else { return nil }

            self.init(light: light, dark: dark)

        default:
            return nil
        }
    }

    /// Four channels under the color tag.
    private static func tagged(_ channels: Rgba) -> MemberValue {
        .color(red: channels.red, green: channels.green, blue: channels.blue, alpha: channels.alpha)
    }

    // MARK: - Reading hex

    /// The channels a hex string names, or nil. Three and four digits are the
    /// shorthand, each digit standing for both of its pair; alpha comes first
    /// in four and eight digits.
    static func channels(of text: String) -> Rgba? {
        var digits: [UInt8] = []
        digits.reserveCapacity(8)

        for scalar in text.unicodeScalars.dropFirst(text.hasPrefix("#") ? 1 : 0) {
            guard let digit = digit(scalar), digits.count < 8 else { return nil }
            digits.append(digit)
        }

        switch digits.count {
        case 3:
            return Rgba(
                red: digits[0] * 17, green: digits[1] * 17, blue: digits[2] * 17, alpha: 255)
        case 4:
            return Rgba(
                red: digits[1] * 17, green: digits[2] * 17, blue: digits[3] * 17,
                alpha: digits[0] * 17)
        case 6:
            return Rgba(
                red: byte(digits[0], digits[1]),
                green: byte(digits[2], digits[3]),
                blue: byte(digits[4], digits[5]),
                alpha: 255)
        case 8:
            return Rgba(
                red: byte(digits[2], digits[3]),
                green: byte(digits[4], digits[5]),
                blue: byte(digits[6], digits[7]),
                alpha: byte(digits[0], digits[1]))
        default:
            return nil
        }
    }

    /// One hex digit's value, or nil for anything that is not one.
    private static func digit(_ scalar: Unicode.Scalar) -> UInt8? {
        switch scalar.value {
        case 48...57:
            return UInt8(scalar.value - 48)  // 0-9
        case 97...102:
            return UInt8(scalar.value - 87)  // a-f
        case 65...70:
            return UInt8(scalar.value - 55)  // A-F
        default:
            return nil
        }
    }

    private static func byte(_ high: UInt8, _ low: UInt8) -> UInt8 {
        high << 4 | low
    }

    /// An Int as a channel, held to the range a channel has.
    private static func channel(_ value: Int) -> UInt8 {
        UInt8(value < 0 ? 0 : (value > 255 ? 255 : value))
    }

}

// MARK: - Named colors
// The common ones, with their CSS names and values.

extension Color {
    /// Nothing at all, #00FFFFFF.
    public static let transparent = Color(hex: 0xFFFFFF, opacity: 0)

    /// Black, #000000.
    public static let black = Color(hex: 0x000000)

    /// White, #FFFFFF.
    public static let white = Color(hex: 0xFFFFFF)

    /// Gray, #808080.
    public static let gray = Color(hex: 0x808080)

    /// Light gray, #D3D3D3.
    public static let lightGray = Color(hex: 0xD3D3D3)

    /// Dark gray, #A9A9A9 - lighter than `.gray` despite the CSS name.
    public static let darkGray = Color(hex: 0xA9A9A9)

    /// Dim gray, #696969.
    public static let dimGray = Color(hex: 0x696969)

    /// Silver, #C0C0C0.
    public static let silver = Color(hex: 0xC0C0C0)

    /// White smoke, #F5F5F5.
    public static let whiteSmoke = Color(hex: 0xF5F5F5)

    /// Red, #FF0000.
    public static let red = Color(hex: 0xFF0000)

    /// Firebrick, #B22222.
    public static let firebrick = Color(hex: 0xB22222)

    /// Tomato, #FF6347.
    public static let tomato = Color(hex: 0xFF6347)

    /// Orange, #FFA500.
    public static let orange = Color(hex: 0xFFA500)

    /// Gold, #FFD700.
    public static let gold = Color(hex: 0xFFD700)

    /// Yellow, #FFFF00.
    public static let yellow = Color(hex: 0xFFFF00)

    /// Green, the dark one: #008000 - `.lime` is #00FF00.
    public static let green = Color(hex: 0x008000)

    /// Lime, #00FF00.
    public static let lime = Color(hex: 0x00FF00)

    /// Forest green, #228B22.
    public static let forestGreen = Color(hex: 0x228B22)

    /// Teal, #008080.
    public static let teal = Color(hex: 0x008080)

    /// Cyan, #00FFFF.
    public static let cyan = Color(hex: 0x00FFFF)

    /// Blue, #0000FF.
    public static let blue = Color(hex: 0x0000FF)

    /// Navy, #000080.
    public static let navy = Color(hex: 0x000080)

    /// Dodger blue, #1E90FF.
    public static let dodgerBlue = Color(hex: 0x1E90FF)

    /// Cornflower blue, #6495ED.
    public static let cornflowerBlue = Color(hex: 0x6495ED)

    /// Steel blue, #4682B4.
    public static let steelBlue = Color(hex: 0x4682B4)

    /// Light blue, #ADD8E6.
    public static let lightBlue = Color(hex: 0xADD8E6)

    /// Purple, #800080.
    public static let purple = Color(hex: 0x800080)

    /// Indigo, #4B0082.
    public static let indigo = Color(hex: 0x4B0082)

    /// Violet, #EE82EE.
    public static let violet = Color(hex: 0xEE82EE)

    /// Magenta, #FF00FF.
    public static let magenta = Color(hex: 0xFF00FF)

    /// Pink, #FFC0CB.
    public static let pink = Color(hex: 0xFFC0CB)

    /// Brown, #A52A2A.
    public static let brown = Color(hex: 0xA52A2A)

    /// Maroon, #800000.
    public static let maroon = Color(hex: 0x800000)

    /// Olive, #808000.
    public static let olive = Color(hex: 0x808000)
}
