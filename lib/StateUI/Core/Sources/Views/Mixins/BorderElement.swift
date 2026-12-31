// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What an element draws of its own box - a layout's, a scroller's, a
/// button's: the shape its background fills, and an outline on it.
///
///     Button("Save") { save() }
///         .stroke(.cornflowerBlue)
///         .lineWidth(1)
///         .shape(.roundedRectangle(8))
public protocol BorderElement: PropertyContainer {}

extension BorderElement {
    /// The shape the background and the outline follow, and - with `clipsContent` - what the element holds.
    public func shape(_ value: BoxShape) -> Modified {
        setValue(BorderElementContract.shape, value)
    }

    /// What the outline is painted with; nothing is outlined without one.
    public func stroke(_ value: Brush) -> Modified {
        setValue(BorderElementContract.stroke, value)
    }

    /// The outline in one color.
    public func stroke(_ value: Color) -> Modified {
        stroke(.solidColor(value))
    }

    /// How wide the outline is, in device units; one where none is said. Nought draws none, the frame a platform
    /// draws around a button or a text field neither.
    public func lineWidth(_ value: Double) -> Modified {
        setValue(BorderElementContract.lineWidth, value)
    }
}

extension BorderElement where Self: VisualElement {
    /// `stroke` from a color state, `$x`: the host animates the color to each new value, and no view is rebuilt
    /// for it.
    public func stroke(_ state: Binding<Color>) -> Modified {
        twin(BorderElementContract.stroke, carrying: state)
    }

    /// `lineWidth` from a state, `$x`: the host animates the outline to each new width, and no view is
    /// rebuilt for it.
    public func lineWidth(_ state: Binding<Double>) -> Modified {
        twin(BorderElementContract.lineWidth, by: state)
    }
}
