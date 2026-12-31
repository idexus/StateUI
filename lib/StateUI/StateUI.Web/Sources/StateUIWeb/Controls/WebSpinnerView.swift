// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Spinner: a ring turning while work goes on, at its own size in the middle of the view's frame - a
/// busy progress bar for assistive technology; stopped, it shows nothing and keeps its room.
/// Design: docs/design/platforms/web/controls.md#indicators
@MainActor
final class WebSpinnerView: WebDOMView {
    private let ring = WebDOMView(tag: "span")

    init() {
        super.init(tag: "div")
        attribute("class", "stateui-indicator")
        writeRole()
        ring.attribute("class", "stateui-activity")
        WebRelay.insert(ring.node, into: node, at: 0)
        setRunning(false)
    }

    override var role: String? { "progressbar" }

    override var holdsItsOwn: Bool { true }

    func setRunning(_ running: Bool) {
        ring.attribute("data-running", running ? "" : nil)
        attribute("aria-busy", running ? "true" : "false")
    }

    /// The ring's color; nil for the page's accent.
    func setTint(_ tint: MemberValue?) {
        style("--stateui-on", WebCSS.color(tint))
    }

    override func release() {
        ring.release()
        super.release()
    }
}
