// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension PlatformIcon {
    /// The SF Symbol drawn for the icon on AppKit and UIKit - the icons Apple's platforms ship.
    /// Design: docs/design/host/layout.md#an-icon
    @_spi(Host) public var sfSymbol: String {
        switch self {
        case .add: "plus"
        case .remove: "minus"
        case .close: "xmark"
        case .checkmark: "checkmark"
        case .search: "magnifyingglass"
        case .share: "square.and.arrow.up"
        case .edit: "pencil"
        case .delete: "trash"
        case .settings: "gearshape"
        case .info: "info.circle"
        case .warning: "exclamationmark.triangle"
        case .home: "house"
        case .back: "chevron.backward"
        case .forward: "chevron.forward"
        case .up: "chevron.up"
        case .down: "chevron.down"
        case .menu: "line.3.horizontal"
        case .more: "ellipsis"
        case .refresh: "arrow.clockwise"
        case .download: "arrow.down.circle"
        case .upload: "arrow.up.circle"
        case .copy: "doc.on.doc"
        case .star: "star"
        case .heart: "heart"
        case .person: "person"
        case .mail: "envelope"
        case .calendar: "calendar"
        case .clock: "clock"
        case .lock: "lock"
        case .play: "play.fill"
        case .pause: "pause.fill"
        case .link: "link"
        case .maximize: "arrow.down.left.and.arrow.up.right"
        case .restore: "arrow.up.right.and.arrow.down.left"
        case .splitRight: "rectangle.righthalf.inset.filled"
        case .splitDown: "rectangle.bottomhalf.inset.filled"
        case .newWindow: "macwindow.badge.plus"
        case .move: "arrow.right.square"
        case .preview: "eye"
        case .save: "square.and.arrow.down"
        case .unlock: "lock.open"
        }
    }
}
