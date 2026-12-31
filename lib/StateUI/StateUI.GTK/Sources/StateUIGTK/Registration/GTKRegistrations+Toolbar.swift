// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKRegistrations {
    /// A Toolbar standing in content: GNOME's action bar, the bar a page's foot stands, as a view its layout
    /// measures, wearing the color it is given and its ground as a page's header wears its own - a blur or glass
    /// by the paint standing in for it. Its groups reach it as its children are arranged
    /// (`GTKElement.arrangeChildren`).
    static func toolbars(_ registry: Registry<GTKView>) {
        registry.add(ToolbarContract.self, create: { _ in GTKToolbarView() }) { bar in
            bar.applies(BarElementContract.barBackground, BarElementContract.barForegroundColor) { view, values in
                view.wear(
                    background: HostMaterial(values[BarElementContract.barBackground]?.memberValue).painted,
                    foreground: values[BarElementContract.barForegroundColor]?.memberValue)
            }
        }
    }
}
