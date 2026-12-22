// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What an inset's layer draws while content passes under it: a blur in the page's hue under the inset and a line over
/// it along a hard edge - two boxes of the layer's own, no children of it.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@MainActor
final class WebInsetGround {
    private let blur = WebDOMView(tag: "div")
    private let line = WebDOMView(tag: "div")

    init(in layer: WebDOMView) {
        blur.attribute("class", "stateui-inset-ground")
        line.attribute("class", "stateui-inset-line")
        for box in [blur, line] { WebRelay.insert(box.node, into: layer.node, at: Int(Int32.max)) }
    }

    /// Stands as `ground` says; hidden for none.
    func show(_ ground: InsetGround?) {
        // The page's own hue; the window's where the page says none (`--stateui-page`).
        blur.style("--stateui-page", WebCSS.color(ground?.hue))
        stand(blur, at: ground?.frame)
        stand(line, at: ground.flatMap { $0.treatment == .hard ? $0.lineFrame : nil })
    }

    private func stand(_ box: WebDOMView, at frame: Rect?) {
        box.attribute("hidden", frame == nil ? "" : nil)
        guard let frame else { return }
        box.style("left", WebCSS.signedPixels(frame.x))
        box.style("top", WebCSS.signedPixels(frame.y))
        box.style("width", WebCSS.pixels(frame.width))
        box.style("height", WebCSS.pixels(frame.height))
    }

    func release() {
        blur.release()
        line.release()
    }
}
