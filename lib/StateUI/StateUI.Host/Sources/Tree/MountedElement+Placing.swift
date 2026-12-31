// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension MountedElement {
    /// The numbers the layout's parameters stand at this frame: where their channel shows them, else - no
    /// channel standing for the state yet - where they are written. Nil for a layout no numbers move.
    var programSamples: [Double]? {
        guard let worn = driven[.parameters] else { return nil }
        guard let lanes = tree?.stateChannels.standing(worn.state)?.value else {
            return resolvedValue(.parameters)?.numbers
        }
        // Parameters that are one number of a larger state are the lane they were registered on.
        // Design: docs/design/host/layout.md#a-layout-program
        guard let lane = worn.lane else { return lanes }
        return lanes.indices.contains(lane) ? [lanes[lane]] : nil
    }

    /// Where the layout's motion set out, its parameters standing at `samples`: there, where nothing moves them -
    /// no hand holds one, and they stand where they are going - and kept while something does, until an axis
    /// passes one of its marks: the motion sets out from the last it passed, either way.
    /// Design: docs/design/views/layout.md#where-a-motion-set-out
    func programSetOut(at samples: [Double], axes: [HostLayoutAxis]) -> [Double] {
        var from = programRequest.from.flatMap { $0.count == samples.count ? $0 : nil } ?? samples
        if programRests(at: samples) {
            from = samples
        } else {
            for axis in axes where samples.indices.contains(axis.lane) {
                if let passed = axis.passed(from: from[axis.lane], to: samples[axis.lane]) { from[axis.lane] = passed }
            }
        }
        programRequest.from = from
        return from
    }

    /// The layout came to rest since it was last asked: where its parameters stand; nil where it did not, or it
    /// moves no numbers. At rest, no hand holds a number of its parameters or a view of its own, the parameters
    /// stand where they are going, and every child stands at its place.
    /// Design: docs/design/host/layout.md#at-rest
    func cameToRest() -> [Double]? {
        guard layoutProgram?.place != nil, let samples = programSamples else { return nil }

        let rests = programRests(at: samples) && !programBodiesMove && !children.contains(where: \.holdsPlacedView)
        guard rests != programRested else { return nil }

        programRested = rests
        return rests ? samples : nil
    }

    /// Whether nothing moves the layout's parameters: no hand holds one of their numbers, and they stand where
    /// they are going.
    private func programRests(at samples: [Double]) -> Bool {
        guard let worn = driven[.parameters], let channels = tree?.stateChannels else { return true }
        let (state, held) = (worn.state, channels.held(worn.state))
        guard let lane = worn.lane else {
            return held.isEmpty && (channels.standing(state).map { $0.value == $0.destination } ?? true)
        }
        // One number of a larger state rests by its own lane, whatever the state's others do.
        guard !held.contains(lane), let standing = channels.standing(state) else { return !held.contains(lane) }
        return !standing.value.indices.contains(lane) || standing.value[lane] == standing.destination[lane]
    }

    /// The run the element's view stands its children by as its toolkit lays it out in a room: the run it shows,
    /// else - laid out before its program was asked in the display's frame, holding a child a patch gave it since,
    /// or laid out in another room than its places were asked in - its program asked now, so that every child
    /// stands where the program puts it in that room before the toolkit draws. Nil where it runs no program.
    /// Design: docs/design/host/layout.md#placed-in-the-pass
    public var placementInRoom: @MainActor (_ room: Size) -> HostPlacements? {
        { [weak self] room in
            guard let self else { return nil }
            guard lifecycle == .active, let program = layoutProgram, let tree, room.width > 0, room.height > 0,
                  !children.isEmpty,
                  programPlaces.isEmpty || programPlacedChildren != children.map(\.mount) || !placed(in: room)
            else { return placements }

            laidOutRoom = (room.width, room.height)
            program.layOut(room.width, room.height)
            tree.takePlaces(of: self)
            return placements
        }
    }

    /// Whether the places shown were asked in `room`: within half a point, so a frame that reads the room rounded
    /// otherwise than the toolkit's pass does not ask the program again, the pass and the frame placing in turn.
    private func placed(in room: Size) -> Bool {
        guard let asked = programPlacedRoom else { return false }
        return abs(asked.width - room.width) < 0.5 && abs(asked.height - room.height) < 0.5
    }

    /// Lays out a model window synchronously using the same program as a native layout.
    public func placeForTesting(in room: Size) -> HostPlacements? {
        guard lifecycle == .active, let program = layoutProgram, let tree else { return nil }
        laidOutRoom = (room.width, room.height)
        program.layOut(room.width, room.height)
        tree.takePlaces(of: self)
        return placements
    }

    /// Whether the program has shown a place for `child`, one of the element's children, since it holds it.
    func hasPlaced(_ child: MountedElement) -> Bool {
        guard let index = children.firstIndex(where: { $0 === child }) else { return false }
        return programPlacedChildren.indices.contains(index) && programPlacedChildren[index] == child.mount
            && programPlaces.indices.contains(index)
    }

    /// What the program answers this frame, asked where the parameters stand - at no numbers for a layout placed by
    /// none, whose change of description is measured as any other's. Nil where the program is asked at none of the
    /// host's, the parameters stand nowhere yet, or no room was laid out.
    /// Design: docs/design/host/layout.md#asked-in-the-hosts-frame
    func askProgram(_ program: HostLayoutProgram, follows: () -> Bool) -> HostLayoutAnswer? {
        guard program.place != nil, let samples = driven[.parameters] == nil ? [] : programSamples, let room = laidOutRoom,
              room.width > 0, room.height > 0
        else { return nil }

        let from = programSetOut(at: samples, axes: program.axes)
        return programRequest.ask(
            program, at: samples, from: from, in: Size(width: room.width, height: room.height),
            for: programWatches, follows: follows)
    }

    /// The changes that wait for numbers of the layout's parameters, each number by its place among the axes: parameters
    /// that are one number of a larger state are the one axis.
    private var programWatches: [LayoutProgramWatch] {
        guard let worn = driven[.parameters], let watches = tree?.changes.watches(of: worn.state), !watches.isEmpty
        else { return [] }
        guard let lane = worn.lane else { return watches }
        return watches.map {
            LayoutProgramWatch(
                change: $0.change, coming: $0.coming.holds(lane) ? Lanes([0]) : [], come: $0.come.holds(lane) ? Lanes([0]) : [])
        }
    }
}
