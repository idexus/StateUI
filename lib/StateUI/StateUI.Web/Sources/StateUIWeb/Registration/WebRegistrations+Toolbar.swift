// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WebRegistrations {
    /// A Toolbar standing in content: the bar a page's foot stands, as a view, wearing the bar's look it is given.
    /// Its groups reach it as its children are arranged (`WebElement.arrangeChildren`).
    static func toolbars(_ registry: Registry<WebDOMView>) {
        registry.add(ToolbarContract.self, create: { _ in WebBottomToolbar(standsInContent: true) }) { bar in
            bar.applies(BarElementContract.barButtonStyle, BarElementContract.barGroupSpacing) { view, values in
                view.wear(
                    values[BarElementContract.barButtonStyle] ?? .automatic,
                    groupSpacing: values[BarElementContract.barGroupSpacing])
            }
            bar.applies(BarElementContract.barBackground, BarElementContract.barForegroundColor) { view, values in
                view.wear(
                    material: HostMaterial(values[BarElementContract.barBackground]?.memberValue),
                    foreground: values[BarElementContract.barForegroundColor]?.memberValue)
            }
        }
    }
}
