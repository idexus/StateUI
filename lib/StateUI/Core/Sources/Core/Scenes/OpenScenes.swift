// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The application's scenes standing now, and the tree the host keeps its platform windows in step with.
// Design: docs/design/core/scenes.md#the-scene-tree

/// The application's scenes standing now - each at most once, from its first window to its last.
@MainActor
final class OpenScenes {
    /// The one there is: a process runs one application.
    static let shared = OpenScenes()

    /// The scenes standing, in the order they opened - a state the root reads, so a scene opening or ending builds
    /// the application again and no scene that stays.
    @State var list: [OpenScene] = [OpenScenes.launch()]

    /// The number the next scene gets.
    private var next = 2

    /// The window launch opens, while it waits for the platform's first window.
    private var waiting: (scene: OpenScene, key: String)?

    /// The scene being built now, while the differ is inside one - what a `@State(sceneKey:)` made during the build
    /// claims from.
    var building: OpenScene?

    private init() {
        waiting = (list[0], list[0].windows[0].key)
    }

    /// The scene launch opens, with its one window, settled once the application is made.
    private static func launch() -> OpenScene {
        OpenScene(id: "1", declaration: 0, windows: [OpenWindow(kind: nil, serial: 1, value: nil, text: nil)])
    }

    /// Starts again with the scene launch opens, waiting for the platform's first window - what an application is
    /// given as it registers.
    func reset() {
        let openScene = Self.launch()
        list = [openScene]
        next = 2
        waiting = (openScene, openScene.windows[0].key)
    }

    /// Settles the scene launch opens once the application is made, before anything reads it: the scene declaring the
    /// group with no name, else the first, and the window it opens.
    /// Design: docs/design/core/scenes.md#launch-and-new
    func settleLaunch(_ scenes: Scenes) {
        guard let (openScene, _) = waiting, list.count == 1, list[0] === openScene else { return }

        let index = scenes.launching
        guard let opening = scenes.windows[index].opening else {
            complain("the application declares no window launch can open: one with no value, or a WindowGroup with no name")
            return
        }

        openScene.declaration = index
        openScene.settle(OpenWindow(kind: opening.kind, serial: 1, value: nil, text: nil))
        waiting = (openScene, openScene.windows[0].key)
    }

    /// The scene with a number, if it stands - read off the storage, so no build that asks becomes the list's reader.
    /// The scene whose key in the tree is `key`; nil for a key no scene has.
    func openScene(key: String) -> OpenScene? {
        StructuralKey.sceneNumber(of: key).flatMap(openScene(id:))
    }

    func openScene(id: String) -> OpenScene? {
        _list.storage.value.first { $0.id == id }
    }

    /// Where a scene stands in the application's list - what the host's report about each scene's apply is ordered
    /// by.
    func index(of id: String) -> Int? {
        _list.storage.value.firstIndex { $0.id == id }
    }

    /// Whether the platform opens a window beside another: a desktop and an iPad do, a phone and a page in a browser
    /// do not, and a host that has not said does.
    static var opensWindows: Bool {
        let device = StandardEnvironment.device.info

        switch device.formFactor {
        case .desktop, .unknown: return device.platform != "Web"
        case .tablet: return device.platform == "iOS"
        default: return false
        }
    }

    /// What the application declares, made where it is not yet.
    private var scenes: Scenes? {
        Renderer.shared.madeApplication().map { Scenes.of($0.body) }
    }

    /// Whether `scene` declares windows of `kind`.
    func declares(_ kind: InternedName, in scene: OpenScene) -> Bool {
        scenes.map { $0.windows[scene.declaration].declaration(of: kind) != nil } ?? false
    }

    /// The scene of declaration `index` standing now.
    private func standing(_ index: Int) -> OpenScene? {
        _list.storage.value.first { $0.declaration == index }
    }

    /// The scene of declaration `index`: the one standing, or a new one, its kept `values` landing before its first
    /// build.
    private func scene(_ index: Int, restoring values: [String: MemberValue]) -> OpenScene {
        if let standing = standing(index) { return standing }

        let openScene = OpenScene(id: "\(next)", declaration: index)
        next += 1
        openScene.restore(values)
        list.append(openScene)
        return openScene
    }

    // MARK: - Opening and closing windows

    /// Opens a window of `kind` - nil for one more of the group launch and *File ▸ New Window* make a window
    /// of - for `value`, written `text`, in the scene declaring it, which opens with it where it does not stand.
    /// Design: docs/design/core/scenes.md#opening-windows
    func open(_ kind: InternedName?, value: AnyHashable? = nil, text: String? = nil, of valueType: Any.Type? = nil)
        throws {
        guard Self.opensWindows else { throw WindowError.unsupported }
        guard let scenes else { throw WindowError.unsupported }

        let (index, declaration) = try Self.declaration(of: kind, in: scenes)
        guard declaration.takes(valueType) else { throw WindowError.wrongValue((kind ?? declaration.kind!).name) }

        if let standing = standing(index), standing.holds(declaration, value: value) {
            throw WindowError.alreadyOpen
        }

        scene(index, restoring: [:]).open(declaration.kind, value: value, text: text)
    }

