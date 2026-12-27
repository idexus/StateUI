// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What changed about one element, and about the elements under it.
///
/// Every update field is empty or optional when it did not change, so an
/// element that is only carrying the path down to a changed child is two
/// fields wide. The one rule every host reads a change by: **absence means
/// unchanged**; what is described whole - a complete message, a subtree under
/// `scopedIdentity` - holds only what it names. A property removed from an element
/// is named explicitly in `clearedProperties`; replacement is reserved for changes a control cannot
/// accept in place.
@_spi(Host) public struct HostPatch: Sendable {
    /// Stable identity used to find or retain the native control.
    public let id: ElementID

    /// The kind of native control or structural element this patch describes.
    public let type: NodeType

    /// The authored identity by which menus compose across page levels. Present on a complete named menu or
    /// entry, including resync and replacement; nil on a partial patch means unchanged. An identity change makes
    /// another element, so an unnamed replacement starts with no key.
    public var menuKey: HostMenuKey?

    /// What the element asks of the frames: its key and what it collects. Nil means unchanged - nothing asked, in a complete message.
    public var frames: HostFrameUpdate?

    /// The native control cannot be updated into what the node now says, so the
    /// host discards it and builds it again from this complete patch.
    ///
    /// Set where the element is another kind: its type, the views composed into it, how a button opens or
    /// whether it holds an address, a member a host makes its control by (`remakes`), or a lost one no
    /// host-neutral operation puts back (not `cleared`). Every other lost property is named in
    /// `clearedProperties` instead, which costs one property rather than the element and its subtree.
    public var replace = false

    /// Whether this render brings the complete element. Renderer-only merge
    /// bookkeeping; it is not part of the host contract and never crosses a
    /// typed boundary.
    var fresh = false

    /// The element, kept by an identity scope, is described whole with all it holds: made, made anew, gone to another parent, or
    /// gone and back within the one message. A change of one that stays says nothing here.
    public internal(set) var scopedIdentity = false

    /// Whether the element wraps its content: its first child as written is the content, standing for it, and its
    /// other children are its own - an inset's layer, a scope's parking place. Nil means unchanged - none, in a
    /// complete message.
    public var wrapsContent: Bool?

    /// Only the properties that changed. All of them where the element is described
    /// whole: new, replaced, under `scopedIdentity`, or in a complete message.
    public var properties: [PropertyKey: MemberValue] = [:]

    /// The properties this element described last render and does not
    /// describe now, in name order.
    ///
    /// The host clears each one, so what the modifier stood for goes back to
    /// that native control's default. Without this a property that has gone
    /// away has nothing arriving to overwrite it, and the only honest answer
    /// left is to build the control again. In a complete message the host
    /// clears as well every property it holds that `properties` does not name.
    public var clearedProperties: [PropertyKey] = []

    /// The properties among `properties` the host is to move to rather than
    /// assign, and how.
    ///
    /// A moved property is ordinary in every other respect: its target is in
    /// `properties`, the differ compares it normally, and a host that ignores
    /// this field simply snaps to that target.
    public var describedMotions: [PropertyKey: HostDescribedMotion] = [:]

    /// The properties driven to a state, sent whole whenever the set changed.
    ///
    /// Nil means unchanged - none, in a complete message; `.replace([:])` means
    /// forget every attachment.
    public var driven: HostDrivenUpdate?

    /// The states whose channel this element follows with no property showing them - an engine following a
    /// channel, a reading - sent whole whenever the set changed. Each is a consumer of its state's channel, which
    /// the host carries and reports as for a property.
    ///
    /// Nil means unchanged - none, in a complete message; `.replace([])` lets every one go.
    public var consumed: HostConsumedUpdate?

    /// The layout program the element runs, sent when its description made another, and `.clear` when it runs
    /// none any more. Nil means unchanged - none, in a complete message.
    /// Design: docs/design/core/layout-program.md#the-program
    public var layout: HostLayoutUpdate?

    /// A canvas program to install or clear. An omitted change keeps the current program in a sparse patch.
    public var canvas: HostCanvasUpdate?

    /// What the user's hand moves on the element, sent when it changed, and `.clear` when the hand moves nothing
    /// any more. Nil means unchanged - nothing, in a complete message.
    /// Design: docs/design/views/interaction.md#what-the-host-is-handed
    public var interaction: HostInteractionUpdate?

    /// The complete event map, sent when the set of handled events changed, and where the element is described whole.
    /// Nil means unchanged - none, in a complete message; `.replace([:])` removes
    /// every handler.
    public var events: HostEventUpdate?

    /// How this element's children animate when it puts them somewhere new, sent when
    /// it changed - by the application, a layout placing children, or a `.motionLaw(_:)`.
    /// Nil means unchanged - the inherited motion, in a complete message.
    public var layoutMotion: HostLayoutMotion?

    /// The sparse or complete change to this element's children.
    public var children: HostChildrenUpdate = .unchanged
}

/// A property transition accompanying its target value.
@_spi(Host) public struct HostDescribedMotion: Equatable, Sendable {
    /// How the property moves to its target.
    public let law: MotionLaw

    init(law: MotionLaw) {
        self.law = law
    }
}

/// A changed movement law for children placed by a layout.
@_spi(Host) public struct HostLayoutMotion: Equatable, Sendable {
    /// How the child placement moves.
    public let law: MotionLaw

    /// Which placement coordinates move under that law.
    public let lanes: MotionLanes
}

/// How a sparse patch changes an element's children.
@_spi(Host) public enum HostChildrenUpdate: Sendable {
    /// The children and their order did not change.
    case unchanged

    /// Only these existing or new descendants changed.
    case changed([HostPatch])

    /// The complete child arrangement, in this order.
    case arranged([HostPatch])
}

extension HostChildrenUpdate: RandomAccessCollection {
    /// The integer position of a patch in this update's payload.
    public typealias Index = Int

    /// The first index in the update's patch payload.
    public var startIndex: Int { patches.startIndex }

    /// One past the last index in the update's patch payload.
    public var endIndex: Int { patches.endIndex }

    /// A patch in the sparse or arranged payload.
    public subscript(position: Int) -> HostPatch { patches[position] }
}

/// How a sparse patch changes host-driven state attachments.
/// Boxed, so a patch - copied on every level of a tree being mounted - grows by none of it.
/// Design: docs/design/views/styles.md#a-state-over-a-binding
@_spi(Host) public indirect enum HostDrivenUpdate: Sendable {
    /// Replaces the complete attachment map, and which of them a state the control is in covers, in name order; an
    /// empty map removes every attachment.
    case replace([PropertyKey: HostStateAttachment], covered: [PropertyKey] = [])

    /// The attachments stand; a state the control is in covers these, in name order, and none of the others. While
    /// covered, the host shows the value in `properties` in place of the state's, and the state's channel goes on.
    case cover([PropertyKey])

    /// This update followed by `later`, as one message.
    static func merging(_ earlier: Self?, with later: Self?) -> Self? {
        guard case .cover(let covered)? = later, case .replace(let ties, _)? = earlier else { return later ?? earlier }

        return .replace(ties, covered: covered)
    }
}

/// How a sparse patch changes the channels an element follows with no property.
@_spi(Host) public enum HostConsumedUpdate: Equatable, Sendable {
    /// Replaces the complete set, in the states' order; an empty one lets every channel go.
    case replace([HostStateAttachment])
}

/// How a sparse patch changes native event handlers.
@_spi(Host) public enum HostEventUpdate: Sendable {
    /// Replaces the complete event map; an empty map removes every handler.
    case replace([EventKey: Int32])
}
