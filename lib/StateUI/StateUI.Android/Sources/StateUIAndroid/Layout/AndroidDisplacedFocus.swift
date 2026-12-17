// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The focus a view lost while a layout took it out of the window and put it back, given back to it.
/// Design: docs/design/platforms/android/controls.md#the-keyboards-focus
@MainActor
enum AndroidDisplacedFocus {
    private static var held: JavaObject?
    private static var depth = 0

    /// Runs one layout's arrangement; at the outermost one's end, a view not back in the window is let go.
    static func arranging(_ body: () -> Void) {
        depth += 1
        body()
        depth -= 1
        if depth == 0 {
            giveBack()
            held = nil
        }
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
}
