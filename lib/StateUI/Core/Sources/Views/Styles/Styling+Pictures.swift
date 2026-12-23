// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a style says of the picture of every control of a kind: a control says its own by its `Label`.
// Design: docs/design/views/styles.md#a-picture-said-as-none

extension Styling where Target: IconPlacementElement {
    /// Which side of the words the picture stands on, where the control's own label says none: `.automatic`, the default,
    /// before them, on the side a line of text starts from, as `.start` says it - both follow the layout direction.
    public func iconSide(_ value: IconSide) -> Modified {
        setValue(IconPlacementElementContract.iconSide, value)
    }

    /// The gap between the picture and the words, in device units, where the control's own label says none.
    public func iconSpacing(_ value: Double) -> Modified {
        setValue(IconPlacementElementContract.iconSpacing, value)
    }

    /// The side of the square the picture stands in, in points, where the control's own label says none: a platform's glyph
    /// is drawn to fit it and a picture is fitted in it as its content mode says; the platform's own size unless set.
    public func iconSize(_ value: Double) -> Modified {
        precondition(value > 0 && value.isFinite, "an icon's size is a finite number of points above nought")
        return setValue(IconPlacementElementContract.iconSize, value)
    }
}

extension Styling where Target: ButtonProperties {
    /// The picture of every button, or link, that says none of its own: one of words alone wears it, and one whose label says
    /// a picture, or `nil`, keeps to that.
    ///
    ///     Style<Link>().icon(.link)
    public func icon(_ value: ImageSource) -> Modified {
        setValue(IconElementContract.icon, value)
    }
}
