// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The last drawn window rectangle, resolved into a new parent's coordinates on its first placement.
@MainActor
struct ScopedLayoutMove {
    private weak var element: MountedElement?
    private let window: Rect
    private let source: UInt64?

    init?(_ element: MountedElement) {
        var ancestor: MountedElement? = element
        while let view = ancestor {
            guard view.value(.isVisible)?.bool != false else { return nil }
            ancestor = view.parent
        }
        guard let frame = element.native.frameNumbers(), frame.count >= 6,
              frame[2] > 0, frame[3] > 0 else { return nil }
        self.element = element
        source = element.placingParent?.mount
        window = Rect(x: frame[4], y: frame[5], width: frame[2], height: frame[3])
    }

    func starting(from local: Rect) -> (frame: Rect, motion: HostLayoutMotion?, body: LayoutBody?)? {
        guard let element, element.placingParent?.mount != source, let frame = element.native.frameNumbers(), frame.count >= 6 else { return nil }
        let start = Rect(x: local.x + window.x - frame[4], y: local.y + window.y - frame[5],
                         width: window.width, height: window.height)
        return (start, element.placingParent?.layoutMotion, element.layoutValues.body)
    }
}
