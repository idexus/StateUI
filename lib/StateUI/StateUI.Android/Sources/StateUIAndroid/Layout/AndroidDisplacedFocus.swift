// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost

/// The focus a view lost to the host's own work, given back to it: a layout taking it out of the window and putting it
/// back, or giving it no room for a moment - Android drops the focus of a view with no size and hands it on.
/// Design: docs/design/platforms/android/controls.md#the-keyboards-focus
@MainActor
enum AndroidDisplacedFocus {
    private static var held: JavaObject?
    private static var depth = 0

    /// The element whose view held the focus as a layout gave it no room - its mount, so nothing holds it - its view's
    /// number, and whether that view's loss went unheard.
    private static var claim: (mount: UInt64, view: Int64, lossHeld: Bool)?

    /// Runs the host's own work - an arrangement, a placement, an element taking its values: a focus moving inside it
    /// is Android's doing, outside it the user's. At the outermost one's end the focus goes back where it was taken.
    static func working(_ body: () -> Void) {
        depth += 1
        body()
        if depth == 1 {
            giveBack()
            held = nil
            claimBack()
        }
        depth -= 1
    }

    /// `views` are about to be taken out of the window, to leave or to move: the one holding the focus is kept.
    static func moving(_ views: some Sequence<AndroidView>) {
        guard depth > 0, held == nil else { return }
        for view in views {
            guard let local = Java.callObject(view.outermost, JavaAPI.findFocus) else { continue }
            held = JavaObject(local)
            return
        }
    }

    /// The view kept stands in the window again: it takes back the focus it lost.
    static func giveBack() {
        guard let view = held, Java.callBool(view.reference, JavaAPI.isAttachedToWindow) else { return }
        held = nil
        if !Java.callBool(view.reference, JavaAPI.hasFocus) { _ = Java.callBool(view.reference, JavaAPI.requestFocus) }
    }

    /// `view` is about to be laid out with no room while something in it holds the focus: the element holding it claims
    /// the focus back.
    static func squeezing(_ view: AndroidView) {
        guard claim == nil, Java.callBool(view.outermost, JavaAPI.hasFocus),
              let root = AndroidRuntime.shared?.runtime.tree.root, let focused = focusedElement(in: root),
              let focusedView = (focused.native as? AndroidElement)?.view else { return }
        claim = (focused.mount, focusedView.number, false)
    }

    /// The focus moved in the window. Inside the host's work, while a view claims it back, the move is Android's and
    /// goes unheard; outside it the user or the program moved it - an act runs outside it - and the claim ends.
    /// Whether the move is heard.
    static func moved() -> Bool {
        guard claim != nil else { return true }
        guard depth == 0 else { return false }
        release()
        return true
    }

    /// Whether `view`'s report of its focus goes unheard: its loss while it claims the focus back, and the focus it
    /// takes back once its loss went unheard.
    static func holdsBack(_ view: Int64, focused: Bool) -> Bool {
        guard var standing = claim, standing.view == view else { return false }
        guard !focused else { return standing.lossHeld }
        standing.lossHeld = true
        claim = standing
        return true
    }

    /// The claim ends: a loss gone unheard is told now.
    private static func release() {
        guard let ended = claim else { return }
        claim = nil
        if ended.lossHeld { AndroidView.find(ended.view)?.onFocusChanged?(false) }
    }

    /// The claiming element takes back the focus once its view has room for it - Android refuses a view with none.
    /// One its identity scope keeps aside a moment, found nowhere while its view lives, still claims it; one that
    /// left claims nothing.
    private static func claimBack() {
        guard let standing = claim else { return }
        let found = AndroidRuntime.shared?.runtime.tree.root?.first(mount: standing.mount)
        // Found nowhere while its view lives, the element is between the parents a layout moves it across.
        guard found.map({ $0.lifecycle == .active }) ?? (AndroidView.find(standing.view) != nil) else {
            return claim = nil
        }
        guard let element = found, let view = (element.native as? AndroidElement)?.view else { return }
        if Java.callBool(view.outermost, JavaAPI.hasFocus) || Java.callBool(view.reference, JavaAPI.requestFocus) {
            claim = nil
        }
    }

    /// The element whose own view holds the focus, the deepest such in `element`.
    private static func focusedElement(in element: MountedElement) -> MountedElement? {
        for child in element.children {
            if let found = focusedElement(in: child) { return found }
        }
        guard let view = (element.native as? AndroidElement)?.view, Java.callBool(view.outermost, JavaAPI.hasFocus)
        else { return nil }
        return element
    }
}
