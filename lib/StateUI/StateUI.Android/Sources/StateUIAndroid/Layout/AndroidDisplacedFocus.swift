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

    /// The element whose view held the focus as a layout gave it no room, held weakly; its view's number, and whether
    /// that view's loss went unheard.
    private struct Claim {
        weak var element: MountedElement?
        let view: Int64
        var lossHeld = false
    }

    private static var claim: Claim?

    /// Runs the host's own work - an arrangement, a placement, an element taking its values: a focus moving inside it
    /// is Android's doing, outside it the user's. At the outermost one's end the focus goes back where it was taken.
    static func working(_ body: () -> Void) {
        depth += 1
        body()
        if depth == 1 {
            giveBack()
            let departed = held
            held = nil
            claimBack()
            if let departed, let root = AndroidRuntime.shared?.root {
                Java.callStatic(JavaAPI.views, JavaAPI.endEditing, .object(root.reference), .object(departed.reference))
            }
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
              let root = AndroidRuntime.shared?.runtime.tree.root,
              let focused = KeyPresses.holder(under: root, holds: holdsFocus),
              let focusedView = (focused.native as? AndroidElement)?.view else { return }
        claim = Claim(element: focused, view: focusedView.number)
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

    /// The claiming element takes back the focus once its view has room for it - Android refuses a view with none,
    /// and one its identity scope keeps aside a moment stands in no window. One that left claims nothing.
    private static func claimBack() {
        guard let standing = claim else { return }
        guard let element = standing.element, element.lifecycle == .active else { return claim = nil }
        guard let view = (element.native as? AndroidElement)?.view else { return }
        if Java.callBool(view.outermost, JavaAPI.hasFocus) || Java.callBool(view.reference, JavaAPI.requestFocus) {
            claim = nil
        }
    }

    /// Whether `element`'s own view holds the focus or holds the view that does.
    private static func holdsFocus(_ element: MountedElement) -> Bool {
        guard let view = (element.native as? AndroidElement)?.view else { return false }
        return Java.callBool(view.outermost, JavaAPI.hasFocus)
    }
}
