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

    static func flips<Shown: View>(of view: Shown) -> Bool {
        (view as? any Flipping)?.flips ?? flips(Shown.self)
    }

    /// The contract what is written on this node is judged by: its own; an anchor's, the view's it holds, which it
    /// lands on.
    var writtenContract: (any ElementContract.Type)? {
        type == .anchor ? children.first?.writtenContract : contract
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
    mutating func identifyHeld(_ identity: AuthoredIdentity) {
        let held = (identity.value.base as? AnchorIdentity)?.held ?? identity
        children[0].identity = held
        self.identity = AuthoredIdentity(AnyHashable(AnchorIdentity(held: held)))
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
        // A composed view's handle names its element from its placeholder; an anchor's goes to what it holds.
        children[0].control = written.control ?? children[0].control
    }

    /// `writing` - what is written on a view - landed on this node, the one the view builds, over what it says
    /// itself; on an anchor, on what the anchor holds. `sameWriting(as:)` weighs the same fields, in this order.
    mutating func land(_ writing: Node) {
        guard type != .anchor else { return children[0].land(writing) }

        // What the parent wrote on the view comes after its body's own: a member it states, or carries from a state.
        for member in writing.setMembers {
            if writing.properties[member] != nil { givesUp(member) } else { takesOver(member) }
        }
        properties.merge(writing.properties) { _, wrote in wrote }
        driven.merge(writing.driven) { _, wrote in wrote }
        motion = MotionPlan.merged(motion, under: writing.motion)
        motionDeclarations += writing.motionDeclarations
        for (name, handlers) in writing.events.sorted(by: { $0.key < $1.key }) {
            addHandlers(name, handlers)
        }
        programs.merge(writing.programs) { _, wrote in wrote }
        watches += writing.watches
        created += writing.created
        destroying += writing.destroying
        hostEvents += writing.hostEvents
        engines += writing.engines
        shownReadings += writing.shownReadings
        describedReads += writing.describedReads
        if let outer = writing.frameRequest {
            var merged = frameRequest ?? HostFrameRequest()
            if let key = outer.key {
                merged.key = key
                merged.kind = outer.kind
            }
            if let receive = outer.deliver {
                merged.deliver = receive
                merged.collects = outer.collects
            }
            frameRequest = merged
        }
        controlStates = writing.controlStates.reduce(controlStates, written(_:adding:))
        controlStateListeners += writing.controlStateListeners
        children += writing.children
        if let wrote = writing.pageValues {
            pageValues = pageValues.map { $0.merged(under: wrote) } ?? wrote
        }
    }

    /// Whether this writing of a view says what `kept`, its writing last render, said: each field `land` carries
    /// compared by value, by count where the carry takes its closures fresh, a read as the view is described by
    /// the one object it reads, and - a program, an engine, a closure of no object, a handler of a control state's
    /// fact - refusing the carry wherever it is written at all.
    /// Design: docs/design/core/identity-and-diffing.md#what-the-parent-wrote
    func sameWriting(as kept: Node) -> Bool {
        guard !events.keys.contains(where: EventKey.controlStateFacts.contains),
            properties == kept.properties,
            driven.count == kept.driven.count,
            motion == kept.motion,
            motionDeclarations.count == kept.motionDeclarations.count,
            Set(events.keys) == Set(kept.events.keys),
            programs.isEmpty, kept.programs.isEmpty,
            watches.count == kept.watches.count,
            created.count == kept.created.count,
            destroying.count == kept.destroying.count,
            hostEvents.count == kept.hostEvents.count,
            engines.isEmpty, kept.engines.isEmpty,
            shownReadings.isEmpty, kept.shownReadings.isEmpty,
            frameRequest == nil, kept.frameRequest == nil,
            describedReads.count == kept.describedReads.count,
            controlStates == kept.controlStates,
            controlStateListeners.isEmpty, kept.controlStateListeners.isEmpty,
            children.isEmpty, kept.children.isEmpty,
            Self.sameWriting(of: pageValues, as: kept.pageValues),
            environments.count == kept.environments.count
        else { return false }

        for (key, fresh) in driven {
            guard let old = kept.driven[key], fresh.ties(alike: old) else { return false }
        }
        return zip(motionDeclarations, kept.motionDeclarations).allSatisfy { $0.key == $1.key && $0.mover == $1.mover && $0.owner === $1.owner }
            && zip(describedReads, kept.describedReads).allSatisfy {
                $0.source != nil && $0.source === $1.source && $0.property == $1.property
            }
            && zip(watches, kept.watches).allSatisfy { $0.matches($1.value) == true }
            && zip(environments, kept.environments).allSatisfy { $0.key == $1.key && $0.object === $1.object }
    }

    /// Whether two writings say the same of their page - a phase heard refusing the carry: the page takes its
    /// handlers from what its view built, which a carry builds nothing of.
    private static func sameWriting(of fresh: PageValues?, as kept: PageValues?) -> Bool {
        switch (fresh, kept) {
        case (nil, nil): true
        case let (fresh?, kept?):
            fresh.node.events.isEmpty && kept.node.events.isEmpty && fresh.node.sameWriting(as: kept.node)
        default: false
        }
    }
}

/// A view telling by its type whether its root may change while it stands.
@MainActor
protocol Flipping {
    static var flips: Bool { get }
    var flips: Bool { get }
}

extension Flipping {
    var flips: Bool { Self.flips }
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
    let held: AuthoredIdentity

    var description: String { "\(String(describing: held.value.base))\u{1D}anchor" }
}

extension AuthoredIdentity {
    /// The identity as the author wrote it: an anchor's is the one of the view it holds.
    var written: AuthoredIdentity { (value.base as? AnchorIdentity)?.held ?? self }
}
