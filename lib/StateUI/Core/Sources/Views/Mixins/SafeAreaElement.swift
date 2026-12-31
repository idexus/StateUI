// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An element that may run under what stands over its page - a layout, a `ScrollView`, an `ItemsView`.
///
///     ScrollView { notes }.ignoresSafeArea(.all)
public protocol SafeAreaElement: PropertyContainer {}

extension SafeAreaElement {
    /// The edges on which this view runs under what stands over it - its page's bars, an inset, a notch, the home
    /// indicator, the on-screen keyboard; on the others it stands clear of them.
    ///
    ///     ScrollView { notes }.ignoresSafeArea(.all)     // its rows scroll under the bars
    ///     Grid { … }.ignoresSafeArea([.start, .top])
    ///
    /// A page's own content, or the view an inset stands on, is the one that runs under them; a view deeper in stands
    /// where its layout puts it, and one with nothing over it changes nothing. A scroller running under them keeps its
    /// first and last content clear. A header meant to reach the top edge wants `.top`: its content then sits where
    /// its padding says.
    public func ignoresSafeArea(_ edges: SafeAreaEdges) -> Modified {
        setValue(SafeAreaElementContract.ignoresSafeArea, edges)
    }
}

extension SafeAreaElement where Self: VisualElement {
    /// `ignoresSafeArea` from a state, `$x`: the host sets each new value as it stands, and no view is rebuilt for it.
    public func ignoresSafeArea(_ state: Binding<SafeAreaEdges>) -> Modified {
        twin(SafeAreaElementContract.ignoresSafeArea, carrying: state)
    }
}