    /// Closes the window of `kind` for `value` - every window of a group of no value - once their pages agree.
    func close(_ kind: InternedName, value: AnyHashable? = nil, of valueType: Any.Type? = nil) async throws {
        guard let scenes else { throw WindowError.notOpen }

        let (index, declaration) = try Self.declaration(of: kind, in: scenes)
        guard declaration.takes(valueType) else { throw WindowError.wrongValue(kind.name) }
        guard let openScene = standing(index) else { throw WindowError.notOpen }

        try await openScene.close(kind, value: value)
    }

    /// The scene declaring windows of `kind` and the declaration - the window launch opens for nil.
    private static func declaration(of kind: InternedName?, in scenes: Scenes) throws -> (Int, DeclaredWindows) {
        guard let kind else {
            let index = scenes.launching
            guard let opening = scenes.windows[index].opening else { throw WindowError.unsupported }
            return (index, opening)
        }

        guard let index = scenes.index(declaring: kind), let declared = scenes.windows[index].declaration(of: kind)
        else { throw WindowError.undeclared(kind.name) }

        return (index, declared)
    }

    // MARK: - What the platform hands over

    /// The kind a scene declares under `name` - a kind the platform kept with a window, read as a file's word; nil
    /// where none is.
    private static func declaredKind(named name: String, in scenes: Scenes) -> InternedName? {
        scenes.windows.lazy.flatMap(\.declared).compactMap(\.kind).first { $0.name == name }
    }

    /// The platform handed over a window: its first, which the window launch opens takes; one it kept, of a kind and
    /// for the value written `text`, with its scene's kept `values`; or a new one of no kind. A kept window of a kind
    /// coming first takes the launch window's place; one refused leaves it waiting. Answers the number of the scene it opened in, nil where no scene
    /// declares it - the host closes that one.
    /// Design: docs/design/core/scenes.md#what-the-platform-hands-over
    func connected(kind: String?, text: String?, restoring values: [String: MemberValue]) -> String? {
        guard let scenes else { return nil }
        let declared = kind.flatMap { Self.declaredKind(named: $0, in: scenes) }
        if kind != nil, declared == nil { return nil }

        if let (openScene, _) = waiting, declared == nil, text == nil {
            waiting = nil
            openScene.restore(values)
            Renderer.shared.setNeedsBuild()
            return openScene.id
        }

        guard let (index, declaration) = try? Self.declaration(of: declared, in: scenes) else { return nil }

        var value: AnyHashable?
        if declaration.valueType != nil {
            guard let text, let read = declaration.restore(text) else { return nil }
            value = read
        } else if text != nil {
            return nil
        }

        if let (openScene, key) = waiting {
            waiting = nil
            openScene.remove(key, ending: false)
            if openScene.windows.isEmpty { list.removeAll { $0 === openScene } }
        }

        if let standing = standing(index), standing.holds(declaration, value: value) { return nil }

        let openScene = scene(index, restoring: values)
        openScene.open(declaration.kind, value: value, text: text)

        // The host shows the window it is holding as soon as this returns.
        Renderer.shared.setNeedsBuild()
        return openScene.id
    }

    /// Whether a standing scene's pages are being asked whether a window may close: what a test that asks waits
    /// for.
    var closesBeingAsked: Bool {
        _list.storage.value.contains { $0.askings > 0 }
    }

    /// A scene has ended: its last window went, or its session closed it.
    func ended(_ scene: OpenScene) {
        if waiting?.scene === scene { waiting = nil }
        list.removeAll { $0 === scene }
        Inspector.ended(scene)
    }

    // MARK: - What the scenes keep

    /// Every key the scenes standing have waiting, as the acts that keep them.
    func takeSaves() -> [HostActCall] {
        _list.storage.value.flatMap { openScene in
            openScene.takeWaiting().map {
                HostActCall(ApplicationContract.persistSceneValue, Name(openScene.id), Name($0.name), $0.value)
            }
        }
    }

    /// How many keys the scenes standing have waiting.
    var pendingSaves: Int {
        _list.storage.value.reduce(0) { $0 + $1.pending }
    }

    /// The application as the root of a message: one node per scene standing, each built from its declaration.
    func tree(of application: any Application) -> Node {
        // One scene value per scene: a scene's `@State` boxes are its value's own.
        Node(
            contract: ApplicationContract.self,
            children: list.map { openScene in
                let scenes = Scenes.of(application.body)
                return SceneElement(openScene: openScene, scene: scenes.declared[openScene.declaration]).node
            })
    }
}
