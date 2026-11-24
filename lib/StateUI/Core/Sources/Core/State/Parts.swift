// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The parts of one state something took a source of, by their roads, in the order first asked.
@usableFromInline
@MainActor
final class Parts {
    private var sources: [any FollowingPart] = []
    private var places: [PartIdentity: Int] = [:]

    /// How many sources the last sweep left: the gone ones are swept once as many again were made.
    private var swept = 0

    /// The source standing for the part `identity` names, if any of that type does.
    func known<Value>(_: Value.Type, at identity: PartIdentity) -> PartSource<Value>? {
        guard let place = places[identity], let known = sources[place] as? PartSource<Value>, known.isLive else {
            return nil
        }
        return known
    }

    /// The source of the part `road` reaches, found or made now and handed to the build to hold.
    func source<Value>(of road: PartRoad<Value>, in owner: any AnyStateStorage) -> State<Value>.Storage {
        if let known = known(Value.self, at: road.identity), let storage = known.handed() {
            if !road.follows { known.show(owner, landing: true) }
            return storage
        }

        sweep()

        let made = PartSource(of: road, in: owner)
        if let place = places[road.identity] {
            sources[place] = made
        } else {
            places[road.identity] = sources.count
            sources.append(made)
        }
        // Made a moment ago, it stands.
        return made.storage!
    }

    /// Each live part that follows takes what `owner` now holds of it.
    func follow(_ owner: any AnyStateStorage, landing: Bool) {
        for source in sources { source.follow(owner, landing: landing) }
    }

    /// How many sources stand - what a test of leaks counts.
    var count: Int { sources.reduce(0) { $0 + ($1.isLive ? 1 : 0) } }

    private func sweep() {
        guard sources.count >= max(swept * 2, 16) else { return }

        let live = places.filter { sources[$0.value].isLive }.sorted { $0.value < $1.value }

        sources = live.map { sources[$0.value] }
        places = Dictionary(uniqueKeysWithValues: live.enumerated().map { ($1.key, $0) })
        swept = sources.count
    }
}
