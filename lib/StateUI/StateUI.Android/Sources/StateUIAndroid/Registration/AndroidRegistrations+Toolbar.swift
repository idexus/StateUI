// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AndroidRegistrations {
    /// A Toolbar standing in content: Android's toolbar, the bar a page's foot stands, as a view its layout
    /// measures. Its actions take their words' theme from the color it is made with, as a stack's bar does; its
    /// groups reach it as its children are arranged (`AndroidElement.arrangeChildren`).
    static func toolbars(_ registry: Registry<AndroidView>) {
        registry.add(ToolbarContract.self, create: { reports in
            let painted = HostMaterial(reports.made?.properties[BarElementContract.barBackground.token]).painted
            return AndroidBarView(words: AndroidBarView.Words(on: painted), standsInContent: true)
        }, members: { bar in
            bar.property(BarElementContract.barBackground) { view, material in
                view.wear(background: HostMaterial(material?.memberValue).painted)
            }
        })
    }
}
