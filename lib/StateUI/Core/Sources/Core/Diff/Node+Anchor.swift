// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Design: docs/design/core/identity-and-diffing.md#a-views-anchor

extension NodeType {
    /// What a view presents over others: written on a view keeping no node of its own, its anchor's.
    static let presented: Set<NodeType> = [.sheet, .popover]
}

extension Node {
    /// This node, of a view keeping no node of its own, with `change` written on it: where the view `flips`, what
    /// outlives the branch it shows on its anchor, made as the first of it is written, and the rest on what it builds.
    func writing(_ change: (inout Node) -> Void, flips: Bool) -> Node {
        var node = self
        change(&node)
        if node.type == .anchor {
            node.settle()
        } else if flips, node.outlivesBranches {
            node = node.anchored()
        }
        return node
    }

    /// Whether a view of this type may build one root or another while it stands: an `if/else`, a view of any type,
    /// or a view whose body is one, told by its type.
    static func flips<Shown: View>(_ shown: Shown.Type) -> Bool {
        if let flipping = shown as? any Flipping.Type { return flipping.flips }
        if shown is any ElementView.Type || Shown.Body.self is Never.Type { return false }
        return flips(Shown.Body.self)
    }

    /// Whether anything written here outlives the branch a view shows.
    var outlivesBranches: Bool {
        !watches.isEmpty || !created.isEmpty || !destroying.isEmpty || !hostEvents.isEmpty
            || children.contains { NodeType.presented.contains($0.type) }
    }

    /// An anchor holding this node, taking what of it outlives a branch and the environments it provides; the node
    /// keeps its identity, and the anchor stands under one made from it.
    private func anchored() -> Node {
        var held = self
        var anchor = Node(contract: AnchorContract.self)
        anchor.keep(outliving: &held)
        anchor.children = [held] + held.children.filter { NodeType.presented.contains($0.type) }
        anchor.children[0].children.removeAll { NodeType.presented.contains($0.type) }
        if let identity = held.identity { anchor.identifyHeld(identity) }
        return anchor
    }

    /// Gives `identity` - an identity written on the view, or an anchor's made from one - to the view this anchor
    /// holds, and stands the anchor under one made from it: an id finds the view it is written on, and the anchor
    /// is matched among its siblings by it.
    /// Design: docs/design/core/identity-and-diffing.md#a-views-anchor
    mutating func identifyHeld(_ identity: ElementIdentity) {
        let held = (identity.value.base as? AnchorIdentity)?.held ?? identity
        children[0].identity = held
        self.identity = ElementIdentity(AnyHashable(AnchorIdentity(held: held)))
    }

    /// Takes from `node` what an anchor keeps: what outlives a branch, and the environments provided on the view.
    private mutating func keep(outliving node: inout Node) {
        swap(&watches, &node.watches)
        swap(&created, &node.created)
        swap(&destroying, &node.destroying)
        swap(&hostEvents, &node.hostEvents)
        swap(&environments, &node.environments)
    }

    /// This anchor keeping what outlives a branch and its environments; the rest written on it - an identity
    /// included - lands on what it holds.
    private mutating func settle() {
        if let identity { identifyHeld(identity) }
        var written = self
        self = Node(contract: AnchorContract.self)
        (identity, key, branch) = (written.identity, written.key, written.branch)
        keep(outliving: &written)
        let presented = written.children.dropFirst().filter { NodeType.presented.contains($0.type) }
        children = [written.children[0]] + presented
        written.children = written.children.dropFirst().filter { !NodeType.presented.contains($0.type) }
        children[0].land(written)
        // A composed view's aim names its element from its placeholder; an anchor's goes to what it holds.
        children[0].aim = written.aim ?? children[0].aim
    }

    /// `written` - what is written on a view - landed on this node, the one the view builds, over what it says
    /// itself; on an anchor, on what the anchor holds.
    mutating func land(_ written: Node) {
        guard type != .anchor else { return children[0].land(written) }

        props.merge(written.props) { _, wrote in wrote }
        driven.merge(written.driven) { _, wrote in wrote }
        motion = MotionPlan.merged(motion, under: written.motion)
        laws += written.laws
        for (name, handlers) in written.events.sorted(by: { $0.key < $1.key }) {
            addHandlers(name, handlers)
        }
        programs.merge(written.programs) { _, wrote in wrote }
        watches += written.watches
        created += written.created
        destroying += written.destroying
        hostEvents += written.hostEvents
        engines += written.engines
        reads += written.reads
        samples += written.samples
        describedReads += written.describedReads
        controlStates += written.controlStates
        controlStateListeners += written.controlStateListeners
        children += written.children
        if let wrote = written.pageValues {
            pageValues = pageValues.map { $0.merged(under: wrote) } ?? wrote
        }
    }
}

/// A view telling by its type whether its root may change while it stands.
@MainActor
protocol Flipping {
    static var flips: Bool { get }
}

/// An `if/else` builds one branch or the other.
extension Either: Flipping where First: View, Second: View {
    static var flips: Bool { true }
}

/// A modifier keeps what its view builds.
extension ModifiedContent: Flipping {
    static var flips: Bool { Node.flips(Content.self) }
}

/// A view of any type cannot tell.
extension AnyView: Flipping {
    static var flips: Bool { true }
}

/// The identity an anchor stands under, made from the identity of the view it holds. The group separator keeps it
/// apart from any identity an author writes as text.
struct AnchorIdentity: Hashable, CustomStringConvertible {
    let held: ElementIdentity

    var description: String { "\(String(describing: held.value.base))\u{1D}anchor" }
}
