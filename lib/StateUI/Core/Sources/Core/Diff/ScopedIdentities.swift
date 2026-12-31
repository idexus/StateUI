// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The previous and current declarations of the identities reserved by one enclosing layout.
@MainActor
final class ScopedIdentities {
    struct Entry {
        let written: Node
        let rendered: RenderedNode
        let parent: [ElementID]
        let providers: [(key: ObjectIdentifier, object: AnyObject)]
        /// The kept views known to be written in it, by their keys: those met as it was last walked, one left out for its other place
        /// too - and, while it is set aside, those known before.
        let reservations: Set<AuthoredIdentity>
    }

    private let keys: [AuthoredIdentity]
    private let reserved: Set<AuthoredIdentity>
    let keysChanged: Bool
    let previous: [AuthoredIdentity: Entry]
    var current: [AuthoredIdentity: Entry] = [:]
    private var claimed: Set<AuthoredIdentity> = []

    /// The keys met, in the order of the walk, one left out for its other place too.
    private var met: [AuthoredIdentity] = []

    init(keys: [AuthoredIdentity], before: RenderedNode?) {
        var unique: Set<AuthoredIdentity> = []
        self.keys = keys.filter { unique.insert($0).inserted }
        reserved = unique
        keysChanged = keys != before?.identityKeys
        previous = before?.scopedEntries ?? [:]
    }

    func reserves(_ key: AuthoredIdentity) -> Bool { reserved.contains(key) }

    /// Whether `holder`, carried as it stands, would keep a view this walk has shown elsewhere: it is built again without it.
    func wouldRepeat(in holder: RenderedNode) -> Bool {
        guard !claimed.isEmpty, holder.visitedAlways, holder.scopedEntries == nil else { return false }
        return holder.children.contains { child in
            if child.isScopeEntry, let key = child.identity?.written, claimed.contains(key) { return true }
            return wouldRepeat(in: child)
        }
    }

    /// How deep the parking place stands, while what it takes is walked: it gives way to what shows, and nobody wrote it twice. A view
    /// in it holds only what it held before - one shown elsewhere since is kept by what that place said of it.
    var parkingDepth: Int?

    /// The keys known to be written in the view now set aside (`Entry.reservations`): one given up since is no child of its own to make
    /// again.
    var parkedReservations: Set<AuthoredIdentity> = []

    func claim(_ key: AuthoredIdentity) -> Bool {
        met(key)
        guard claimed.insert(key).inserted else {
            if parkingDepth == nil { complain("an identity scope shows the identity \"\(Node.described(key))\" in two places") }
            return false
        }
        return true
    }

    /// The walk met `key`, written in the view around it whether that one gets it or not.
    func met(_ key: AuthoredIdentity) { met.append(key) }

    /// The kept views written in the one of `key`, just walked: every one met since it was - and, where it is set aside, those it was
    /// last known to write.
    func reservations(below key: AuthoredIdentity) -> Set<AuthoredIdentity> {
        let known = parkingDepth == nil ? [] : previous[key]?.reservations ?? []
        return met.lastIndex(of: key).map { known.union(met[($0 + 1)...]) } ?? known
    }

    var parked: [Node] {
        // The outermost first: a kept view in one of them is set aside with it, where it stands.
        keys.compactMap { claimed.contains($0) ? nil : previous[$0] }.sorted { $0.parent.count < $1.parent.count }.map { entry in
            var written = entry.written
            written.environments.insert(contentsOf: entry.providers, at: 0)
            return written
        }
    }

    func keeps(_ node: RenderedNode) -> Bool {
        guard let key = node.identity?.written, reserved.contains(key) else { return false }
        return previous[key]?.rendered === node
    }
}
