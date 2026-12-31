// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A picture a member names, read alike on every host from its value - the theme's already chosen: a file by name,
/// an icon of the platform's own, or an encoded picture's bytes; nil for none.
/// Design: docs/design/host/layout.md#a-picture
@_spi(Host) public enum HostPicture: Hashable, Sendable {
    /// The application's file of that name.
    case file(String)
    /// An icon the platform draws.
    case icon(PlatformIcon)
    /// A picture encoded whole, at one pixel a point.
    case bytes([UInt8])

    /// The picture `value` names; nil where it names none.
    public init?(_ value: MemberValue?) {
        switch value {
        case .string(let file) where !file.isEmpty: self = .file(file)
        case .enumeration(let number):
            guard let icon = PlatformIcon(rawValue: number) else { return nil }
            self = .icon(icon)
        case .bytes(let bytes) where !bytes.isEmpty: self = .bytes(bytes)
        default: return nil
        }
    }

    /// The picture `source` names in the theme in force - where `dark`, the dark file its name stands for, which a
    /// host finds or falls back from (`PictureArithmetic.files(for:)`); nil for none.
    public init?(_ source: ImageSource?, dark: Bool) {
        guard let source, !source.isEmpty else { return nil }
        guard source.file.isEmpty else {
            self = .file(dark ? ImageSource.darkTwin(of: source.file) ?? source.file : source.file)
            return
        }
        self.init(source.memberValue)
    }

    /// Whether a picture with frames runs them: as its view's `isAnimating` says, and where it says nothing - never
    /// written, or written and taken away - it runs.
    /// Design: docs/design/host/layout.md#a-pictures-frames
    public static func runsFrames(_ isAnimating: Bool?) -> Bool {
        isAnimating ?? true
    }

    /// The picture a host's files hold for this one (`PictureArithmetic.standing`): a file's under the name its
    /// files answer, any other picture itself.
    public func standing(drawn: Bool = false, exists: (String) -> Bool) -> HostPicture {
        guard case .file(let name) = self else { return self }
        return .file(PictureArithmetic.standing(for: name, drawn: drawn, exists: exists))
    }

    /// The value naming the picture, as the tree gives it.
    public var value: MemberValue {
        switch self {
        case .file(let file): .string(file)
        case .icon(let icon): .enumeration(icon.rawValue)
        case .bytes(let bytes): .bytes(bytes)
        }
    }

    /// The file's name, where the picture is a file.
    public var file: String? {
        guard case .file(let file) = self else { return nil }
        return file
    }

    /// Words naming the picture alone - a file's name, an icon's, the bytes' count and sum - by which a host tells
    /// the picture it shows from another.
    public var identity: String {
        switch self {
        case .file(let file): return file
        case .icon(let icon): return "icon:\(icon)"
        case .bytes(let bytes):
            // FNV-1a: the same bytes, the same words, on every run.
            let sum = bytes.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
            return "bytes:\(bytes.count):\(sum)"
        }
    }
}
