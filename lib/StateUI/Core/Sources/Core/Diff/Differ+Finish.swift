// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Differ {
    /// The element as it now stands, its children walked.
    @inline(never)
    func finish(_ work: ElementWork, children: [RenderedNode]) -> (node: RenderedNode, patch: HostPatch) {
        let node = work.node
        // Described whole, it is told no law it inherits: the one before is not remembered as told.
        let told = work.patch.fresh ? nil : work.previous
        let result = RenderedNode(
            id: work.id,
            type: node.type,
            properties: node.properties,
            events: work.events,
            law: work.patch.layoutMotion?.law ?? told?.law ?? .inherited,
            lanes: work.patch.layoutMotion?.lanes ?? told?.lanes ?? .all,
            key: work.key,
            views: work.views,
            placeholder: work.placeholder,
            view: work.within?.view,
            reads: work.reads,
            builds: work.builds,
            provided: Array(scope.suffix(work.pushed)),
            seen: work.seen,
            watched: node.watches.map(\.value),
            engines: work.engines,
            driven: work.driven,
            derived: work.derived,
            children: children
        )
        result.valueNumbers = work.valueNumbers
        result.consumed = work.consumed
        result.layout = work.layout
        result.canvas = work.canvas
        result.interaction = work.interaction
        result.pressEffect = work.pressEffect
        result.shown = ShownReading.settled(
            node.shownReadings, kept: work.previous?.shown ?? [], driving: node.driven.mapValues(\.driving), on: node.type)
        if result.shown.map(\.property) != (work.previous?.shown ?? []).map(\.property) { readsChanged = true }
        result.conversions = work.conversions
        result.ownControl = node.control
        result.identity = work.identity
        result.requestedFrames = node.frameRequest != nil
        if result.requestedFrames || work.previous?.requestedFrames == true {
            work.patch.frames = .replace(node.frameRequest)
        }
        result.menuKey = work.menuKey
        if work.patch.fresh || work.patch.replace { work.patch.menuKey = work.menuKey?.host }
        result.expanded = work.expanded
        result.refused = work.refused
        result.enablement = work.enablement
        result.branch = work.branch
        result.ownReads = work.ownReads
        result.pagePlacer = work.pagePlacer
        result.atPageRoot = work.atPageRoot
        result.wrapsPageContent = node.wrapsPageContent
        result.activity = work.activity
        result.contentOwner = work.contentOwner
        result.runs = work.kept
        pin(
            work.pinned, node.control, inside: work.views.dropFirst(), on: work.kept, type: node.type,
            items: node.itemIdentities, insteadOf: work.rendered)
        result.splitSizes = work.splitSizes
        result.controlState = work.controlState
        result.covered = work.covered

        // What it says of the page it is the view of: a wrapper what its content says, its own over that.
        result.ownPageValues = work.atPageRoot ? work.pageValues : nil
        result.pageValues = Self.forwardedPageValues(of: result, content: children.first)

        // What it runs as it leaves: this build's closures, the newest; and what it hears.
        replaceDrop(work.previous?.localDrop, with: node.localDrop)
        result.localDrop = node.localDrop
        result.destroying = node.destroying
        result.hostEvents = node.hostEvents

        // What an identity scope it holds came to, and what a walk asks of it before entering it.
        result.scopedEntries = work.scoped?.current
        result.identityKeys = node.identityKeys
        result.summarize()

        return (result, work.patch)
    }

    /// What `element` forwards of its page, `content` its first child: off a page's content path nothing; an anchor
    /// what it holds says; a wrapper what its content says, its own over that; any other view its own. Worked out
    /// as it is described, and again as a walk returns from its content.
    /// Design: docs/design/views/pages.md#what-a-view-says-of-its-page
    static func forwardedPageValues(of element: RenderedNode, content: RenderedNode?) -> PageValues? {
        guard element.atPageRoot else { return nil }
        if element.type == .anchor { return content?.pageValues }
        guard element.wrapsPageContent else { return element.ownPageValues }
        guard let said = content?.pageValues else { return element.ownPageValues }
        return element.ownPageValues.map { said.merged(under: $0) } ?? said
    }
}
