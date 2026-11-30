// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What the GTK host moves frame by frame: the host layer's surface (`TravelingProperties`), less what GTK paints only
/// at rest, which arrives at once.
/// Design: docs/design/platforms/gtk/motion.md#what-moves
@MainActor
enum GTKTravelingProperties {
    /// Whether the host moves `property` on an element of `type`.
    static func presents(_ property: PropertyKey, on type: NodeType) -> Bool {
        !paintsOnlyAtRest(property, on: type) && TravelingProperties.presents(property, on: type)
    }

    /// Whether GTK paints `property` of an element of `type` only at rest - a class a value, or what the desktop
    /// keeps - which a state animated on it shows where the movement lands; any other member follows it.
    static func paintsOnlyAtRest(_ property: PropertyKey, on type: NodeType) -> Bool {
        (classPainted.contains(property) && !drawsItsOwnBox.contains(type)) || atRest[type]?.contains(property) == true
    }

    /// What a class of the host's style sheet paints on every widget but a layout's - its background, its room, its
    /// accent - a class a value, which a value on its way would add every frame.
    static let classPainted: Set<PropertyKey> = [.background, .padding, .tint]

    /// What draws its own box in its snapshot - a layout's, a page arrangement's - which moves frame by frame.
    static let drawsItsOwnBox: Set<NodeType> = [
        .vStack, .hStack, .zStack, .grid, .motionLayout, .scrollView, .itemsView,
        .tabView, .sidebarView, .navigationStack,
    ]

    /// What else a class paints on one kind of widget, and a window's place and size, which the desktop keeps.
    static let atRest: [NodeType: Set<PropertyKey>] = [
        .button: [BorderElementContract.stroke.token, BorderElementContract.lineWidth.token, .shape],
        .textField: [.fontSize, .textColor, .placeholderColor],
        .searchField: [.fontSize, .textColor, .placeholderColor],
        .textEditor: [.fontSize, .textColor, .placeholderColor],
        .picker: [.fontSize, .textColor],
        .datePicker: [.fontSize, .textColor],
        .timePicker: [.fontSize, .textColor],
        .navigationStack: [.barBackground, .barForegroundColor],
        .tabView: [.barBackground, .barForegroundColor],
        .sidebarView: [.barBackground, .barForegroundColor],
        .window: [.x, .y, WindowContract.width.token, WindowContract.height.token],
    ]
}
