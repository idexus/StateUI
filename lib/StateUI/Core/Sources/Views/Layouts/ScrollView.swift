// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// `ScrollView`'s own properties, shared by the control and its
/// `Style<ScrollView>`.
public protocol ScrollViewProperties: PropertyContainer {}

extension ScrollViewProperties {
    /// The ways it scrolls, if not down - `.horizontal`, `.all` for both. The default is `.vertical`.
    ///
    /// None, `[]`, is for a scroller with nothing to scroll, such as an emptied
    /// list: it goes back to the beginning. To stop the user's hand and leave
    /// the scroller where it stands, write `.ignoresInput(true)` instead.
    public func orientations(_ value: Orientations) -> Modified {
        setValue(ScrollViewContract.orientations, value)
    }

    /// Whether the bar along the bottom is drawn. The bar down the side keeps what it holds.
    public func scrollIndicator(horizontal: ScrollIndicatorVisibility) -> Modified {
        setValue(ScrollViewContract.horizontalScrollIndicator, horizontal)
    }

    /// Whether the bar down the side is drawn. The bar along the bottom keeps what it holds.
    ///
    /// `.never` is what a scroller inside a page of cards usually wants - the
    /// bar says the same thing the content already does.
    public func scrollIndicator(vertical: ScrollIndicatorVisibility) -> Modified {
        setValue(ScrollViewContract.verticalScrollIndicator, vertical)
    }

    /// Whether each bar is drawn: each as its own form sets it.
    public func scrollIndicator(horizontal: ScrollIndicatorVisibility, vertical: ScrollIndicatorVisibility) -> Modified {
        writing {
            $0.setValue(ScrollViewContract.horizontalScrollIndicator, horizontal)
                .setValue(ScrollViewContract.verticalScrollIndicator, vertical)
        }
    }
}

/// A scrollable container.
///
///     ScrollView {
///         VStack { … }
///     }
///     .scrollIndicator(vertical: .never)
///
/// `.padding` is inside the scroller and moves with the content; `.margin` is
/// outside it and stays put. A ScrollView describes every child it holds,
/// whether or not any of them can be seen.
///
/// When a one-axis scroller is nested in another, it owns gestures along its
/// axis and passes a dominant gesture on the disabled axis to the enclosing
/// scroller. A horizontal code listing can therefore live inside a vertical
/// page without interrupting the page's movement.
public struct ScrollView: ElementView, PaddingElement, BorderElement, ScrollViewProperties, FocusElement,
    RefreshElement, SafeAreaElement {
    /// The node this control describes.
    public var node: Node

    /// A scroll view with no content.
    public init() {
        node = Node(contract: ScrollViewContract.self)
    }

    /// A scrollable view around what the closure describes. The closure runs
    /// when the differ reaches the scroller.
    public init<Content: Views>(@ViewBuilder content: @escaping () -> Content) {
        node = Node(contract: ScrollViewContract.self)
        node.producer = { content().nodes }
    }

    /// Where the scroller stands, in device units from the content's top-left
    /// corner, both ways: the host writes the user's scrolling into the state,
    /// and a value written there moves the scroller.
    ///
    ///     @State private var offset = Point.zero
    ///
    ///     ScrollView { VStack { … } }.scrollOffset($offset)
    ///
    ///     Button("Top") { offset = .zero }
    ///
    /// `offset` is where it is going, and `.samples(\.scrollOffset) { … }` reads
    /// where the scroller stands. A write animates under the state's law, and
    /// `$offset.motionChannel?.move(to:_:)` under a law of its own - `.none`
    /// jumps. Handing `$offset` over reads nothing: a body that reads `offset`
    /// renders on every report, and
    /// `.samples(\.scrollOffset, into: $shown, .every(.milliseconds(100)))`
    /// holds a reading to ten a second.
    ///
    /// - Parameter state: the state the offset is carried on.
    /// - Returns: the scroller, moving with that state and reporting into it.
    public func scrollOffset(_ state: Binding<Point>) -> Modified {
        animated(.scrollOffset, by: state)
    }

    /// Runs once the scroller has come to rest: nothing is moving and no finger
    /// is on it.
    ///
    ///     ScrollView { … }.onScrollStopped { load() }
    ///
    /// The moment for work that would show as a hitch during a swipe, and for
    /// carrying the scroller on to the nearest item by writing the offset. It
    /// runs once per movement the user makes - a drag let go, a throw that ran
    /// out, a wheel, a key - and not for one that leaves the offset where it
    /// was, nor for one the application wrote.
    public func onScrollStopped(_ handler: @escaping @MainActor () throws -> Void) -> Modified {
        onEvent(ScrollViewContract.scrollStopped, handler)
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onScrollStopped(policy: GatePolicy, _ handler: @escaping EventHandler) -> Modified {
        onEvent(ScrollViewContract.scrollStopped, policy: policy, handler)
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onScrollStopped(gate: Gate, _ handler: @escaping EventHandler) -> Modified {
        onEvent(ScrollViewContract.scrollStopped, gate: gate, handler)
    }
}

extension ScrollView {
    /// `orientations` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func orientations(_ state: Binding<Orientations>) -> Modified {
        twin(ScrollViewContract.orientations, by: state)
    }

    /// `scrollIndicator(horizontal:)` from a state, `$x`: the host sets each new value as it stands, and no view
    /// is rebuilt for it.
    public func scrollIndicator(horizontal: Binding<ScrollIndicatorVisibility>) -> Modified {
        twin(ScrollViewContract.horizontalScrollIndicator, by: horizontal)
    }

    /// `scrollIndicator(vertical:)` from a state, `$x`: the host sets each new value as it stands, and no view is
    /// rebuilt for it.
    public func scrollIndicator(vertical: Binding<ScrollIndicatorVisibility>) -> Modified {
        twin(ScrollViewContract.verticalScrollIndicator, by: vertical)
    }

    /// Both bars, the bottom's from a state.
    public func scrollIndicator(
        horizontal: Binding<ScrollIndicatorVisibility>, vertical: ScrollIndicatorVisibility
    ) -> Modified {
        writing {
            $0.twin(ScrollViewContract.horizontalScrollIndicator, by: horizontal)
                .setValue(ScrollViewContract.verticalScrollIndicator, vertical)
        }
    }

    /// Both bars, the side's from a state.
    public func scrollIndicator(
        horizontal: ScrollIndicatorVisibility, vertical: Binding<ScrollIndicatorVisibility>
    ) -> Modified {
        writing {
            $0.setValue(ScrollViewContract.horizontalScrollIndicator, horizontal)
                .twin(ScrollViewContract.verticalScrollIndicator, by: vertical)
        }
    }

    /// Both bars, each from a state.
    public func scrollIndicator(
        horizontal: Binding<ScrollIndicatorVisibility>, vertical: Binding<ScrollIndicatorVisibility>
    ) -> Modified {
        writing {
            $0.twin(ScrollViewContract.horizontalScrollIndicator, by: horizontal)
                .twin(ScrollViewContract.verticalScrollIndicator, by: vertical)
        }
    }
}
