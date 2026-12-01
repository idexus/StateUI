// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension StyleKey where Target == Button {
    /// The look of a workspace panel's `…` menu button: the platform's own until the application files a style under
    /// this key. The style every button of the application wears does not reach it.
    ///
    ///     Style<Button>(.panelMenu).textColor(.white).background(.purple)
    public static var panelMenu: Self { Self("PanelMenu") }

    /// The look of the button choosing the panel a narrow workspace shows: the platform's own until the application
    /// files a style under this key. The style every button of the application wears does not reach it.
    public static var panelPicker: Self { Self("PanelPicker") }
}
