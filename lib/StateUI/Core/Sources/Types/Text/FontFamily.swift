// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A font's family: the platform's own, its family of letters one width, or one by name.
// Design: docs/design/types/fonts.md#a-family

/// The family words are drawn in: one the application names, or one of the platform's own by its meaning.
///
///     Text("let total = 3").font(.monospaced)
///     Text("Welcome").font(.family("Inter").size(20))
///     Text("Welcome").font(.family("\(chosen)"))
///
/// A name is written in quotes - a value in it where it has one - and a platform's family after a dot: `.system`
/// is the font the platform draws its own words in, `.monospaced` its font whose letters are all one width. A name
/// a platform holds no font for is drawn in the platform's own.
public struct FontFamily: Hashable, Sendable, ExpressibleByStringInterpolation, HostRepresentable,
    CustomStringConvertible {
    /// What the family is, as a host reads it: the platform's own, its family of letters one width, or one by name.
    @_spi(Host) public enum Design: Hashable, Sendable {
        /// The font the platform draws its own words in.
        case system
        /// The platform's font whose letters are all one width.
        case monospaced
        /// A family by its name.
        case named(String)
    }

    /// What the family is, as a host reads it.
    @_spi(Host) public let design: Design

    private init(_ design: Design) {
        self.design = design
    }

    /// The font the platform draws its own words in - said, where a style or a label's font names another, to
    /// have the platform's again.
    public static let system = FontFamily(.system)

    /// The platform's font whose letters are all one width: code, columns of figures.
    public static let monospaced = FontFamily(.monospaced)

    /// A family by its name, written as a literal: `"Inter"`.
    public init(stringLiteral name: String) {
        self.init(.named(name))
    }

    /// The family, in words: its name, or `system`, `monospaced`.
    public var description: String {
        switch design {
        case .system: "system"
        case .monospaced: "monospaced"
        case .named(let name): name
        }
    }

    /// A name as a name; a platform's family as its number in the vocabulary.
    ///
    /// Design: docs/design/types/values.md#text-and-names
    public var memberValue: MemberValue {
        switch design {
        case .system: .enumeration(0)
        case .monospaced: .enumeration(1)
        case .named(let name): .name(name)
        }
    }

    /// The family back: a name, or a platform's family by its number - nil for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        switch memberValue {
        case .name(let name): self.init(.named(name))
        case .enumeration(0): self.init(.system)
        case .enumeration(1): self.init(.monospaced)
        default: return nil
        }
    }
}
