// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The look of one of the two bars its pages have, the one at the top or the one at the foot: what an arrangement of
/// pages wears - a stack, tabs, a sidebar view. A word with no edge, `BarElement`'s own, is both bars'; one with an edge
/// is that bar's alone, and of two said of one bar the later stands:
///
///     NavigationStack($path) {
///         HomePage()
///     } destination: { route in
///         DetailPage(route)
///     }
///     .barItemLook(.plain)
///     .barItemLook(.glass, at: .bottom)
///
/// A `Toolbar` among views is one bar, and takes no edge.
public protocol BottomBarElement: BarElement {}

extension BottomBarElement {
    /// The look of the items on the bar at `edge` of its pages alone.
    ///
    ///     .barItemLook(.glass, at: .bottom)
    public func barItemLook(_ value: BarItemLook, at edge: ToolbarEdge) -> Modified {
        switch edge {
        case .top: setValue(BarElementContract.barItemLook, value)
        case .bottom: setValue(BottomBarElementContract.bottomBarItemLook, value)
        }
    }

    /// The room between the groups of the bar at `edge` of its pages alone.
    ///
    ///     .barGroupSpacing(12, at: .bottom)
    public func barGroupSpacing(_ value: Double, at edge: ToolbarEdge) -> Modified {
        switch edge {
        case .top: setValue(BarElementContract.barGroupSpacing, value)
        case .bottom: setValue(BottomBarElementContract.bottomBarGroupSpacing, value)
        }
    }
}

extension BottomBarElement where Self: VisualElement {
    /// `barItemLook(_:at:)` from a state, `$x`: the host shows each new look as it stands.
    public func barItemLook(_ state: Binding<BarItemLook>, at edge: ToolbarEdge) -> Modified {
        switch edge {
        case .top: twin(BarElementContract.barItemLook, by: state)
        case .bottom: twin(BottomBarElementContract.bottomBarItemLook, by: state)
        }
    }

    /// `barGroupSpacing(_:at:)` from a state, `$x`: the host sets each new room, and no view is rebuilt for it.
    public func barGroupSpacing(_ state: Binding<Double>, at edge: ToolbarEdge) -> Modified {
        switch edge {
        case .top: twin(BarElementContract.barGroupSpacing, by: state)
        case .bottom: twin(BottomBarElementContract.bottomBarGroupSpacing, by: state)
        }
    }
}
