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

    /// The views laid out again as the keyboard moves.
    private static let followers = NSHashTable<UIView>.weakObjects()

    private static let windows = NSMapTable<UIWindow, MountedElement>.weakToWeakObjects()

    /// What hears the keyboard move, made with the first follower.
    private static var observer: NSObjectProtocol?

    /// Has `view` laid out again each time the keyboard moves, within the keyboard's animation.
    static func follow(_ view: UIView) {
        followers.add(view)
        observe()
    }

    static func follow(_ window: UIWindow, for element: MountedElement) {
        windows.setObject(element, forKey: window)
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
        // The windows as they stand now: telling one may have another followed, which changes the table walked.
        for window in windows.keyEnumerator().allObjects.compactMap({ $0 as? UIWindow }) {
            windows.object(forKey: window)?.reportOnScreenKeyboard(height(over: window) > 0)
        }
        let views = followers.allObjects
        views.forEach { $0.setNeedsLayout() }
        UIView.animate(withDuration: duration, delay: 0, options: UIView.AnimationOptions(rawValue: curve << 16)) {
            views.forEach { $0.layoutIfNeeded() }
        }
    }
}
#endif
