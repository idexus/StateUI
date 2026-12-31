// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Node {
    /// A scene's window showing the page `page` builds, its scene's inspector docked in it where
    /// `inspector` reads a place: a placeholder built again when its session or that place moves, or it starts or
    /// stops docking one, its session offered on it.
    /// Design: docs/design/views/pages.md#a-window-is-a-placeholder
    static func window(
        showing page: @escaping () -> Node, session: WindowSession,
        inspector: (() -> DebugInspector.Place?)? = nil
    ) -> Node {
        var window = composed(Shown(docks: inspector != nil), type: windowType) {
            let overlay = Node.overlay(inspector: inspector?(), of: session.scene?.id)

            // Its page, then the library's overlay: one order.
            // Design: docs/design/views/pages.md#the-children-of-a-window
            var node = Node(contract: WindowContract.self, children: [page()] + (overlay.map { [$0] } ?? []))
            node.properties = session.properties

            // One handler per lifecycle report, each moving the session's phase.
            // Design: docs/design/views/pages.md#lifecycle-reports-one-by-one
            node.addHandler(WindowContract.keyboardVisibilityChanged) { session.isOnScreenKeyboardVisible = $0 }
            node.addHandler(WindowContract.created.token) { session.phase = .inactive }
            node.addHandler(SessionElementContract.activated.token) { session.phase = .active }
            node.addHandler(SessionElementContract.deactivated.token) { session.phase = .inactive }
            node.addHandler(SessionElementContract.stopped.token) { session.phase = .background }
            node.addHandler(WindowContract.destroying.token) { session.phase = .background }

            return node
        }
        window.environments.append((key: ObjectIdentifier(WindowSession.self), object: session))
        return window
    }

    /// One type for every window's placeholder, each told by its key.
    private static let windowType = InternedName("StateUI.Window")

    /// The scene's inspector docked at `place`, laid over every overlay a page declares; nil where none is.
    /// Design: docs/design/views/pages.md#the-children-of-a-window
    static func overlay(inspector place: DebugInspector.Place?, of scene: String?) -> Node? {
        guard let place, let scene else { return nil }

        var layer = ZStack().letsInputThrough(true).node
        layer.children = [InspectorPanel(scene: scene, place: place).node]
        return Node(contract: OverlayContract.self, children: [layer])
    }
}

/// What a window's placeholder is made of: whether it docks its scene's inspector.
private struct Shown {
    let docks: Bool
}
