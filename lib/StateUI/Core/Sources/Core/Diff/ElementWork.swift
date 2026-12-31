// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One element's work handed between the walk's bounded steps.
/// Design: docs/design/core/identity-and-diffing.md#the-walks-stack
@MainActor
final class ElementWork {
    let id: ElementID
    let rendered: RenderedNode?
    let forced: Bool

    let start: Int
    var builtFrom: Int

    let atPageRoot: Bool
    let pagePlacer: NodeType?
    let outerScene: OpenScene?

    let builds: Int
    let key: PathNumber?
    let identity: AuthoredIdentity?

    /// The handle the parent pinned on the element.
    let pinned: ControlAddress?

    let authored: Node
    var node: Node

    var pushed = 0
    var entered = 0
    var inspected = false

    var enablement: Enablement?

    /// Whether the element put an enablement on the walk - read in a frame of its own, not the walk's.
    var holdsEnablement: Bool { enablement != nil }

    var branch: [BranchKey] = []

    var views: [BuiltView] = []
    var seen: [ObjectIdentifier: ObjectIdentifier] = [:]

    var placeholder: Node?

    var expanded: Node?

    /// The element as its views made it, before its content is made: what it is described again from where what
    /// it alone reads moves - a state's own, or what its control states follow.
    var madeByViews: Node?

    var refused = false

    var ownReads: Set<ObjectIdentifier> = []

    var reads: Set<ObjectIdentifier> = []
    var derived: [AnyObject] = []

    var frame: BuildScope.Frame?
    var within: BuildScope.Frame?

    var pageValues: PageValues?
    var described: (children: [RenderedNode], patch: HostPatch)?

    var activity: ControlActivity?

    /// The control whose content this slot holds, on the walk's stack while its views are walked.
    var contentOwner: ControlOwner?
    var enteredContent = false
    var pendsContent = false
    var controlState: InternedName?
    var covered: [PropertyKey] = []
    var engines: [Int] = []
    var previous: RenderedNode?
    var splitSizes: SplitSizeRecord?
    var scoped: ScopedIdentities?
    var reservedKey: AuthoredIdentity?
    var movedWithinScope = false
    var kept = ElementRuns()
    var events: [EventKey: Int] = [:]
    var driven: [PropertyKey: HostStateAttachment] = [:]
    var consumed: [HostStateAttachment] = []
    var layout: (slot: UInt64, revision: UInt64)?
    var canvas: CanvasProgram.Stamp?
    var interaction: HostInteraction?
    var pressEffect: HostPressEffect?

    var conversions: [Conversion] = []

    /// The numbers this build gave the values the element offers.
    var valueNumbers: ValueNumbers.Given?
    var patch: HostPatch
    var menuKey: MenuKeys.Key?

    init(
        id: ElementID, rendered: RenderedNode?, node: Node, forced: Bool, atPageRoot: Bool,
        pagePlacer: NodeType?, outerScene: OpenScene?, start: Int
    ) {
        self.id = id
        self.rendered = rendered
        self.forced = forced
        self.start = start
        builtFrom = start
        self.atPageRoot = atPageRoot
        self.pagePlacer = pagePlacer
        self.outerScene = outerScene
        builds = (rendered?.builds ?? 0) + 1
        key = node.key
        identity = node.identity
        pinned = node.control
        authored = node
        self.node = node
        placeholder = node.composed != nil || node.producer != nil ? node : nil
        patch = HostPatch(id: id, type: node.type)
    }
}
