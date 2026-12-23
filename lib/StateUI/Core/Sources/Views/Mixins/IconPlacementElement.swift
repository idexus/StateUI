// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An element standing its picture beside its words - a button: which side it stands on, how far from them, and the
/// square it stands in.
///
///     Button("Surprise me") { surprise() }
///         .icon("nav_surprise.png")
///         .iconSide(.start)
///         .iconSpacing(8)
public protocol IconPlacementElement: PropertyContainer {}

extension IconPlacementElement {
    /// Which side of the words the picture stands on: `.automatic`, the default, before them, on the side a line of text
    /// starts from, as `.start` says it - both follow the layout direction.
    public func iconSide(_ value: IconSide) -> Modified {
        setValue(IconPlacementElementContract.iconSide, value)
    }

    /// The gap between the picture and the words, in device units.
    public func iconSpacing(_ value: Double) -> Modified {
        setValue(IconPlacementElementContract.iconSpacing, value)
    }

    /// The side of the square the picture stands in, in points: a platform's glyph is drawn to fit it and a picture is
    /// fitted in it as its content mode says; the platform's own size unless set.
    ///
    ///     Button("Save") { save() }.icon(.download).shows(.iconOnly).iconSize(14)
    public func iconSize(_ value: Double) -> Modified {
        precondition(value > 0 && value.isFinite, "an icon's size is a finite number of points above nought")
        return setValue(IconPlacementElementContract.iconSize, value)
    }
}

extension IconPlacementElement where Self: VisualElement {
    /// `iconSide` from a state, `$x`: the host sets each new value as it stands, and no view is rebuilt for it.
    public func iconSide(_ state: Binding<IconSide>) -> Modified {
        twin(IconPlacementElementContract.iconSide, by: state)
    }

    /// `iconSpacing` from a state, `$x`: the host animates the property to each new value, and no view is rebuilt
    /// for it.
    public func iconSpacing(_ state: Binding<Double>) -> Modified {
        twin(IconPlacementElementContract.iconSpacing, by: state)
    }

    /// `iconSize` from a state, `$x`: the host sets each new value as it stands, and no view is rebuilt for it.
    public func iconSize(_ state: Binding<Double>) -> Modified {
        twin(IconPlacementElementContract.iconSize, by: state)
    }
}
