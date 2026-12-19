// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The user's input to the view, heard by the host layer's rule (`MountedElement.hearing`, `hear`).
/// Design: docs/design/platforms/gtk/input.md
extension GTKElement {
    func configureGestures() {
        guard let view else { return }
        let heard: (HeardInput) -> Bool = { [weak self] heard in
            guard let self, let host else { return false }
            return element.hear(heard, in: host.runtime)
        }
        view.handSpace = { [weak self] in (self?.element.handSpace?.native as? GTKElement)?.view?.widget }
        // A private value is dragged as GTK's own drag and drop, the widget's picture under the pointer.
        let carried = element.carriesLocalValue
        // A pointer's run is the window's, as a desktop counts a double click (`placeInRun`).
        let widget = view.widget
        let tapRun: ((Point, Duration) -> Int)? = element.countsTapRuns ? { [weak self] point, time in
            guard let self, let window = element.enclosing(type: .window) else { return 1 }
            return window.placeInRun(ofTapAt: point, time: time, measured: GTKListening.doubleClick(of: widget))
        } : nil
        view.hear(
            carried ? element.hearing.subtracting([.drags]) : element.hearing, longPressAfter: element.longPressDuration,
            countingRuns: tapRun, heard)
        // The surface owning the part is the host layer's to say: the one its source offers it to, no surface around.
        view.offer(element.dragAndDropOffer, carriesPart: carried, owner: { [weak self] in
            (self?.element.localDropTarget?.native as? GTKElement)?.view?.widget
        }) { _ = heard($0) }
    }
}
