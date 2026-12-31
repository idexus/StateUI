// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AppKitRegistrations {
    /// A Toolbar standing in content: the strip a page's foot stands, as a view, wearing the bar's look it is given.
    /// Its groups reach it as its children are arranged (`AppKitElement.arrangeChildren`).
    static func toolbars(_ registry: Registry<NSView>) {
        registry.add(ToolbarContract.self, create: { _ in AppKitBottomToolbar() }) { bar in
            bar.property(BarElementContract.barBackground) { view, material in
                view.wear(ground: HostMaterial(material?.memberValue).painted)
            }
            bar.property(BarElementContract.barItemLook) { view, look in
                view.itemLook = look ?? .automatic
            }
        }
    }
}
#endif
