// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a runtime shows and performs through, the toolkit's own: its windows around the mounted tree, and the acts
/// the application calls. The rest of a turn and a frame is the runtime's.
/// Design: docs/design/host/runtime.md#the-runtimes-parts
@_spi(Host) @MainActor public protocol RuntimeToolkit: AnyObject {
    /// Shows what a render changed around the mounted tree: the windows, their pages and their chrome, where
    /// `touchedChrome` says it changed what they are made of; a render that did not leaves them as they stand.
    /// Design: docs/design/host/pages.md#a-render-that-touches-the-chrome
    func presentRendered(touchedChrome: Bool)

    /// Follows a frame's walk outside the tree: the windows' chrome again where `movedChrome` says it moved - a
    /// bar's color, a window's frame.
    func presentFrame(movedChrome: Bool)

    /// Stands each sheet as large as its page asks now: the page's own content moved, with nothing on its bars.
    /// Design: docs/design/host/pages.md#a-sheets-size
    func fitSheets()

    /// The device's clock: how far its zone is from UTC at a moment, which a picker of a `Date` asks at once.
    var localClock: HostLocalClock { get }

    /// Performs an act the application called, on the interface its handler changed.
    func perform(_ call: HostActCall)

    /// Opens the address of a link the user chose, as a launched one opens (`HostActPerformer.open(link:)`).
    func open(link address: String)

    /// Puts the keyboard on `element` as the focus act does (`ActToolkit.focus`): a field the keyboard is handed on
    /// to (`NextField`).
    func focus(_ element: MountedElement)

    /// Ends the focused bar search, clearing its filter through the native field.
    func cancelBarSearch(_ element: MountedElement)

    /// Turns `toggle` as the user's click turns it: its own control flips and reports the turn, once - what its
    /// shortcut does (`KeyboardShortcuts.act`).
    func turn(_ toggle: MountedElement)

    /// Whether the toolkit lays views out in a pass after a frame placed them - it answers where they stand, and draws
    /// them, once the pass is done - rather than as each place is set.
    /// Design: docs/design/host/runtime.md#two-rectangles
    var laysOutAfterFrame: Bool { get }

    /// Lays out what waits in every window now, its sheets among them: asked where the toolkit has no pass of its own in
    /// which what reads a frame says it (`HostRuntime.displayFrame`).
    /// Design: docs/design/host/runtime.md#where-a-view-stands
    func layOutWindows()

    /// Reads again what the platform tells no change of - the time zone, the languages - as the application comes
    /// back to the front: what the user changed meanwhile stands in the environment before they look.
    /// Design: docs/design/host/runtime.md#facts-read-again-at-the-front
    func readEnvironmentAgain()
}

extension RuntimeToolkit {
    /// A toolkit without native bar searches has nothing to close.
    public func cancelBarSearch(_ element: MountedElement) {}

    /// Nothing: the toolkit sizes a sheet to its page itself.
    public func fitSheets() {}

    /// Each view stands where it is set at once.
    public var laysOutAfterFrame: Bool { false }

    /// Nothing: its own pass follows the frame.
    public func layOutWindows() {}

    /// Nothing: a platform that tells every change of its facts reports each as it comes.
    public func readEnvironmentAgain() {}
}
