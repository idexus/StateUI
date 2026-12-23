// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Where a picture comes from: one file, or one for each theme.
// Design: docs/design/types/color-and-theme.md#pictures-for-each-theme

/// A picture: a file by name, an icon of the platform's own, or an encoded
/// picture's bytes.
///
///     Image("tab_list.png")
///     Label("Media", icon: "tab_list.png")
///     Image("photo_\(number).png")
///     Image(.share)
///     Button {
///         delete()
///     } label: {
///         Label("Delete", icon: .delete)
///     }
///     Image(.bytes(downloaded))
///
/// A file is in the application's `Resources/Images`, by name. An SVG is asked
/// for by its `.png` name - `tab_list.svg` as `tab_list.png` - and the host
/// finds the SVG where no PNG of that name exists. A file named
/// `tab_list_dark.png` beside it is drawn in its place while the dark theme
/// is in force - artwork that would vanish into the dark background has one,
/// and no code says so. A name is written, a value in it where it has one -
/// `"\(name)"` for a name held whole - and what holds a picture, a model's
/// field, holds an `ImageSource`. An icon of the platform's own is a member,
/// by its meaning (`.share`, `.delete`): each platform draws its own for it,
/// in the color of the words around it where the platform tints its icons,
/// and one a platform has none of shows nothing there.
public struct ImageSource: Hashable, Sendable, ExpressibleByStringInterpolation, HostRepresentable, CustomStringConvertible {
    /// What the picture is: a file, an icon, or bytes.
    private enum Kind: Hashable, Sendable {
        case file(String)
        case icon(PlatformIcon)
        case bytes([UInt8])
    }

    private let kind: Kind

    private init(_ kind: Kind) {
        self.kind = kind
    }

    /// The file, by name; empty for an icon or bytes.
    public var file: String {
        guard case .file(let file) = kind else { return "" }
        return file
    }

    /// The file drawn in `name`'s place while the dark theme is in force: `_dark` before its extension -
    /// `logo_dark.png` for `logo.png`. Nil for no name and for a name that is a dark file's already.
    /// Design: docs/design/types/color-and-theme.md#pictures-for-each-theme
    @_spi(Host) public static func darkTwin(of name: String) -> String? {
        guard !name.isEmpty, plain(ofTwin: name) == nil else { return nil }
        guard let dot = name.lastIndex(of: "."), dot > (name.lastIndex(of: "/") ?? name.startIndex) else {
            return name + darkMark
        }
        return String(name[..<dot]) + darkMark + name[dot...]
    }

    /// The name a dark file stands in place of - `logo.png` for `logo_dark.png`; nil for any other name.
    @_spi(Host) public static func plain(ofTwin name: String) -> String? {
        let end = name.lastIndex(of: ".").flatMap { $0 > (name.lastIndex(of: "/") ?? name.startIndex) ? $0 : nil }
            ?? name.endIndex
        let stem = name[..<end]
        guard stem.hasSuffix(darkMark), stem.count > darkMark.count, stem.dropLast(darkMark.count).last != "/" else {
            return nil
        }
        return String(stem.dropLast(darkMark.count)) + name[end...]
    }

    /// What a dark file's name ends in, before its extension.
    private static let darkMark = "_dark"

    /// The picture of an icon of the platform's own.
    init(icon: PlatformIcon) {
        self.init(.icon(icon))
    }

    /// What the picture is, in words: a file's name, an icon's - `share` - or `bytes`.
    public var description: String {
        switch kind {
        case .file(let file): file
        case .icon(let icon): "\(icon)"
        case .bytes: "bytes"
        }
    }

    /// A picture from its encoded bytes - a PNG or a JPEG the application
    /// holds, downloaded or made - decoded by the platform.
    ///
    ///     Image(.bytes(avatar))
    public static func bytes(_ bytes: [UInt8]) -> ImageSource {
        ImageSource(.bytes(bytes))
    }

    /// What lets every call site naming one file write the name alone:
    /// `Image("tab_list.png")`, `.pageIcon("tab_list.png")`.
    public init(stringLiteral value: String) {
        self.init(.file(value))
    }

    /// Whether it names anything at all - what a view asks before drawing one.
    public var isEmpty: Bool {
        switch kind {
        case .file(let file): file.isEmpty
        case .icon: false
        case .bytes(let bytes): bytes.isEmpty
        }
    }

    /// A file's name with its dark file's as a themed pair - the name alone where it has none; an icon as its
    /// number in the vocabulary; bytes as bytes.
    ///
    /// Design: docs/design/types/values.md#text-and-names
    public var memberValue: MemberValue {
        switch kind {
        case .file(let file):
            Self.darkTwin(of: file).map { .themed(light: .string(file), dark: .string($0)) } ?? .string(file)
        case .icon(let icon): .enumeration(icon.rawValue)
        case .bytes(let bytes): .bytes(bytes)
        }
    }

    /// A picture back: one file's name, a pair of them, an icon or bytes - nil
    /// for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        switch memberValue {
        case .string(let file), .themed(light: .string(let file), dark: .string):
            self.init(.file(file))
        case .enumeration(let number):
            guard let icon = PlatformIcon(rawValue: number) else { return nil }
            self.init(.icon(icon))
        case .bytes(let bytes):
            self.init(.bytes(bytes))
        default:
            return nil
        }
    }

    /// A picture read from a property's value - the kind it was written as,
    /// anything else as one file's name, empty where there is none.
    init(_ value: MemberValue?) {
        if let value, let read = ImageSource(memberValue: value) {
            self = read
        } else {
            self.init(.file(value?.string ?? ""))
        }
    }
}
