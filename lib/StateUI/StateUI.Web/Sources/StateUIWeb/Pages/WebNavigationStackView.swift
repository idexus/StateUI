// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A NavigationStack: its pages one over another in one cell, the top one shown - those beneath kept, as they
/// stood, scrolled where the user left them - a page pushed arriving and one popped back to returning.
/// Design: docs/design/platforms/web/pages.md#a-stack
@MainActor
final class WebNavigationStackView: WebLayoutView {
    /// The pages, bottom first, as last shown.
    private var pages: [WebDOMView] = []

    init() {
        super.init(arrangement: .single)
        attribute("class", "stateui-stack")
    }

    /// A stack keeps the page popped as it leaves, standing out over the page it goes back to until its release.
    override var keepsLeaving: Bool { true }

    /// Stands the pages in the cell, the top one alone shown: one pushed arrives, one popped back to returns, as
    /// the host layer says the path changed (`StackPathChange`) - and those `leaving` stand over them as they go,
    /// opaque.
    /// Design: docs/design/platforms/web/pages.md#a-page-leaving
    func show(
        _ pages: [WebDOMView], leaving: [(mount: UInt64, view: WebDOMView)] = [], presented: [UInt64] = []
    ) {
        let change = StackPathChange.of(from: self.pages, to: pages, same: ===)
        let returning = if case .pop? = change { true } else { false }
        for (_, page) in leaving {
            page.attribute("data-arriving", nil)
            page.attribute("data-returning", nil)
            page.attribute("data-leaving", "")
        }
        setItems(pages.map { ($0, { LayoutValues() }) }, leaving: leaving, presented: presented)
        for (index, page) in pages.enumerated() {
            let top = index == pages.count - 1
            page.attribute("data-covered", top ? nil : "")
            // The same pages again - a page leaving arranged anew - keep the move they set out on.
            guard change != nil else { continue }
            page.attribute("data-arriving", top && change == .push ? "" : nil)
            page.attribute("data-returning", top && returning ? "" : nil)
        }
        self.pages = pages
    }
}
