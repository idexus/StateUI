// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The user's input to the view, heard by the host layer's rule (`MountedElement.hearing`, `hear`).
/// Design: docs/design/platforms/uikit/input.md
extension UIKitElement {
    func configureGestures() {
        guard let view else { return }
        // A private value is dragged as UIKit's own drag and drop, its picture lifted under the finger.
        let hearing = element.carriesLocalValue ? element.hearing.subtracting([.drags]) : element.hearing
        defer {
            listening?.wait(element.longPressDuration)
            listening?.countsRuns = element.countsTapRuns
        }
        configureDragAndDrop(on: view)
        guard hearing != (listening?.hearing ?? []) else { return }
        let listening = listening ?? UIKitListening(view: view)
        listening.onHeard = { [weak self] heard in
            guard let self, let host else { return false }
            return element.hear(heard, in: host.runtime)
        }
        listening.handWay = { [weak self] in self?.element.handWay }
        listening.takesHand = { [weak self] first in self?.element.takesHand(first: first) ?? false }
        listening.handSpace = { [weak self] in (self?.element.handSpace?.native as? UIKitElement)?.view }
        listening.listen(for: hearing)
        self.listening = hearing.isEmpty ? nil : listening
    }

    /// The drag between views the view offers and takes (`MountedElement.dragAndDropOffer`).
    private func configureDragAndDrop(on view: UIView) {
        let offered = element.dragAndDropOffer, carried = element.carriesLocalValue
        guard offered != (dragAndDrop?.offered ?? .none) || carried != (dragAndDrop?.carriesPart ?? false) else { return }
        let dragAndDrop = dragAndDrop ?? UIKitDragAndDrop(view: view) { [weak self] heard in
            guard let self, let host else { return }
            element.hear(heard, in: host.runtime)
        }
        dragAndDrop.offer(offered, carriesPart: carried)
        // The surface owning the part is the host layer's to say: the one its source offers it to, no surface around.
        dragAndDrop.owner = { [weak self] in (self?.element.localDropTarget?.native as? UIKitElement)?.view }
        self.dragAndDrop = offered == .none && !carried ? nil : dragAndDrop
    }
}
#endif
