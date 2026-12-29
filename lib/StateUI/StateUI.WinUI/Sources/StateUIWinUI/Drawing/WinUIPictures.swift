// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A picture as the relay reads it, one line each: the files a name stands for, the first found shown; an icon as
/// a glyph or a path; bytes as `bytes:` and their base64.
/// Design: docs/design/platforms/winui/controls.md#icons
enum WinUIPictures {
    /// The lines `picture` crosses as; none for no picture.
    static func lines(_ picture: HostPicture?) -> [String] {
        switch picture {
        case .file(let name): PictureArithmetic.files(for: name)
        case .icon(let icon): [icon.winUIIcon]
        case .bytes(let bytes): ["bytes:" + Base64.encoded(bytes)]
        case nil: []
        }
    }

    /// `picture` where the pictures hold it - an icon, bytes, a file under one of its names - else nil: a file found
    /// by none of its names stands nowhere.
    static func found(_ picture: HostPicture) -> HostPicture? {
        stateui_winui_picture_found(WinUIStrings.lines(lines(picture))) ? picture : nil
    }
}

extension PlatformIcon {
    /// A Segoe Fluent Icons code point or the outline WinUI draws as a PathIcon.
    var winUIIcon: String {
        func glyph(_ value: UInt32) -> String { "glyph:" + String(value, radix: 16, uppercase: true) }
        return switch self {
        case .add: glyph(0xE710)
        case .remove: glyph(0xE738)
        case .close: glyph(0xE711)
        case .checkmark: glyph(0xE73E)
        case .search: glyph(0xE721)
        case .share: glyph(0xE72D)
        case .edit: glyph(0xE70F)
        case .delete: glyph(0xE74D)
        case .settings: glyph(0xE713)
        case .info: glyph(0xE946)
        case .warning: glyph(0xE7BA)
        case .home: glyph(0xE80F)
        case .back: glyph(0xE72B)
        case .forward: glyph(0xE72A)
        case .up: glyph(0xE70E)
        case .down: glyph(0xE70D)
        case .menu: glyph(0xE700)
        case .more: glyph(0xE712)
        case .refresh: glyph(0xE72C)
        case .download: glyph(0xE896)
        case .upload: glyph(0xE898)
        case .copy: glyph(0xE8C8)
        case .star: glyph(0xE734)
        case .heart: glyph(0xEB51)
        case .person: glyph(0xE77B)
        case .mail: glyph(0xE715)
        case .calendar: glyph(0xE787)
        case .clock: glyph(0xE917)
        case .lock: glyph(0xE72E)
        case .play: glyph(0xE768)
        case .pause: glyph(0xE769)
        case .link: glyph(0xE71B)
        case .maximize: glyph(0xE740)
        case .restore: glyph(0xE73F)
        case .splitRight: glyph(0xE90D)
        case .splitDown: glyph(0xE90E)
        case .newWindow: glyph(0xE8A7)
        case .move: glyph(0xE89F)
        case .preview: glyph(0xE890)
        case .save: glyph(0xE74E)
        case .unlock: "path:" + Self.openLock
        }
    }

    /// The bar's 16-DIP square, with the one-DIP stroke and keyhole of the closed Fluent lock.
    /// Design: docs/design/platforms/winui/controls.md#icons
    private static let openLock = "M2 6H8V4C8 1.8 9.8 0 12 0C14.2 0 16 1.8 16 4V5.5"
        + "C16 6.17 15 6.17 15 5.5V4C15 2.34 13.66 1 12 1C10.34 1 9 2.34 9 4V6H10"
        + "Q12 6 12 8V14Q12 16 10 16H2Q0 16 0 14V8Q0 6 2 6Z"
        + "M2 7Q1 7 1 8V14Q1 15 2 15H10Q11 15 11 14V8Q11 7 10 7Z"
        + "M6 10C7.33 10 7.33 12 6 12C4.67 12 4.67 10 6 10Z"
}
