// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A clock a test winds by hand.
@MainActor
final class WoundClock: FrameClock {
    var time = 0.0
    var held = false
    var onFrame: ((Double) -> Void)?

    /// How far the clock moves on at each reading: nought unless a test asks time to pass inside a frame.
    var creep = 0.0
    var now: () -> Double {
        { [unowned self] in
            time += creep
            return time
        }
    }
}

/// A clock no display drives.
@MainActor
final class StillClock: FrameClock {
    let now: () -> Double = { 0 }
    var held = false
    var onFrame: ((Double) -> Void)?
}

/// A native half with nothing native behind it.
@MainActor
final class NoView: NativeElement {
    func measured(width: Double?, height: Double?) -> HostChildSize {
        HostChildSize(size: .zero, firstBaseline: nil)
    }
    let presentsView: Bool

    init(presentsView: Bool = true) {
        self.presentsView = presentsView
    }
    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    /// The scroller a test gives the view, keeping what it is handed to keep clear.
    var scroller: (any InsetScroller)?
    var insetScroller: (any InsetScroller)? { scroller }
    /// Whether the view takes its properties' movements; a test that moves one says so.
    var animatesProperties = false
    func animates(_ property: PropertyKey) -> Bool { animatesProperties }
    /// What the element was told changed, a patch's or a bound state's crossing as one, and whether it was described.
    var appliedChanges: [(changed: Set<PropertyKey>, wasDescribed: Bool)] = []
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) { appliedChanges.append((changed, wasDescribed)) }

    /// The properties the element was asked to present, a frame's or an entry's at a time.
    var presented: [Set<PropertyKey>] = []
    func presentFrame(_ changed: Set<PropertyKey>) { presented.append(changed) }

    /// How many times the element was told it is the application's no more.
    var deactivated = 0
    func deactivate() { deactivated += 1 }

    /// How many times the element was told nothing of it is drawn any more.
    var released = 0
    func releasePresentation() { released += 1 }

    /// Whether its view keeps a child that left.
    var keepsExits = false

    /// How a page popped from the stack this view draws leaves, where a test says it draws its own.
    var poppedPageExit: (effect: HostTransitionEffect, law: MotionLaw)?

    /// Whether this window draws its own sheets and moves one out as it closes, where a test says so.
    var keepsClosingSheets = false

    /// Where its view stands, as a frame report's numbers; nil while it stands nowhere. How many times it was asked.
    var frame: [Double]?
    /// Whether a press is told from the corner of its frame, as one toolkit tells it, or from the view as it is drawn.
    var pressStandsOverItsFrame = false
    var frameReads = 0
    func frameNumbers() -> [Double]? {
        frameReads += 1
        return frame
    }

    /// How many times the element's children were arranged, and the layouts around it asked to measure again.
    var arranged = 0
    var measuredAgain = 0
    let travelingPlaces: TravelingPlaces? = TravelingPlaces()
    func arrangeChildren() { arranged += 1 }
    /// How many times its layout was asked to lay its children out again as they stand.
    var laidOutAgain = 0
    func layOutAgain() { laidOutAgain += 1 }
    /// The edges it was asked to show, in turn.
    var shownEdges: [[RoomSide: ScrollEdge]] = []
    func showScrollEdges(_ edges: [RoomSide: ScrollEdge]) { shownEdges.append(edges) }
    /// The grounds it was asked to show under it, in turn.
    var shownBarEdges: [[RoomSide: BarEdge]] = []
    func showBarEdges(_ edges: [RoomSide: BarEdge]) { shownBarEdges.append(edges) }
    var shownGrounds: [InsetGround?] = []
    func showGround(_ ground: InsetGround?) { shownGrounds.append(ground) }
    /// How many times the element's children were drawn again in their layout's order.
    var ordered = 0
    func orderChildren() { ordered += 1 }
    func invalidateMeasurements() { measuredAgain += 1 }
}

extension HostRuntime {
    /// A runtime on a clock no display drives, whose elements have nothing native behind them.
    static func still() -> HostRuntime {
        HostRuntime(clock: StillClock(), reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
    }
}
