// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension UIKitRegistrations {
    /// A Toolbar standing in content: a toolbar of UIKit's own, wearing the bar's look it is given. Its groups reach
    /// it as its children are arranged (`UIKitElement.arrangeChildren`).
    static func toolbars(_ registry: Registry<UIView>) {
        registry.add(ToolbarContract.self, create: { _ in UIKitToolbarView() }) { bar in
            bar.applies(BarElementContract.barButtonStyle) { view, values in
                view.wear(buttonStyle: values[BarElementContract.barButtonStyle] ?? .automatic)
            }
            bar.applies(BarElementContract.barBackground, BarElementContract.barForegroundColor) { view, values in
                view.wear(
                    material: HostMaterial(values[BarElementContract.barBackground]?.memberValue),
                    foreground: values[BarElementContract.barForegroundColor].flatMap { UIColor(stateUI: $0.memberValue) })
            }
        }
    }
}
#endif
