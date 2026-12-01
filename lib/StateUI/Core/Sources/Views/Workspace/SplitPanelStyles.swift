// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension StyleKey where Target == Button {
    /// The look of a workspace panel's `…` menu button: plain - no frame on any platform, no background at rest,
    /// one under the pointer - until the application files a style under this key. The style every button of the application wears does not
    /// reach it.
    ///
    ///     Style<Button>(.panelMenu).textColor(.white).background(.purple)
    public static var panelMenu: Self { Self("PanelMenu") }

    /// The look of the button choosing the panel a narrow workspace shows: plain until the application files a style
    /// under this key. The style every button of the application wears does not reach it.
    public static var panelPicker: Self { Self("PanelPicker") }

    /// The look of a button `panelToolbar` puts in a panel's header that asks for no style of its own: plain until
    /// the application files a style under this key. The style every button of the application wears does not reach
    /// it.
    public static var panelTool: Self { Self("PanelTool") }
}

/// The library's own look for the keys its controls ask by: plain - no frame on any platform, no background at
/// rest, a faint one under the pointer, a little more while pressed.
/// Design: docs/design/views/styles.md#precedence
@MainActor
enum LibraryStyles {
    static let sheet = StyleSheet {
        plainStyle(for: .panelMenu)
        plainStyle(for: .panelPicker)
        plainStyle(for: .panelTool)
    }

    private static func plainStyle(for key: StyleKey<Button>) -> Style<Button> {
        Style<Button>(key)
            .background(.transparent)
            .lineWidth(0)
            .shape(.roundedRectangle(5))
            .controlState(.hovered) { $0.background(Color(light: Color(hex: 0x000000, opacity: 0.06), dark: Color(hex: 0xFFFFFF, opacity: 0.08))) }
            .controlState(.pressed) { $0.background(Color(light: Color(hex: 0x000000, opacity: 0.12), dark: Color(hex: 0xFFFFFF, opacity: 0.14))) }
    }
}
