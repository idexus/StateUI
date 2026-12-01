// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The user's input to the view, heard by the host layer's rule (`MountedElement.hearing`, `hear`).
/// Design: docs/design/platforms/android/controls.md#gestures
extension AndroidElement {
    /// A tap is the view's press, taken as a button takes one - its click only where no touch makes it: a screen
    /// reader's, the keyboard's; runs of taps, a press dragged, a pinch and the pointer are the listener's.
    func configureGestures() {
        guard let view else { return }
        // A part its workspace carries is dragged as Android's own drag and drop, its shadow under the finger.
        let carried = element.isCarriedByWorkspace
        let hearing = carried ? element.hearing.subtracting([.drags]) : element.hearing
        let count = max(1, element.whole(.tapCount) ?? 1)
        let heard: (HeardInput) -> Bool = { [weak self] heard in
            guard let self, let host else { return false }
            return element.hear(heard, in: host.runtime)
        }
        view.setTapped(hearing.contains(.taps) && count == 1 ? { _ = heard(.tap(run: 0)) } : nil)
        view.hear(hearing, countsTaps: count > 1, heard)
        view.offer(element.dragAndDropOffer, carriesPart: carried) { _ = heard($0) }
    }
}
