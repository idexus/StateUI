// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a control standing an author's views in place of its words and picture shares - a button, a menu's button,
/// a toggle, whose switch or box stands beside them, and a link, whose address and one opening stay its own.
///
///     Button("My account", action: openAccount)
///         .content {
///             HStack {
///                 Text("My account")
///                 Spacer()
///                 Image(.platform(.forward))
///             }
///         }
public protocol ControlContentElement: ModifiableElement {
    /// The node type a control of this kind is described with where it holds content: who a part's `of:` names as
    /// its owner. A menu's is its button's.
    static var contentOwner: NodeType { get }
}

extension ControlContentElement {
    /// The views the control shows in place of its words and picture: passive ones - words, pictures, shapes and
    /// the layouts holding them. The control keeps what it is for, its name to assistive technology, its frame and
    /// its focus; a menu and a bar show its words and its picture, and never make the content.
    ///
    /// Written again, it stands in place of the content written before.
    ///
    /// - Parameter content: the views, made where the control stands on a page.
    public func content<Content: Views>(@ViewBuilder _ content: @escaping () -> Content) -> Modified {
        modified {
            $0.stand(slot: ControlContentSlot { content().nodes }.node)
        }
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
