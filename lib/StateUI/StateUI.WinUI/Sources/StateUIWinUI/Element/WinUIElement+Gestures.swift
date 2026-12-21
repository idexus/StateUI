// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// The user's input to the view, heard by the host layer's rule (`MountedElement.hearing`, `hear`).
/// Design: docs/design/platforms/winui/input.md
extension WinUIElement {
    func configureGestures() {
        guard let view else { return }
        let heard: (HeardInput) -> Bool = { [weak self] heard in
            guard let self, let host else { return false }
            return element.hear(heard, in: host.runtime)
        }
        // A pointer's run is the window's, as Windows counts a double click (`placeInRun`).
        view.tapRun = element.countsTapRuns ? { [weak self] point, time in
            guard let self, let window = element.enclosing(type: .window) else { return 1 }
            return window.placeInRun(ofTapAt: point, time: time, measured: WinUIView.doubleTap)
        } : nil
        // A private value is dragged as WinUI's own drag and drop, its picture under the pointer.
        let carried = element.carriesLocalValue
        // A trackpad's fingers reach the view along every way its hand takes - its numbers' and its own drag's.
        view.hear(carried ? element.hearing.subtracting([.drags]) : element.hearing, way: element.handTakesWay, heard)
        view.offer(element.dragAndDropOffer, carriesPart: carried) { _ = heard($0) }
        // The surface owning the part is the host layer's to say: the one its source offers it to, no surface around.
        let owner = carried ? (element.localDropTarget?.native as? WinUIElement)?.view?.handle : nil
        stateui_winui_part_owner(view.handle, owner)
    }
}
