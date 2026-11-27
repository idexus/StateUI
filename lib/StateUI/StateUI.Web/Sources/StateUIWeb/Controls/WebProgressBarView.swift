// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A ProgressBar: the browser's `<progress>`, its share of the work done from 0 to 1, across the middle of a box that
/// takes the view's frame - so the bar keeps its own height whatever room the layout gives the view.
/// Design: docs/design/platforms/web/controls.md#indicators
@MainActor
final class WebProgressBarView: WebDOMView {
    private let bar = WebDOMView(tag: "progress")

    init() {
        super.init(tag: "div")
        attribute("class", "stateui-progress")
        bar.attribute("max", "1")
        WebRelay.insert(bar.node, into: node, at: 0)
        setProgress(0)
    }

    override var named: WebDOMView { bar }

    func setProgress(_ progress: Double) {
        WebRelay.setNumber(bar.node, "value", RangeArithmetic.share(progress))
    }

    /// The color of the work done; nil for the page's accent.
    func setTint(_ tint: MemberValue?) {
        style("accent-color", WebCSS.color(tint))
        style("--stateui-on", WebCSS.color(tint))
    }

    override func release() {
        bar.release()
        super.release()
    }
}
