// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The room it is offered, made of a material - a color, a gradient, a blur of what lies behind it, or the
/// platform's glass - or clear, in its box's shape and outlined where it says so.
///
///     ZStack {
///         Surface(.blur(.regular))
///             .shape(.roundedRectangle(16))
///
///         Text("Over the blur")
///     }
///     .height(120)
///
/// A surface takes the room it is offered - a `ZStack`'s, a grid's cell, a page, the width of a column - and along
/// a stack only the length it states: `Surface(.gray).height(1)` is a rule, and a surface stating none stands 0 long
/// there. Room that pushes along a stack is a `Spacer`. What a surface is made of is its background, which the
/// platform draws as a layout's: a blur or glass where it has one, the material's own color where it has none; a
/// later `background` value replaces a value it was made of, and a surface made of a state keeps showing the state. A clear `Surface()` still takes a tap - a region for a gesture.
///
/// A figure - its line dashed or joined, its corners rounded one by one - is a `Rectangle` or another shape.
///
/// Design: docs/design/host/layout.md#a-surface
public struct Surface: ElementView, BorderElement {
    /// The node this surface describes.
    public var node: Node

    /// A clear surface that takes the room it is given and accepts gestures.
    public init() {
        node = Node(contract: SurfaceContract.self)
    }

    /// A surface made of `material`; a `Material(light:dark:)` follows the theme.
    public init(_ material: Material) {
        self = Surface().setValue(BackgroundElementContract.background, material)
    }

    /// A surface of one color; a `Color(light:dark:)` follows the theme.
    public init(_ color: Color) {
        self.init(Material.color(color))
    }

    /// A surface painted with a gradient.
    public init(_ brush: Brush) {
        self.init(Material.gradient(brush))
    }

    /// A surface whose color follows a state, `$x`: the host animates it to each new color, and no view is rebuilt for
    /// it.
    public init(_ state: Binding<Color>) {
        self = Surface().twin(BackgroundElementContract.background, carrying: state)
    }

    /// A surface whose material follows a state, `$x`: the host shows each new material as it stands, and no view is
    /// rebuilt for it.
    public init(_ state: Binding<Material>) {
        self = Surface().twin(BackgroundElementContract.background, by: state)
    }
}
