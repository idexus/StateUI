// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What one chain reaching a scroller gives it: what it keeps clear of it and the surfaces it stands over its edges.
struct ChainContribution {
    let head: Weak<MountedElement>
    let clearance: Clearance
    let edges: [RoomSide: [EdgeSurface]]
}

extension MountedElement {
    /// Told this view's holder places its children by `chain`: the scroller the chain's content is, or holds alone,
    /// keeps the chain's clearance as its first inset's part; and where the chain stands otherwise than when this
    /// holder last placed by it, every view below this one on the path lays its children out again, its own frame
    /// as it stood. Called by the holder of every view on a chain's path as it places, before it places a child.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    public func placesChildren(by chain: InsetChainPlaces) {
        Self.keepChainClear(chain, head: insetChainHead)
        guard chainStood != chain.standing else { return }
        chainStood = chain.standing
        for view in chain.path.drop(while: { $0 !== self }).dropFirst() { view.native.layOutAgain() }
    }

    /// Has the scroller `chain`'s content is, or holds alone, keep the chain's clearance as `head`'s contribution to
    /// its one chain part - in one update, the part standing there replaced, and the room's own part let go where this
    /// is the room's chain - and has the scroller `head` reached before keep what is left of its part.
    private static func keepChainClear(_ chain: InsetChainPlaces, head: MountedElement?) {
        // One leaving is drawn as it stood until it is gone: it hands its scroller nothing, and the tree no hold on it.
        guard let head, head.lifecycle == .active else { return }
        for view in chain.path where view !== head {
            (view.chainScroller, view.stillSurfaces) = (nil, nil)
            head.takeGrounds(of: view)
        }
        let scroller = chain.content?.pageScroller
        let kept = head.chainScroller.flatMap { head.tree?.element(mount: $0) }
        head.chainScroller = scroller?.mount
        if let kept, kept !== scroller { kept.keepLiveChainPart() }
        let shows = chain.content.flatMap(chain.frame(of:)) != nil && !head.isParked
        head.stillSurfaces = scroller == nil && shows ? chain.edges : nil
        head.stillEdgesTurned()
        guard let scroller, !head.isParked else { return }
        if let tree = scroller.tree, !tree.chainScrollers.contains(where: { $0 === scroller }) {
            tree.chainScrollers.append(scroller)
        }
        scroller.chainContributions[head.mount] = ChainContribution(
            head: Weak(head), clearance: chain.clearance, edges: chain.edges)
        scroller.keepLiveChainPart()
    }

    /// The grounds `former` had its layers show as it began the chain are this first inset's to turn from here on.
    private func takeGrounds(of former: MountedElement) {
        for mount in former.groundedLayers {
            guard let layer = tree?.element(mount: mount), layer.groundOwner == former.mount else { continue }
            layer.groundOwner = self.mount
            groundedLayers.insert(mount)
        }
        former.groundedLayers = []
    }

    /// Keeps as this scroller's one chain part the widest, side by side, of what the chains reaching it keep clear of
    /// it - each from its edge, so the widest is all they cover together - in one update; with none left, the part
    /// stands for a chain still reaching it to replace, and goes where none does. `whereOneWent` keeps it as it stands
    /// unless a contribution went.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func keepLiveChainPart(whereOneWent: Bool = false) {
        let before = chainContributions.count
        chainContributions = chainContributions.filter { $0.value.head.object?.reaches(self) == true }
        guard native.insetScroller != nil, !whereOneWent || chainContributions.count < before else { return }
        guard !chainContributions.isEmpty else {
            if before > 0, !reachedByAChain { keepClear(chain: nil) }
            return
        }
        let part = chainContributions.keys.sorted().reduce(into: Clearance.none) { part, key in
            guard let each = chainContributions[key]?.clearance else { return }
            part = Clearance(top: max(part.top, each.top), left: max(part.left, each.left),
                             bottom: max(part.bottom, each.bottom), right: max(part.right, each.right))
        }
        keepClear(chain: part)
    }

    /// Has this scroller keep clear in one update what the chains reaching it take - nil for none - and what its room
    /// does: its own part as it stands now, or none where the chain at its content keeps the whole. One leaving is
    /// drawn as it stood until it is gone, so it keeps what it kept.
    /// Design: docs/design/host/layout.md#a-rooms-chain
    func keepClear(chain: Clearance?) {
        guard let native = native.insetScroller else { return }
        guard lifecycle == .active else { return scrollEdgesTurned() }
        if let room = roomKeepingIt {
            let keeps = chain == nil || room.roomChainHead == nil
            native.roomKeepsItsPart(keeps)
            native.keepClear(room: keeps ? room.ownClearance : .none, chain: chain)
        } else {
            native.keepClear(room: native.scrollClearances.room, chain: chain)
        }
        scrollEdgesTurned()
    }

    /// Has each chain seeking its scroller through this view, whose children turned, lay out again where it finds
    /// another there than it last placed by, or none - though this view stands as it stood - and the room whose content
    /// path they stand on where it finds other than it last stood its content by.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func chainScrollerTurned() {
        if isRoom { return contentPathTurned() }
        var (child, each) = (self, parent)
        while let element = each {
            if element.isRoom { return element.contentPathTurned() }
            let forwards = element.forwardsContent(to: child)
            guard forwards || element.type != .safeAreaInset && element.arrangedChildren.count == 1 else { return }
            if element.type == .safeAreaInset, element.chainStood != nil, element.insetChainHead === element,
               InsetPath(from: element).content?.pageScroller?.mount != element.chainScroller {
                element.native.layOutAgain()
            }
            (child, each) = (element, element.parent)
        }
    }

    /// Whether this inset reaches `scroller` as the tree stands now - active, the first of its chain, out of any scope's
    /// keeping, the chain's content the scroller or holding it alone - whatever it last placed by.
    func reaches(_ scroller: MountedElement) -> Bool {
        lifecycle == .active && insetChainHead === self && !isParked
            && InsetPath(from: self).content?.pageScroller === scroller
    }

    /// Whether this view stands in the private structure of a scope above it - its keeping - with whatever chain holds
    /// it there.
    var isParked: Bool {
        var (child, each) = (self, parent)
        while let element = each {
            if element.wrapsContent, !element.standsContentInItsOwnRoom, !element.standsOnItsPath(child) { return true }
            (child, each) = (element, element.parent)
        }
        return false
    }

    /// Whether this scroller stands in the tree as what a chain's content is, or holds alone - a scroller parked by an
    /// identity scope, alone or with its chain, stands on no chain's path.
    var reachedByAChain: Bool {
        guard lifecycle == .active, !isParked else { return false }
        var each = parent
        while let element = each {
            if element.type == .safeAreaInset, let head = element.insetChainHead,
               InsetPath(from: head).content?.pageScroller === self {
                return true
            }
            each = element.parent
        }
        return false
    }
}

extension MountedTree {
    /// The scrollers keeping a chain's part let it go once a patch is applied where no chain reaches them any more - a
    /// chain taken away, its successor never placed, the scroller parked or gone; one a chain still reaches keeps it
    /// for that chain to replace as it places.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func letGoOfUnreachedChainParts() {
        chainScrollers = chainScrollers.filter { scroller in
            if scroller.reachedByAChain {
                scroller.keepLiveChainPart(whereOneWent: true)
                return true
            }
            scroller.chainContributions = [:]
            scroller.keepClear(chain: nil)
            return false
        }
    }
}
