// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation

/// The parts of one state something took a source of, by their roads, in the order first asked.
/// Design: docs/design/core/state.md#a-parts-source
@usableFromInline
@MainActor
final class Parts {
    private var sources: [any FollowingPart] = []
    private var places: [PartIdentity: Int] = [:]

    /// How many sources the last sweep left: the gone ones are swept once as many again were made.
    private var swept = 0

    /// The hearing armed for each part past an observable object, until its object speaks.
    /// Design: docs/design/core/state.md#an-observable-model
    private var hearings: [PartIdentity: ObjectHearing] = [:]

    /// Lands what travels of the part `identity` names - of every part where nil - where it is bound.
    func land(_ identity: PartIdentity?) {
        if let identity {
            if let place = places[identity], sources[place].isLive { sources[place].landWhereBound() }
        } else {
            for source in sources where source.isLive { source.landWhereBound() }
        }
    }

    /// The source standing for the part `identity` names, if any of that type does.
    func known<Value>(_: Value.Type, at identity: PartIdentity) -> PartSource<Value>? {
        guard let place = places[identity], let known = sources[place] as? PartSource<Value>, known.isLive else {
            return nil
        }
        return known
    }

    /// The source of the part `road` reaches, found or made now and handed to the build to hold - standing at
    /// what its owner or its model holds as it is handed.
    func source<Value>(of road: PartRoad<Value>, in owner: any AnyStateStorage) -> State<Value>.Storage {
        if let known = known(Value.self, at: road.identity), let storage = known.handed() {
            switch road.hearing {
            case .owner: break
            case .object: known.catchUp(owner, landing: false)
            case .nothing: known.show(owner, landing: true)
            }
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
        if road.hearing == .object { hear(road, in: owner) }
        // Made a moment ago, it stands.
        return made.storage!
    }

    /// Each live part takes what `owner` now holds of it.
    func follow(_ owner: any AnyStateStorage, landing: Bool) {
        for source in sources { source.follow(owner, landing: landing, in: self) }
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

    // MARK: - An observable model

    /// Hears the model the part `road` reaches stands in: one hearing a part and a model, armed around the read
    /// of that part alone, which says once that the part is about to change. A hearing still armed for the same
    /// model is the hearing.
    /// Design: docs/design/core/state.md#an-observable-model
    func hear<Value>(_ road: PartRoad<Value>, in owner: any AnyStateStorage) {
        let model = road.model(in: owner)

        if let armed = hearings[road.identity], armed.model === model, model != nil { return }

        let hearing = ObjectHearing(of: road.identity, in: self, owner: owner, model: model)
        hearings[road.identity] = hearing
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

    /// The model `hearing` was armed for said its part changes: the part's source, where one stands, takes what
    /// the model holds and hears again. A hearing another took the place of says nothing.
    fileprivate func spoke(_ hearing: ObjectHearing, in owner: any AnyStateStorage) {
        guard hearings[hearing.identity] === hearing else { return }

        hearings[hearing.identity] = nil
        if let place = places[hearing.identity], sources[place].isLive {
            sources[place].heard(owner, in: self)
        }
    }
}

/// One hearing of a part of an observable model: armed once, told once. It knows the table, the owner and the
/// model weakly, so a hearing nobody waits for keeps nothing alive.
/// Design: docs/design/core/state.md#an-observable-model
@MainActor
final class ObjectHearing {
    /// How many hearings were ever armed - what a test counts.
    static var armed = 0

    let identity: PartIdentity
    private(set) weak var model: AnyObject?
    private weak var parts: Parts?
    private weak var owner: (any AnyStateStorage)?

    init(of identity: PartIdentity, in parts: Parts, owner: any AnyStateStorage, model: AnyObject?) {
        self.identity = identity
        self.parts = parts
        self.owner = owner
        self.model = model
    }

    /// The model spoke, and its setter is done.
    func spoke() {
        guard let parts, let owner else { return }

        parts.spoke(self, in: owner)
    }
}
