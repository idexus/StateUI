import StateUI

@MainActor enum DeskPaneSizing {
    static func child(_ view: AnyView, node: DeskNode, axis: DeskAxis) -> AnyView {
        var child = view.id(node.id).splitLength(node.slot.length)
        if axis == .row {
            if node.slot.minimum > 0 { child = child.minimumWidth(node.slot.minimum) }
            if let maximum = node.slot.maximum { child = child.maximumWidth(maximum) }
        } else {
            if node.slot.minimum > 0 { child = child.minimumHeight(node.slot.minimum) }
            if let maximum = node.slot.maximum { child = child.maximumHeight(maximum) }
        }
        return child
    }
}
