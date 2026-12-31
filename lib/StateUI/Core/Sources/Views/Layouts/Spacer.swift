// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Room that pushes along its stack: it takes the room the stack's other children leave, shared alike with any
/// other space, and none where nothing is left.
///
///     HStack {
///         Text("Draft")
///         Spacer()
///         Button("Send") { send() }
///     }
///
/// The button stands at the row's far end. A spacer measures as no room of its own, so a stack sized by its
/// children leaves it none; `.preferredWidth` or `.preferredHeight` asks a gap of that length while there is room,
/// `.minimumWidth` or `.minimumHeight` keeps it a gap at least that long, and a length it states along the stack
/// stops it growing. Being room, it may be drawn: `Spacer().background(.blur(.thin))` is the
/// rest of a stack made of a blur, in its box's `.shape`, outlined by `.stroke`. Room that takes only what it is
/// offered is a `Surface`.
///
/// Design: docs/design/host/layout.md#a-spacer
public struct Spacer: ElementView, BorderElement, SpacerProperties {
    /// The node this space describes.
    public var node: Node

    /// Room that pushes.
    public init() {
        node = Node(contract: SpacerContract.self)
    }
}

/// `Spacer`'s own properties, shared by the spacer and its `Style<Spacer>`.
public protocol SpacerProperties: PropertyContainer {}

extension SpacerProperties {
    /// The width the spacer asks along a row and keeps while the row has room: a row measured by its children
    /// counts it, the spacer grows from it, and short of room gives it back - down to its least width - before any
    /// words in the row yield.
    ///
    ///     HStack {
    ///         Text("Draft")
    ///         Spacer().preferredWidth(24)
    ///         Button("Send") { send() }
    ///     }
    public func preferredWidth(_ value: Double) -> Modified {
        setValue(SpacerContract.preferredWidth, value)
    }

    /// The height the spacer asks along a column and keeps while the column has room, as `preferredWidth` along a
    /// row.
    public func preferredHeight(_ value: Double) -> Modified {
        setValue(SpacerContract.preferredHeight, value)
    }
}

extension Spacer {
    /// `preferredWidth` from a state, `$x`: the host animates the property to each new value, and no view is
    /// rebuilt for it.
    public func preferredWidth(_ state: Binding<Double>) -> Modified {
        twin(SpacerContract.preferredWidth, by: state)
    }

    /// `preferredHeight` from a state, `$x`: the host animates the property to each new value, and no view is
    /// rebuilt for it.
    public func preferredHeight(_ state: Binding<Double>) -> Modified {
        twin(SpacerContract.preferredHeight, by: state)
    }
}
