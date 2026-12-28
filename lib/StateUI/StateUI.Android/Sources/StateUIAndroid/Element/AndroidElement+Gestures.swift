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
        // A private value is dragged as Android's own drag and drop, its shadow under the finger.
        let carried = element.carriesLocalValue
        let hearing = carried ? element.hearing.subtracting([.drags]) : element.hearing
        let counts = element.countsTapRuns
        let heard: (HeardInput) -> Bool = { [weak self] heard in
            guard let self, let host else { return false }
            return element.hear(heard, in: host.runtime)
        }
        view.setTapped(hearing.contains(.taps) && !counts ? { _ = heard(.tap(run: 0)) } : nil)
        view.hear(hearing, countsTaps: counts, heard)
        let changed = view.carriesPart != carried
        view.offer(element.dragAndDropOffer, carriesPart: carried) { _ = heard($0) }
        if let button = view as? AndroidButtonView {
            button.enclosingDrag = { [weak self] in self?.enclosingDrag }
            button.longPressChanged()
        }
        if changed { updateChildDrags() }
    }

    private var enclosingDrag: AndroidView? {
        var ancestor = parent
        while let current = ancestor {
            if current.element.carriesLocalValue { return current.view }
            ancestor = current.parent
        }
        return nil
    }

    private func updateChildDrags() {
        for child in children where !child.element.carriesLocalValue {
            if let button = child.view as? AndroidButtonView { button.longPressChanged() }
            else { child.updateChildDrags() }
        }
    }
}
