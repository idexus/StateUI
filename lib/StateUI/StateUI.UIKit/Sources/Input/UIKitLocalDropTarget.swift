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

    /// Whether this surface owns the local source's part: the host layer's owner, no surface around it.
    func takes(_ session: any UIDropSession) -> Bool {
        guard let surface, let source = session.localDragSession?.localContext as? UIView else { return false }
        return UIKitDragAndDrop.owner(of: source) === surface
    }

    func dropInteraction(_ interaction: UIDropInteraction, canHandle session: any UIDropSession) -> Bool { takes(session) }

    /// What the surface answers a drag of the view `source` where it stands now: a move of a part it owns, forbidden
    /// where its proposal refuses the value, and forbidden for any other.
    func operation(carrying source: UIView?) -> UIDropOperation {
        guard let surface, let source, UIKitDragAndDrop.owner(of: source) === surface else { return .forbidden }
        return (surface as? UIKitZStackView)?.refusesLocalValue == true ? .forbidden : .move
    }

    func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: any UIDropSession) -> UIDropProposal {
        UIDropProposal(operation: operation(carrying: session.localDragSession?.localContext as? UIView))
    }

    func dropInteraction(_ interaction: UIDropInteraction, performDrop session: any UIDropSession) {}
}
#endif
