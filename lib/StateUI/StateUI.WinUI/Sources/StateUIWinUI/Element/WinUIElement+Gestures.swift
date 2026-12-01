// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The user's input to the view, heard by the host layer's rule (`MountedElement.hearing`, `hear`).
/// Design: docs/design/platforms/winui/input.md
extension WinUIElement {
    func configureGestures() {
        guard let view else { return }
        let heard: (HeardInput) -> Bool = { [weak self] heard in
            guard let self, let host else { return false }
            return element.hear(heard, in: host.runtime)
        }
        view.countsRuns = (element.number(.tapCount) ?? 1) > 1
        // A part its workspace carries is dragged as WinUI's own drag and drop, its picture under the pointer.
        let carried = element.isCarriedByWorkspace
        view.hear(carried ? element.hearing.subtracting([.drags]) : element.hearing, way: element.handWay, heard)
        view.offer(element.dragAndDropOffer, carriesPart: carried) { _ = heard($0) }
    }
}
