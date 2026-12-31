// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WinUIRegistrations {
    /// A Toolbar standing in content: a panel holding the row of command bars a page's foot stands, which wears the
    /// ground and the color the toolbar is given. Its groups reach it as its children are arranged
    /// (`WinUIElement.arrangeChildren`).
    static func toolbars(_ registry: Registry<WinUIView>) {
        registry.add(ToolbarContract.self, create: { _ in WinUIToolbarView() }) { bar in
            bar.applies(BarElementContract.barBackground, BarElementContract.barForegroundColor) { view, values in
                view.bar.wear(
                    background: values[BarElementContract.barBackground]?.memberValue,
                    foreground: values[BarElementContract.barForegroundColor]?.memberValue)
            }
        }
    }
}
