// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A window as it runs: its lifecycle, title, requested geometry,
/// translucency, and close operation.
///
///     @Environment(\.window) private var window
///
///     VStack { … }
///         .onCreated {
///             window.title = "Gallery"
///             window.width = 1100
///             window.height = 800
///         }
///         .onChanged(window.phase, policy: .waitForPrevious) {
///             if window.phase == .background { try await save() }
///         }
///
///     Button("Close", policy: .ignoreWhileRunning) { try await window.close() }
///
/// Every window offers its own, so a view acts on the window it is in, and
/// what the window is told stands until it is told otherwise. See
/// `ApplicationSession` for what a session is.
///
/// Geometry is a request to a host that exposes movable or resizable windows.
/// Each axis is independent: changing width does not restore an old height,
/// and changing x does not restore an old y. A `nil` axis stays under native
/// window management, including platform restoration and the user's resizing.
/// Full-screen hosts may retain these values without presenting geometry.
@MainActor
public final class WindowSession {
    /// Where the window stands right now: in use, showing behind another, or out of sight - going away included.
    /// Starts `.background`, before the platform has made it.
    public internal(set) var phase: SessionPhase {
        get { _phase }
        set { _phase = newValue }
    }

    @State private var _phase: SessionPhase = .background

    /// Whether a docked on-screen keyboard currently covers part of this window.
    /// A layout choosing an arrangement from its aspect ratio can keep its current arrangement while typing.
    public internal(set) var isOnScreenKeyboardVisible: Bool {
        get { keyboardVisible }
        set { keyboardVisible = newValue }
    }

    @State private var keyboardVisible = false

    /// What the window is called in native window chrome and system surfaces.
    @State public var title: String? = nil

    /// The horizontal position of the outer frame's top-left corner, counted
    /// from the top-left corner of the work area of the screen the window
    /// stands on, where the platform lets an application place its windows.
    @State public var x: Double? = nil

    /// The vertical position of the outer frame's top-left corner, counted
    /// from the top-left corner of the work area of the screen the window
    /// stands on, where the platform lets an application place its windows.
    @State public var y: Double? = nil

    /// The requested width of the window's content area.
    ///
    /// A size, not a fixed one: the user can still resize the window within
    /// whatever minimum and maximum it was given. For a size that cannot be
    /// changed, say so - a maximum equal to the minimum.
    @State public var width: Double? = nil

    /// The requested height of the window's content area.
    @State public var height: Double? = nil

    /// The minimum width of the window's content area.
    @State public var minimumWidth: Double? = nil

    /// The minimum height of the window's content area.
    @State public var minimumHeight: Double? = nil

    /// The maximum width of the window's content area.
    /// A smaller value than `minimumWidth` is treated as `minimumWidth`.
    @State public var maximumWidth: Double? = nil

    /// The maximum height of the window's content area.
    /// A smaller value than `minimumHeight` is treated as `minimumHeight`.
    @State public var maximumHeight: Double? = nil

    /// Whether the user may maximize the window through the platform's own
    /// ways of doing so, where the platform lets an application say.
    @State public var isMaximizable: Bool? = nil

    /// Whether the user may minimize the window through the platform's own
    /// ways of doing so, where the platform lets an application say.
    @State public var isMinimizable: Bool? = nil

    /// What the window is made of behind its pages - around a floating
    /// sidebar, under a page that paints no background of its own: a color,
    /// or a blur or glass the desktop shows through.
    ///
    ///     window.background = .blur(.regular)
    ///     window.background = Material(light: nil, dark: .blur(.thick.tint(Color(hex: 0x512BD4, opacity: 0.15))))
    ///
    /// A host whose windows cannot show what is behind them draws a blur's
    /// color in its place. `nil` - and a nil half of a pair - keeps the
    /// platform's own window.
    @State public var background: Material? = nil
    /// The key the tree knows the window by in its scene.
    let key: String

    /// The scene the window is in - nothing for the one a view outside every
    /// window reads, and nothing once that scene has ended.
    weak var scene: OpenScene?

    /// The state saying which value a window for a value is about - a `State` of the group's value type, made
    /// the first time its page is built.
    var value: AnyObject?

    /// A window's own, made by the scene it is in.
    init(key: String, scene: OpenScene?) {
        self.key = key
        self.scene = scene
    }

    /// A fresh instance, for providing a fake to one branch with
    /// `.environment(...)` - one that closes nothing.
    public convenience init() {
        self.init(key: "", scene: nil)
    }

    /// Closes the window - and where it is its scene's last, the scene with it - once the pages of it that are
    /// asked agree (`onWindowCloseRequested`).
    ///
    /// - Throws: `WindowError.noScene` for a window of no open scene - one
    ///   whose scene has ended included, whoever still holds it -
    ///   `WindowError.notOpen` for one already closed, and
    ///   `WindowError.closeRefused` where a page keeps it open.
    public func close() async throws {
        guard let scene, OpenScenes.shared.openScene(id: scene.id) === scene else {
            throw WindowError.noScene
        }

        try await scene.closeWindow(key: key)
    }

    /// The window as an act on it names it: its scene's key and its own - both empty for a session of no
    /// scene, whose acts ask in the window the user is in.
    ///
    /// - Throws: `WindowError.noScene` for a window whose scene ended - whether its record still stands or is
    ///   gone - and `WindowError.notOpen` for one closed.
    /// Design: docs/design/core/acts.md#a-windows-acts
    var address: (scene: Name, window: Name) {
        get throws {
            guard let scene else {
                // A window's session has its key; the session of no scene has none.
                guard key.isEmpty else { throw WindowError.noScene }
                return (Name(""), Name(""))
            }
            guard OpenScenes.shared.openScene(id: scene.id) === scene else { throw WindowError.noScene }
            guard scene.windows.contains(where: { $0.key == key }) else { throw WindowError.notOpen }
            return (Name(scene.id), Name(key))
        }
    }

    /// The explicitly authored window properties. An absent value leaves that
    /// capability under native window management.
    var properties: [PropertyKey: MemberValue] {
        var properties: [PropertyKey: MemberValue] = [:]

        properties.describe(WindowContract.title, title)
        properties.describe(WindowContract.x, x)
        properties.describe(WindowContract.y, y)
        properties.describe(WindowContract.width, width)
        properties.describe(WindowContract.height, height)
        properties.describe(WindowContract.isMaximizable, isMaximizable)
        properties.describe(WindowContract.isMinimizable, isMinimizable)
        properties.describe(BackgroundElementContract.background, background)
        properties.describe(WindowContract.minimumWidth, minimumWidth)
        properties.describe(WindowContract.minimumHeight, minimumHeight)
        properties.describe(WindowContract.maximumWidth, maximumWidth)
        properties.describe(WindowContract.maximumHeight, maximumHeight)

        return properties
    }
}
