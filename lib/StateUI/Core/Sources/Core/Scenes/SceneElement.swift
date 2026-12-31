// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A scene as the tree holds it, and the node its build answers: its windows, and the
// handlers of the host's reports.
// Design: docs/design/core/scenes.md#the-scene-tree

/// A scene as the tree holds it - a composed view, so each open scene has `@State`
/// of its own, paired under its number.
struct SceneElement: Element {
    /// Which scene.
    let openScene: OpenScene

    /// What the application says a scene is.
    let scene: any Scene

    var node: Node {
        let authored = SceneElement.unwrapped(scene)

        var node = Node.composed(
            self, type: typeKey(of: type(of: authored)), scene: openScene
        ) { [openScene, scene] in
            SceneElement.build(openScene, scene)
        }

        node.id = openScene.key

        // What the application offered its scenes, and the scene's own session.
        node.environments = SceneElement.offered(by: scene)
            + [(key: ObjectIdentifier(SceneSession.self), object: openScene.session)]

        return node
    }

    /// The scene's node: its windows, in the order they opened, and the reports the host makes about them.
    static func build(_ openScene: OpenScene, _ scene: any Scene) -> Node {
        let windows = scene.declaredWindows

        // Read here, so this scene is what builds again when a window of it opens or closes.
        var children: [Node] = []
        for opened in openScene.windows {
            guard let declaration = windows.declaration(of: opened.kind) else { continue }

            var window = window(declaration, opened: opened, openScene)
            window.id = opened.key

            // Written either way, so none of them is ever cleared off a window.
            // Design: docs/design/core/scenes.md#opening-windows
            if let type = opened.kind { window.write(WindowContract.windowKind, Name(type.name)) }
            window.describe(WindowContract.windowValue, opened.text)
            window.write(WindowContract.hidesWhenInactive, declaration.hides)
            window.write(WindowContract.floatsOnTop, declaration.floats)

            // Its user asks to close it while a page of it is asked first: it closes once its pages agree.
            let key = opened.key
            window.addHandler(WindowContract.closeRequested.token) { openScene.userAsksToClose(key: key) }

            children.append(window)
        }

        // A window that closed takes its session with it.
        openScene.keepWindowSessions()

        var node = Node(contract: SceneContract.self, children: children)

        // The user closed a window of the scene - its key is the payload; the scene ends with its last.
        node.addHandler(SceneContract.windowClosed.token) {
            if let key = EventBuffer.current.value()?.string {
                openScene.closed(key: key)
            }
        }

        // Where the scene stands, as the host sees it.
        node.addHandler(SessionElementContract.activated.token) { openScene.session.phase = .active }
        node.addHandler(SessionElementContract.deactivated.token) { openScene.session.phase = .inactive }
        node.addHandler(SessionElementContract.stopped.token) { openScene.session.phase = .background }

        return node
    }

    /// One window the scene has open, with what was offered it - and the scene's inspector, where it docks in it.
    /// Design: docs/design/views/inspector.md#where-it-docks
    private static func window(_ declared: DeclaredWindows, opened: OpenWindow, _ openScene: OpenScene) -> Node {
        var node = Node.window(
            showing: { declared.page(opened, openScene) },
            session: openScene.windowSession(opened.key), inspector: { Inspector.docked(in: openScene, window: opened.key) })
        node.environments.insert(contentsOf: declared.environments, at: 0)
        node.sayLanguage(of: declared.environments)
        return node
    }

    /// The scene the application wrote, under whatever it offered it.
    static func unwrapped(_ scene: any Scene) -> any Scene {
        (scene as? any Offering).map { unwrapped($0.offered) } ?? scene
    }

    /// What `.environment(_:)` offered the scene, outermost first - so the one
    /// written last is nearest, the way it is on a view.
    static func offered(by scene: any Scene) -> [(key: ObjectIdentifier, object: AnyObject)] {
        guard let offering = scene as? any Offering else { return [] }

        return offered(by: offering.offered) + [(key: offering.key, object: offering.object)]
    }
}
