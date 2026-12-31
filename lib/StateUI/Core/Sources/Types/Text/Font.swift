// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A font as a value: the parts of it that are said.
// Design: docs/design/types/fonts.md#a-font-says-its-parts

/// The font words are set in, as a value: its step of the platform's type ramp, its family, its size, its weight,
/// its slant and digits - each said or not.
///
///     Text("Inbox").font(.title)
///     Text("3 unread").font(.weight(.semibold))
///     Text("let total = 3").font(.monospaced.size(13))
///     Text("Welcome").font(.family("Inter").size(20).weight(.bold))
///
/// A font says only the parts written: `.size(13)` is a size and nothing else, so the family and the weight a
/// style gave stand. A part said stands over the same part said before it - a style's, a label's under its span,
/// an element's under its control state. A font is a value an application keeps and hands on: one font for a
/// title, a button and a field alike.
///
///     enum Fonts { static let heading = Font.title.weight(.semibold) }
///     Text("Inbox").font(Fonts.heading)
public struct Font: Hashable, Sendable {
    /// The step of the platform's type ramp, where the font says one.
    public private(set) var role: TextRole?

    /// The family, where the font says one.
    public private(set) var family: FontFamily?

    /// The size in points, where the font says one.
    public private(set) var size: Double?

    /// The weight, where the font says one.
    public private(set) var weight: FontWeight?

    /// The slant and the digits, where the font says them.
    public private(set) var attributes: FontAttributes?

    private init() {}

    // MARK: - The standard fonts

    /// The largest step of the platform's type ramp: a page's one headline.
    public static let display = Font.role(.display)

    /// A page's or a section's title.
    public static let title = Font.role(.title)

    /// A heading within a page.
    public static let headline = Font.role(.headline)

    /// A line under a title.
    public static let subtitle = Font.role(.subtitle)

    /// The words a page is read in.
    public static let body = Font.role(.body)

    /// A caption: the smallest step.
    public static let caption = Font.role(.caption)

    /// The font the platform draws its own words in.
    public static let system = Font.family(.system)

    /// The platform's font whose letters are all one width.
    public static let monospaced = Font.family(.monospaced)

    // MARK: - A part by its value

    /// A font of `role`'s step of the platform's type ramp: the platform's own size and weight for it, growing
    /// with the user's text size.
    public static func role(_ role: TextRole) -> Font { Font().role(role) }

    /// A font of `family`.
    public static func family(_ family: FontFamily) -> Font { Font().family(family) }

    /// A font `points` tall.
    public static func size(_ points: Double) -> Font { Font().size(points) }

    /// A font of `weight`.
    public static func weight(_ weight: FontWeight) -> Font { Font().weight(weight) }

    /// A font slanted, and with digits, as `attributes` say.
    public static func attributes(_ attributes: FontAttributes) -> Font { Font().attributes(attributes) }

    // MARK: - A part said over the font

    /// This font in `role`'s step of the platform's type ramp; a size or a weight it says stands over the role's.
    public func role(_ role: TextRole) -> Font { saying { $0.role = role } }

    /// This font in `family`.
    public func family(_ family: FontFamily) -> Font { saying { $0.family = family } }

    /// This font `points` tall.
    public func size(_ points: Double) -> Font { saying { $0.size = points } }

    /// This font in `weight`.
    public func weight(_ weight: FontWeight) -> Font { saying { $0.weight = weight } }

    /// This font slanted, and with digits, as `attributes` say.
    public func attributes(_ attributes: FontAttributes) -> Font { saying { $0.attributes = attributes } }

    private func saying(_ part: (inout Font) -> Void) -> Font {
        var font = self
        part(&font)
        return font
    }

    /// Writes each part the font says into `node` over whatever road set it before - a value or a state - leaving
    /// every other part as it stands there.
    /// Design: docs/design/views/bindings.md#a-later-modifier-wins
    @MainActor
    func write(into node: inout Node) {
        func say<Part: HostRepresentable>(_ member: ElementProperty<FontElementContract, Part>, _ part: Part?) {
            guard let part else { return }
            node.givesUp(member.token)
            node.write(member, part)
        }
        say(FontElementContract.textRole, role)
        say(FontElementContract.fontFamily, family)
        say(FontElementContract.fontSize, size)
        say(FontElementContract.fontWeight, weight)
        say(FontElementContract.fontAttributes, attributes)
    }
}
