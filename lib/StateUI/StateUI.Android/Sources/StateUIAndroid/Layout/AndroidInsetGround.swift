// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What an inset's layer draws while content passes under it, as Android's bars stand: the page's own color under the
/// inset - its window's where it says none, a color the rows would show through laid over that - and the theme's
/// divider over it along the edge.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@MainActor
final class AndroidInsetGround {
    let surface = AndroidGroundView()
    let line = AndroidSeparatorView()

    init() {
        for view in [surface, line] {
            view.setIgnoresInput(true)
            view.setDrawn(false)
        }
    }

    /// Stands as `ground` says; hidden for none.
    func show(_ ground: InsetGround?) {
        let line = ground?.lineFrame
        surface.setDrawn(ground != nil)
        self.line.setDrawn(line != nil)
        if let ground {
            surface.paint(ground.hue)
            surface.layout(ground.frame)
        }
        if let line { self.line.layout(line) }
    }
}

/// A plain view standing on a page's color.
@MainActor
final class AndroidGroundView: AndroidView {
    init() {
        super.init { _ in
            Java.frame { Java.new(JavaAPI.view, JavaAPI.newView, .object(AndroidRuntime.context)) }
        }
        // Android lays a view out again as it takes its first background: taken here, before a layer holds it.
        // Design: docs/design/platforms/android/drawing.md#drawn-over-a-layout
        paint(nil)
    }

    /// Paints it in `hue`, over its window's color; that color alone for none.
    func paint(_ hue: MemberValue?) {
        let argb = hue.flatMap(Self.argb)
        Java.callStatic(
            JavaAPI.views, JavaAPI.groundInset, .object(reference), .bool(argb != nil), .int(argb ?? 0))
    }
}
