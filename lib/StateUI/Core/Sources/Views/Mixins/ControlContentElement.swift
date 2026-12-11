// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a control standing an author's views in place of its words and picture shares - a button, a toggle, whose
/// switch or box stands beside them, and a link, whose address and one opening stay its own. The content is
/// written in the control's initializer, after what the control is for:
///
///     Button("My account", action: openAccount) {
///         HStack {
///             Text("My account")
///             Spacer()
///             Image(.forward)
///         }
///     }
public protocol ControlContentElement: ModifiableElement {
    /// The node type a control of this kind is described with where it holds content: who a part's `of:` names as
    /// its owner.
    static var contentOwner: NodeType { get }
}

extension Node {
    /// Stands `content` as the control's own content, in its slot.
    mutating func stand<Content: Views>(content: @escaping () -> Content) {
        stand(slot: ControlContentSlot { content().nodes }.node)
    }
}

/// The slot holding a control's content, made when the differ describes it.
/// Design: docs/design/views/controls.md#a-controls-own-content
struct ControlContentSlot: ElementView {
    var node = Node(contract: ControlContentContract.self)

    init(content: @escaping () -> [Node]) {
        node.producer = content
    }
}
