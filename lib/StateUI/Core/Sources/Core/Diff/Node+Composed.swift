// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// How `@State` on a composed view survives the view being rebuilt: the view
// enters the tree as a placeholder, and the differ adopts the old boxes'
// storage before it builds the body.
// Design: docs/design/core/identity-and-diffing.md#state-survives-a-rebuild

extension Node {
    /// A subtree nobody has built yet, and what it takes to build it right.
    @MainActor
    struct Composed {
        /// The key of the composed view's module-qualified type, which decides whose state it keeps.
        let viewType: InternedName

        /// The view's type, where it is a `View`: what tells whether its body builds an arrangement.
        let shown: (any View.Type)?

        /// The fresh view and what the walk finds in it.
        let walk: ViewWalk

        /// The state boxes the fresh view owns, under the paths the walk found them at.
        var boxes: [(path: PathNumber, box: StateBox)] { walk.parts.boxes }

        /// The `@Environment` slots, filled before the body builds
        /// (Environment.swift).
        var slots: [EnvironmentSlot] { walk.parts.slots }

        /// What the view was built with, compared against last render's to decide whether
        /// it is built or carried.
        var inputs: [(path: PathNumber, input: Input)] { walk.parts.inputs }

        /// Builds the subtree - after the boxes have adopted their predecessors' storage.
        let build: () -> Node

        /// The scene this view is, where it is one (OpenScene.swift).
        let scene: OpenScene?

        /// Fills every slot with the nearest provided object of its type, or with nothing: a slot nobody provides
        /// for keeps no provider from an earlier walk, and its read reports it.
        func resolve(from scope: [(key: ObjectIdentifier, object: AnyObject)]) {
            for slot in slots {
                slot.fill(scope.last(where: { $0.key == slot.wants })?.object)
            }
        }

        /// Builds the subtree and lands what the author wrote on the view onto its root - through the anchor its body
        /// stands on, where it stands on one.
        func expand(over written: Node) -> Node {
            var node = build()
            node.branch = node.branch ?? (node.identity == nil ? node.key : nil)
            return node.landing(written)
        }
    }

    /// This node, a view's body as built, with everything `written` on the view landed on it: its members, who it
    /// is and its key.
    func landing(_ written: Node) -> Node {
        var node = self
        node.land(written)
        if node.type == .anchor, let identity = written.identity {
            node.identifyHeld(identity)
        } else {
            node.identity = written.identity ?? node.identity
        }
        node.key = written.key ?? node.key
        return node
    }

    /// This node with every placeholder built, recursively, with no state carried
    /// over - for tests that read a tree structurally, resolving the standard
    /// environment as a render does.
    var built: Node { built(within: StandardEnvironment.scope) }

    /// The same, resolving `@Environment` from `scope` as a render at this place would.
    func built(within scope: [(key: ObjectIdentifier, object: AnyObject)]) -> Node {
        var node = self
        var scope = scope
        scope.append(contentsOf: node.environments)

        while true {
            if let stateful = node.composed {
                stateful.resolve(from: scope)
                node = stateful.expand(over: node)
                scope.append(contentsOf: node.environments)
                continue
            }

            break
        }

        node.materialize()

        // What the element reads of a state it was handed, as the differ reads it.
        node.readAsDescribed()

        node.children = node.children.map { $0.built(within: scope) }
        return node
    }

    /// A placeholder for a composed view, expanded by the differ before anything is
    /// sent.
    ///
    /// - Parameter shown: the view's type, where it is a `View`.
    /// - Parameter scene: the scene this view is, where it is one.
    static func composed(
        _ view: Any,
        type: InternedName,
        shown: (any View.Type)? = nil,
        scene: OpenScene? = nil,
        build: @escaping () -> Node
    ) -> Node {
        var node = Node(type: .composed)
        node.composed = Composed(viewType: type, shown: shown, walk: ViewWalk(view), build: build, scene: scene)
        return node
    }
}

extension NodeType {
    /// The differ's placeholder for a composed view. It never crosses to a host, so
    /// no contract declares it.
    static let composed = NodeType("Composed")
}
