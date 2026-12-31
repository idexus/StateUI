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

    /// The look of every item on its bars - a button, a toggle, a menu, a search field: on glass, plain or rounded.
    /// Web bars and a Mac's `Toolbar` in content take each look. On iPhone and iPad a `Toolbar` takes plain and glass.
    ///
    ///     .barItemLook(.plain)
    ///
    /// On an arrangement of pages it is both bars', the top's and the foot's; `.barItemLook(_:at:)` is one's alone.
    public func barItemLook(_ value: BarItemLook) -> Modified {
        onItsBars {
            $0.setValue(BarElementContract.barItemLook, value)
        } foot: {
            $0.setValue(BottomBarElementContract.bottomBarItemLook, value)
        }
    }

    /// The room between the bar's groups - an item standing alone is a
    /// group of its own - and its own buttons, where the host draws the bar
    /// itself: the Web. Native bars keep their platform's room.
    ///
    ///     .barGroupSpacing(12)
    ///
    /// On an arrangement of pages it is both bars', the top's and the foot's; `.barGroupSpacing(_:at:)` is one's alone.
    public func barGroupSpacing(_ value: Double) -> Modified {
        onItsBars {
            $0.setValue(BarElementContract.barGroupSpacing, value)
        } foot: {
            $0.setValue(BottomBarElementContract.bottomBarGroupSpacing, value)
        }
    }

    /// The color of what stands on the bar: the title and the native
    /// navigation and toolbar affordances. Destructive actions keep the
    /// platform's warning color.
    public func barForegroundColor(_ value: Color) -> Modified {
        setValue(BarElementContract.barForegroundColor, value)
    }
}

extension BarElement {
    /// Says a word of every bar this element has: `top` of its bar, and `foot` where its pages have one at their foot too -
    /// told by its contract, so the same word means the same in an extension on any `BarElement`.
    private func onItsBars(_ top: (AnyView) -> AnyView, foot: (AnyView) -> AnyView) -> Modified {
        modified { node in
            let said = top(AnyView(node: node))
            node = node.writtenContract?.wears(BottomBarElementContract.self) == true ? foot(said).node : said.node
        }
    }
}

// A style takes a bar's look as values alone: a state is an element's to follow.
extension BarElement where Self: VisualElement {
    /// The bar's color from a state, `$x`: the host animates it to each new value.
    public func barBackground(_ state: Binding<Color>) -> Modified {
        twin(BarElementContract.barBackground, carrying: state)
    }

    /// The bar's material from a state, `$x`: the host shows each new material as it stands.
    public func barBackground(_ state: Binding<Material>) -> Modified {
        twin(BarElementContract.barBackground, by: state)
    }

    /// `barItemLook` from a state, `$x`: the host shows each new look as it stands.
    public func barItemLook(_ state: Binding<BarItemLook>) -> Modified {
        onItsBars {
            $0.twin(BarElementContract.barItemLook, by: state)
        } foot: {
            $0.twin(BottomBarElementContract.bottomBarItemLook, by: state)
        }
    }

    /// `barGroupSpacing` from a state, `$x`: the host sets each new room, and no view is rebuilt for it.
    public func barGroupSpacing(_ state: Binding<Double>) -> Modified {
        onItsBars {
            $0.twin(BarElementContract.barGroupSpacing, by: state)
        } foot: {
            $0.twin(BottomBarElementContract.bottomBarGroupSpacing, by: state)
        }
    }

    /// `barForegroundColor` from a state, `$x`: the host animates the color to each new value.
    public func barForegroundColor(_ state: Binding<Color>) -> Modified {
        twin(BarElementContract.barForegroundColor, by: state)
    }
}
