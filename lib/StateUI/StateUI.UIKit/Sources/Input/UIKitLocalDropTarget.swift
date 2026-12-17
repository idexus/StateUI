// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit

/// The local values a surface accepts: a private drag of one of its own descendant views.
@MainActor
final class UIKitLocalDropTarget: NSObject, UIDropInteractionDelegate {
    private weak var surface: UIView?

    init(surface: UIView) {
        self.surface = surface
    }

    /// Whether the local source stands inside this surface.
    func takes(_ session: any UIDropSession) -> Bool {
        guard let surface, let source = session.localDragSession?.localContext as? UIView else { return false }
        return source.isDescendant(of: surface)
    }

    func dropInteraction(_ interaction: UIDropInteraction, canHandle session: any UIDropSession) -> Bool { takes(session) }

    func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: any UIDropSession) -> UIDropProposal {
        let refused = (surface as? UIKitZStackView)?.refusesLocalValue == true
        return UIDropProposal(operation: takes(session) && !refused ? .move : .forbidden)
    }

    func dropInteraction(_ interaction: UIDropInteraction, performDrop session: any UIDropSession) {}
}
#endif
