// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The look of the bar over what an arrangement shows. It belongs to the
/// arrangement and looks the same whichever page shows; what the bar says -
/// a title, a view in its place, its actions - each page says of itself,
/// `.pageTitle(folder.name)`.
///
/// Declared on a window's page, it is the whole window's bar; an arrangement
/// further in stands in its place, one value at a time, while it is shown:
///
///     SidebarView {
///         MenuPage()
///     } detail: {
///         NavigationStack($path) { … } destination: { route in … }
///             .barBackground(.cornflowerBlue)
///     }
///     .showsSidebar($showsMenu)
///     .barForegroundColor(.white)
///
/// A sidebar view's bar is both its panes': a sidebar with a bar of its own
/// wears what its sidebar view declares, and nothing from around it. A sheet
/// has no bar of its own: a stack in it brings one, in the look of the bar
/// over the view presenting the sheet unless it declares its own.
public protocol BarElement: PropertyContainer {}

extension BarElement {
    /// What the bar is made of - a color, a gradient, a blur or glass. A
    /// platform that blurs nothing behind its bars shows a blur as its color.
    ///
    ///     NavigationStack($path) {
    ///         HomePage()
    ///     } destination: { route in
    ///         DetailPage(route)
    ///     }
    ///     .barBackground(.blur(.thin))
    ///
    /// Leave it unwritten to retain the native material and appearance.
    public func barBackground(_ value: Material) -> Modified {
        setValue(BarElementContract.barBackground, value)
    }

    /// The bar in one color.
    public func barBackground(_ value: Color) -> Modified {
        barBackground(.color(value))
    }

    /// The bar in a gradient.
    public func barBackground(_ value: Brush) -> Modified {
        barBackground(.gradient(value))
    }

    /// The bar's color from a state, `$x`: the host animates it to each new value.
    public func barBackground(_ state: Binding<Color>) -> Modified {
        twin(BarElementContract.barBackground, carrying: state)
    }

    /// The bar's material from a state, `$x`: the host shows each new material as it stands.
    public func barBackground(_ state: Binding<Material>) -> Modified {
        twin(BarElementContract.barBackground, by: state)
    }

    /// `barButtonStyle` from a state, `$x`: the host shows each new look as it stands.
    public func barButtonStyle(_ state: Binding<BarButtonStyle>) -> Modified {
        twin(BarElementContract.barButtonStyle, by: state)
    }

    /// `barGroupSpacing` from a state, `$x`: the host sets each new room, and no view is rebuilt for it.
    public func barGroupSpacing(_ state: Binding<Double>) -> Modified {
        twin(BarElementContract.barGroupSpacing, by: state)
    }

    /// `barScrollEdge` from a state, `$x`: the host shows each new edge as it stands.
    public func barScrollEdge(_ state: Binding<ScrollEdgeTreatment>) -> Modified {
        twin(BarElementContract.barScrollEdge, by: state)
    }

    /// `barForegroundColor` from a state, `$x`: the host animates the color to each new value.
    public func barForegroundColor(_ state: Binding<Color>) -> Modified {
        twin(BarElementContract.barForegroundColor, by: state)
    }

    /// How the bar's buttons stand where the host draws them itself - the
    /// Web: `.glass`, `.plain`, `.rounded`, or the platform's own,
    /// `.automatic`, unless said - the look the bar's actions' style
    /// (`.toolbarButton`) writes over. Native bars keep their platform's buttons.
    ///
    ///     .barButtonStyle(.plain)
    public func barButtonStyle(_ value: BarButtonStyle) -> Modified {
        setValue(BarElementContract.barButtonStyle, value)
    }

    /// The room between the bar's groups - an item standing alone is a
    /// group of its own - and its own buttons, where the host draws the bar
    /// itself: the Web. Native bars keep their platform's room.
    ///
    ///     .barGroupSpacing(12)
    public func barGroupSpacing(_ value: Double) -> Modified {
        setValue(BarElementContract.barGroupSpacing, value)
    }

    /// How what scrolls under the bar shows at its edge: `.automatic` unless said - the platform's own, and where
    /// it draws none a blur that shows only while something passes under the bar - `.hard`, the rows cut off at the
    /// bar on every platform, or `.none`.
    ///
    ///     .barScrollEdge(.hard)
    public func barScrollEdge(_ value: ScrollEdgeTreatment) -> Modified {
        setValue(BarElementContract.barScrollEdge, value)
    }

    /// The color of what stands on the bar: the title and the native
    /// navigation and toolbar affordances. Destructive actions keep the
    /// platform's warning color.
    public func barForegroundColor(_ value: Color) -> Modified {
        setValue(BarElementContract.barForegroundColor, value)
    }
}
