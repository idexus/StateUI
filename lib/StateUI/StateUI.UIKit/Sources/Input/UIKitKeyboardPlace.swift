// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUIHost

/// The keyboard docked at a screen's foot, as UIKit tells where it goes: the pages following it lay themselves out
/// again within its own animation. It holds no window and no view strongly.
/// Design: docs/design/platforms/uikit/pages.md#the-keyboard
@MainActor
enum UIKitKeyboardPlace {
    /// Where the keyboard goes, in its screen's coordinates; nil before it ever moved.
    private static var frame: CGRect?
    private static weak var keyboardScreen: UIScreen?

    /// The views laid out again as the keyboard moves, and the windows told of it, each in the order it came to
    /// follow: held weakly, the ones gone dropped as another comes and as the keyboard next moves.
    struct Follower { weak var view: UIView? }
    private struct Told { weak var window: UIWindow?; weak var element: MountedElement? }
    private(set) static var followers: [Follower] = []
    private static var windows: [Told] = []

    /// What hears the keyboard move, made with the first follower.
    private static var observer: NSObjectProtocol?

    /// Has `view` laid out again each time the keyboard moves, within the keyboard's animation.
    static func follow(_ view: UIView) {
        followers.removeAll { $0.view == nil }
        if !followers.contains(where: { $0.view === view }) { followers.append(Follower(view: view)) }
        observe()
    }

    static func follow(_ window: UIWindow, for element: MountedElement) {
        windows.removeAll { $0.window == nil }
        let told = Told(window: window, element: element)
        if let index = windows.firstIndex(where: { $0.window === window }) { windows[index] = told } else { windows.append(told) }
        observe()
        element.reportOnScreenKeyboard(height(over: window) > 0)
    }

    private static func observe() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardWillChangeFrameNotification, object: nil, queue: .main
        ) { note in
            let info = note.userInfo ?? [:]
            let end = (info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue
            let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0
            let curve = info[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt ?? 0
            let screen = note.object as? UIScreen
            MainActor.assumeIsolated { moved(to: end, on: screen, duration: duration, curve: curve) }
        }
    }

    /// How far the keyboard docked at the foot of `view`'s screen stands over `view`'s foot; nought while none does -
    /// one gone below the screen, or floating over it.
    static func height(over view: UIView) -> CGFloat {
        let window = (view as? UIWindow) ?? view.window
        guard let frame, let screen = window?.screen, stands(on: screen) else { return 0 }
        return max(0, view.bounds.maxY - view.convert(frame, from: screen.coordinateSpace).minY)
    }

    /// Whether a keyboard stands docked at the foot of `screen`: none gone below it, none floating over it.
    static func stands(on screen: UIScreen) -> Bool {
        guard let frame, keyboardScreen == nil || keyboardScreen === screen else { return false }
        let foot = screen.bounds.maxY
        return frame.minY < foot && frame.maxY >= foot - 1
    }

    /// The keyboard goes to `end`, and every follower lays itself out within its move.
    private static func moved(to end: CGRect?, on screen: UIScreen?, duration: Double, curve: UInt) {
        frame = end
        keyboardScreen = screen
        // The windows as they stand now: telling one may have another followed.
        for told in windows { if let window = told.window { told.element?.reportOnScreenKeyboard(height(over: window) > 0) } }
        followers.removeAll { $0.view == nil }
        let views = followers.compactMap(\.view)
        views.forEach { $0.setNeedsLayout() }
        UIView.animate(withDuration: duration, delay: 0, options: UIView.AnimationOptions(rawValue: curve << 16)) {
            views.forEach { $0.layoutIfNeeded() }
        }
    }
}
#endif
