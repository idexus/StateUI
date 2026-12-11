// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension StyleKey where Target == Button {
    /// The look of a workspace panel's `…` menu button: plain - no frame on any platform, no background at rest,
    /// one under the pointer, its glyph in the platform's words color. A style filed under this key stands over that
    /// look member by member; the style every button of the application wears does not reach it.
    ///
    ///     Style<Button>(.panelMenu).textColor(.white).background(.purple)
    public static var panelMenu: Self { Self("PanelMenu") }

    /// The look of the button choosing the panel a narrow workspace shows: plain, a style filed under this key
    /// standing over it. The style every button of the application wears does not reach it.
    public static var panelPicker: Self { Self("PanelPicker") }

    /// The look of a button `panelToolbar` puts in a panel's header that asks for no style of its own: plain, a
    /// style filed under this key standing over it. The style every button of the application wears does not reach
    /// it.
    public static var panelTool: Self { Self("PanelTool") }

    /// The look of the button standing for a panel's tabs where they do not fit its header: plain, its words in
    /// the font of the shown tab's title (`panelSelectedTabTitle`) and its picture as large as the tabs'
    /// (`panelTabIcon`), a style filed under this key standing over all of it.
    ///
    ///     Style<Button>(.panelTabPicker).textColor(Palette.accent)
    public static var panelTabPicker: Self { Self("PanelTabPicker") }
}

extension StyleKey where Target == Toggle {
    /// The look of a toggle `panelToolbar` puts in a panel's header as a button that stays pressed, asking for no
    /// style of its own: plain as the panel's tools - no frame, no background at rest or while on, a faint one under
    /// the pointer - its state its picture's, a padlock shut or open; a style filed under this key standing over it,
    /// a background while on too.
    ///
    ///     Style<Toggle>(.panelTool).controlState(.on) { $0.background(.accent.opacity(0.2)) }
    public static var panelTool: Self { Self("PanelTool") }
}

extension StyleKey where Target == Surface {
    /// The ground and outline of every workspace panel: a quiet gray with a hairline - a style filed under this key
    /// standing over it. The panel's shape is the workspace's `panelShape`.
    ///
    ///     Style<Surface>(.panel).background(.white).stroke(.lightGray)
    public static var panel: Self { Self("WorkspacePanel") }

    /// The ground under a workspace panel's header while the panel's content reaches under it (the content's
    /// `.ignoresSafeArea(.top)`): the panel's own ground - its `.panel` style's background - a style filed under this
    /// key standing over it.
    ///
    ///     Style<Surface>(.panelHeader).background(.blur(.thin))
    public static var panelHeader: Self { Self("WorkspacePanelHeader") }

    /// The line at the foot of a panel's header's ground while rows pass under it: the panel's outline color, which
    /// `.panel`'s stroke writes.
    static var panelHeaderEdge: Self { Self("WorkspacePanelHeaderEdge") }
}

extension StyleKey where Target == Stack {
    /// The box of a tab a panel does not show: its padding, ground and shape - clear - a style filed under this
    /// key standing over it.
    public static var panelTab: Self { Self("WorkspaceTab") }

    /// The box of the tab a panel shows: a faint rounded ground, a style filed under this key standing over it.
    ///
    ///     Style<Stack>(.panelSelectedTab).background(.accent).shape(.capsule)
    public static var panelSelectedTab: Self { Self("WorkspaceSelectedTab") }
}

extension StyleKey where Target == Text {
    /// The words of a tab a panel does not show: dimmed, a style filed under this key standing over it.
    public static var panelTabTitle: Self { Self("WorkspaceTabTitle") }

    /// The words of the tab a panel shows: semibold, a style filed under this key standing over it.
    ///
    ///     Style<Text>(.panelSelectedTabTitle).textColor(.white).font(.size(13))
    public static var panelSelectedTabTitle: Self { Self("WorkspaceSelectedTabTitle") }
}

extension StyleKey where Target == Image {
    /// The picture beside a tab's words: 16 points square, a style filed under this key standing over it.
    public static var panelTabIcon: Self { Self("WorkspaceTabIcon") }
}

/// The library's own look for the keys its controls ask by: its buttons plain - no frame on any platform, no
/// background at rest, a faint one under the pointer, a little more while pressed - its panels a quiet gray, its
/// tabs clear but the one shown.
/// Design: docs/design/views/styles.md#precedence
@MainActor
enum LibraryStyles {
    static let sheet = StyleSheet {
        pressedFainter(plainStyle(for: StyleKey<Button>.panelMenu)).iconSize(toolIconSize)
        pressedFainter(plainStyle(for: StyleKey<Button>.panelPicker)).iconSize(toolIconSize)
        pressedFainter(plainStyle(for: StyleKey<Button>.panelTool)).iconSize(toolIconSize)
        pressedFainter(plainStyle(for: StyleKey<Button>.panelTabPicker))
        plainStyle(for: StyleKey<Toggle>.panelTool).iconSize(toolIconSize)
        Style<Surface>(.panel)
            .background(Color(light: Color(hex: 0xF5F5F7), dark: Color(hex: 0x2A2A2D)))
            .stroke(Color(light: Color(hex: 0xD1D1D6), dark: Color(hex: 0x3A3A3C)))
            .lineWidth(1)
        Style<Stack>(.panelTab)
            .padding(horizontal: 10, vertical: 5)
            .background(.transparent)
            .shape(.roundedRectangle(6))
        Style<Stack>(.panelSelectedTab)
            .padding(horizontal: 10, vertical: 5)
            .background(Color(light: Color(hex: 0x000000, opacity: 0.07), dark: Color(hex: 0xFFFFFF, opacity: 0.1)))
            .shape(.roundedRectangle(6))
        Style<Text>(.panelTabTitle).font(.weight(.regular)).textColor(.text.opacity(0.65))
        Style<Text>(.panelSelectedTabTitle).font(.weight(.semibold)).opacity(1)
        Style<Image>(.panelTabIcon).width(16).height(16)
    }

    /// The square a panel's tools, its `…` and its picker stand their glyphs in: the size macOS draws a tool's symbol
    /// at, so every platform's tools stand alike beside the panel's tabs.
    static let toolIconSize = 15.0

    /// The plain look under `key`, a button's or a toggle's button's alike: its words in the platform's words color,
    /// no frame, no background at rest, a faint one under the pointer.
    private static func plainStyle<Target: TextualElement & BorderElement & VisualElement>(
        for key: StyleKey<Target>
    ) -> Style<Target> {
        Style<Target>(key)
            .textColor(.text)
            .background(.transparent)
            .lineWidth(0)
            .shape(.roundedRectangle(5))
            .controlState(.hovered) { $0.background(Color(light: Color(hex: 0x000000, opacity: 0.06), dark: Color(hex: 0xFFFFFF, opacity: 0.08))) }
    }

    /// `style` a little darker again while pressed - a button's, which hears its press; a toggle's turn shows in its
    /// picture.
    private static func pressedFainter(_ style: Style<Button>) -> Style<Button> {
        style.controlState(.pressed) { $0.background(Color(light: Color(hex: 0x000000, opacity: 0.12), dark: Color(hex: 0xFFFFFF, opacity: 0.14))) }
    }
}
