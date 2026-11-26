// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation

/// The parts of one state something took a source of, by their roads, in the order first asked.
/// Design: docs/design/core/state.md#a-parts-source
@usableFromInline
@MainActor
final class Parts {
    private var sources: [StandingPart] = []
    private var places: [PartIdentity: Int] = [:]

    /// How many sources the last sweep left: the gone ones are swept once as many again were made.
    private var swept = 0

    /// The hearings armed for each part past an observable object, each until its objects speak - the first
    /// the one the part is heard by now, the others armed in objects the part was read past before.
    /// Design: docs/design/core/state.md#an-observable-model
    private var hearings: [PartIdentity: [ObjectHearing]] = [:]

    /// The source standing for the part `identity` names, whatever its type.
    private func live(_ identity: PartIdentity) -> (any FollowingPart)? {
        guard let place = places[identity], let source = sources[place].source, source.isLive else { return nil }

        return source
    }

    /// Lands what travels of the part `identity` names - of every part where nil - where it is bound.
    func land(_ identity: PartIdentity?) {
        if let identity {
            live(identity)?.landWhereBound()
        } else {
            for standing in sources {
                if let source = standing.source, source.isLive { source.landWhereBound() }
            }
        }
    }

    /// Lays the law the part `identity` names goes by - every part's where nil - on its image.
    func lawSettled(_ identity: PartIdentity?) {
        if let identity {
            live(identity)?.lawSettled()
        } else {
            for standing in sources {
                if let source = standing.source, source.isLive { source.lawSettled() }
            }
        }
    }

    /// The source standing for the part `identity` names, if any of that type does.
    func known<Value>(_: Value.Type, at identity: PartIdentity) -> PartSource<Value>? {
        live(identity) as? PartSource<Value>
    }

    /// The source of the part `road` reaches, found or made now and handed to the build to hold - standing at
    /// what its owner or its model holds as it is handed. One made for a spelling nothing says the changes of
    /// serves no road that hears: the road that hears takes its place.
    func source<Value>(of road: PartRoad<Value>, in owner: any AnyStateStorage) -> State<Value>.Storage {
        if let known = known(Value.self, at: road.identity), known.hearing != .nothing || road.hearing == .nothing,
           let storage = known.handed() {
            switch known.hearing {
            case .owner: break
            case .object: if known.catchUp(owner, landing: false, asked: true) { hear(road, in: owner) }
            case .nothing: known.show(owner, landing: true)
            }
            return storage
        }

        sweep()

        let made = PartSource(of: road, in: owner)
        if let place = places[road.identity] {
            sources[place] = StandingPart(made)
        } else {
            places[road.identity] = sources.count
            sources.append(StandingPart(made))
        }
        if road.hearing == .object { hear(road, in: owner) }
        // Made a moment ago, it stands.
        return made.storage!
    }

    /// Each live part takes what `owner` now holds of it.
    func follow(_ owner: any AnyStateStorage, landing: Bool) {
        for standing in sources { standing.source?.follow(owner, landing: landing, in: self) }
    }

    /// How many sources stand - what a test of leaks counts.
    var count: Int { sources.reduce(0) { $0 + ($1.source?.isLive == true ? 1 : 0) } }

    private func sweep() {
        guard sources.count >= max(swept * 2, 16) else { return }

        let live = places.filter { sources[$0.value].source?.isLive == true }.sorted { $0.value < $1.value }

        sources = live.map { sources[$0.value] }
        places = Dictionary(uniqueKeysWithValues: live.enumerated().map { ($1.key, $0) })
        swept = sources.count
    }

    // MARK: - An observable model

    /// Hears the objects the part `road` reaches is read past: one hearing a part and the objects it passes,
    /// armed around the read of that part alone, which says once that the part is about to change. A hearing
    /// still armed in those very objects is the hearing, whenever it was armed.
    /// Design: docs/design/core/state.md#an-observable-model
    func hear<Value>(_ road: PartRoad<Value>, in owner: any AnyStateStorage) {
        let passed = road.passed(in: owner)
        var armed = (hearings[road.identity] ?? []).filter(\.stands)

        if let place = armed.firstIndex(where: { $0.passes(passed) }) {
            armed.insert(armed.remove(at: place), at: 0)
            hearings[road.identity] = armed
            return
        }

        let hearing = ObjectHearing(of: road.identity, in: self, owner: owner, passed: passed)
        hearings[road.identity] = [hearing] + armed
        ObjectHearing.armed += 1
        withObservationTracking {
            _ = road.get(owner)
        } onChange: {
            // Said before the property changes, on the thread that changes it: the UI thread's job reads once
            // the setter is done only where the UI thread is the writer.
            if UIThreadExecutor.shared.isIsolatingCurrentContext() != true {
                complain("A property of an observable model a binding shows was written off the UI thread: it "
                    + "may be read before the write is done, and the change missed. Write the model on "
                    + "`MainActor`.")
            }
            libraryTask { hearing.spoke() }
        }
    }

    /// An object `hearing` was armed in said its part changes: the part's source, where one stands, takes what
    /// the model holds and hears again. A hearing another took the place of says nothing.
    fileprivate func spoke(_ hearing: ObjectHearing, in owner: any AnyStateStorage) {
        guard var armed = hearings[hearing.identity], let place = armed.firstIndex(where: { $0 === hearing })
        else { return }

        armed.remove(at: place)
        hearings[hearing.identity] = armed.isEmpty ? nil : armed
        if place == 0 { live(hearing.identity)?.heard(owner, in: self) }
    }
}

/// One source as its owner's table knows it: weakly, the storage its users hold keeping it - and kept here
/// where nothing holds the storage, made outside every build.
/// Design: docs/design/core/state.md#a-parts-source
@MainActor
private struct StandingPart {
    private(set) weak var source: (any FollowingPart)?
    private let kept: (any FollowingPart)?

    init<Value>(_ source: PartSource<Value>) {
        self.source = source
        kept = source.keepsItself ? source : nil
    }
}

/// One hearing of a part of an observable model: armed once, told once. It knows the table, the owner and the
/// objects weakly, so a hearing nobody waits for keeps nothing alive.
/// Design: docs/design/core/state.md#an-observable-model
@MainActor
final class ObjectHearing {
    /// How many hearings were ever armed - what a test counts.
    static var armed = 0

    let identity: PartIdentity
    private let passage: Passage
    private weak var parts: Parts?
    private weak var owner: (any AnyStateStorage)?

    init(of identity: PartIdentity, in parts: Parts, owner: any AnyStateStorage, passed: [AnyObject]) {
        self.identity = identity
        self.parts = parts
        self.owner = owner
        passage = Passage(passed)
    }

    /// Whether every object it was armed in still lives.
    var stands: Bool { passage.stands }

    /// Whether it was armed in these very objects.
    func passes(_ objects: [AnyObject]) -> Bool { passage.passes(objects) }

    /// The model spoke, and its setter is done.
    func spoke() {
        guard let parts, let owner else { return }

        parts.spoke(self, in: owner)
    }
}
