// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

@MainActor
final class AppKitScrollViewTests: XCTestCase {
    @MainActor
    func testHorizontalScrollerKeepsItsContentsMeasuredHeight() {
        let scroll = AppKitScrollView()
        scroll.setItems([AppKitLayoutChild(
            view: FixedScrollTestView(width: 500, height: 36))])
        scroll.apply(
            orientations: Orientations.horizontal.rawValue,
            padding: Insets(start: 5, top: 3, end: 11, bottom: 7),
            verticalBarVisibility: 2,
            horizontalBarVisibility: 2,
            offset: nil)

        XCTAssertEqual(scroll.intrinsicContentSize.width, 516, accuracy: 0.001)
        XCTAssertEqual(scroll.intrinsicContentSize.height, 46, accuracy: 0.001)
    }

    @MainActor
    func testSeveralChildrenKeepAStableInternalVerticalStack() {
        let scroll = AppKitScrollView()
        scroll.frame = NSRect(x: 0, y: 0, width: 120, height: 80)
        let first = AppKitLayoutChild(view: FixedScrollTestView(width: 40, height: 30))
        let second = AppKitLayoutChild(view: FixedScrollTestView(width: 50, height: 40))

        scroll.setItems([first, second])
        scroll.layoutSubtreeIfNeeded()

        XCTAssertTrue(scroll.usesStackWrapperForTesting)
        XCTAssertEqual(scroll.documentChildCountForTesting, 2)

        scroll.setItems([second])
        scroll.layoutSubtreeIfNeeded()

        XCTAssertTrue(scroll.usesStackWrapperForTesting)
        XCTAssertEqual(scroll.documentChildCountForTesting, 1)
    }

    @MainActor
    func testProgrammaticOffsetIsSilentAndSurvivesTheFirstLayout() {
        let scroll = AppKitScrollView()
        scroll.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        scroll.setItems([AppKitLayoutChild(
            view: FixedScrollTestView(width: 80, height: 500))])
        var changes: [(NSPoint, NSPoint)] = []
        scroll.onOffsetChanged = { changes.append(($0, $1)) }

        scroll.apply(
            orientations: Orientations.vertical.rawValue,
            padding: Insets(0),
            verticalBarVisibility: 0,
            horizontalBarVisibility: 0,
            offset: NSPoint(x: 0, y: 160))
        scroll.layoutSubtreeIfNeeded()

        XCTAssertEqual(scroll.offset.y, 160, accuracy: 0.001)
        XCTAssertTrue(changes.isEmpty)

        scroll.beginMovementForTesting()
        scroll.moveAsUserForTesting(to: NSPoint(x: 0, y: 210))
        scroll.frame(now: 0)

        XCTAssertEqual(changes.count, 1)
        XCTAssertEqual(changes[0].0.y, 160, accuracy: 0.001)
        XCTAssertEqual(changes[0].1.y, 210, accuracy: 0.001)
    }

    @MainActor
    func testAnUnboundScrollerStartsAtTheBeginningAfterItsFirstLayout() {
        let scroll = AppKitScrollView()
        scroll.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        scroll.setItems([AppKitLayoutChild(
            view: FixedScrollTestView(width: 80, height: 500))])

        scroll.apply(
            orientations: Orientations.vertical.rawValue,
            padding: Insets(0),
            verticalBarVisibility: 0,
            horizontalBarVisibility: 0,
            offset: nil)
        scroll.layoutSubtreeIfNeeded()

        XCTAssertEqual(scroll.offset, .zero)
    }

    /// A layout moves no scroller standing within what it reaches, nor one the user moves: a label changing under a
    /// throw leaves the throw running. (AppKit keeps a clip's origin set by a program within reach, so the stretch
    /// past an edge only the user's scroll makes is walked by hand.)
    @MainActor
    func testALayoutLeavesTheUsersScrollingAlone() {
        let scroll = AppKitScrollView()
        scroll.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        scroll.setItems([AppKitLayoutChild(view: FixedScrollTestView(width: 80, height: 500))])
        scroll.apply(
            orientations: Orientations.vertical.rawValue, padding: Insets(0), verticalBarVisibility: 0,
            horizontalBarVisibility: 0, offset: nil)
        scroll.layoutSubtreeIfNeeded()
        let moves = scroll.programmaticMovesForTesting

        scroll.contentView.scroll(to: NSPoint(x: 0, y: 200))
        scroll.needsLayout = true
        scroll.layoutSubtreeIfNeeded()
        XCTAssertEqual(scroll.programmaticMovesForTesting, moves, "a scroller within reach is not scrolled again")

        NotificationCenter.default.post(name: NSScrollView.willStartLiveScrollNotification, object: scroll)
        scroll.contentView.scroll(to: NSPoint(x: 0, y: 260))
        scroll.needsLayout = true
        scroll.layoutSubtreeIfNeeded()
        XCTAssertEqual(scroll.contentView.bounds.origin.y, 260, "the throw goes on where it stands")
        XCTAssertEqual(scroll.programmaticMovesForTesting, moves, "nor is one the user moves")
        NotificationCenter.default.post(name: NSScrollView.didEndLiveScrollNotification, object: scroll)
    }

    @MainActor
    func testOrientationAndBarVisibilityMapToNativeScrolling() {
        let scroll = AppKitScrollView()
        scroll.apply(
            orientations: Orientations.horizontal.rawValue,
            padding: Insets(start: 3, top: 2, end: 5, bottom: 4),
            verticalBarVisibility: 1,
            horizontalBarVisibility: 2,
            offset: nil)

        XCTAssertFalse(scroll.hasVerticalScroller)
        XCTAssertFalse(scroll.hasHorizontalScroller)
        XCTAssertFalse(scroll.autohidesScrollers)
        XCTAssertEqual(scroll.padding.start, 3)
        XCTAssertEqual(scroll.orientations, .horizontal)
    }

    @MainActor
    func testHostUsesThePublicOrientationsDirectly() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }
        var scroll = HostPatch(id: .named("scroll"), type: .scrollView)
        scroll.properties = [
            .orientations: .enumeration(Orientations.horizontal.rawValue),
        ]
        host.applyForTesting(tree(scroll))

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("scroll")) as? AppKitScrollView)

        XCTAssertEqual(native.orientations, .horizontal)
        XCTAssertTrue(native.hasHorizontalScroller)
        XCTAssertFalse(native.hasVerticalScroller)
    }

    @MainActor
    func testHorizontalScrollerHandsAVerticalWheelToItsEnclosingScroller() throws {
        let outer = ScrollWheelSpyView()
        outer.frame = NSRect(x: 0, y: 0, width: 200, height: 120)
        let page = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 600))
        outer.documentView = page

        let inner = AppKitScrollView()
        inner.frame = NSRect(x: 0, y: 0, width: 200, height: 40)
        inner.setItems([AppKitLayoutChild(
            view: FixedScrollTestView(width: 500, height: 36))])
        inner.apply(
            orientations: Orientations.horizontal.rawValue,
            padding: Insets(0),
            verticalBarVisibility: 2,
            horizontalBarVisibility: 0,
            offset: nil)
        page.addSubview(inner)

        let wheel = try XCTUnwrap(CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 2,
            wheel1: -24,
            wheel2: 0,
            wheel3: 0))
        let event = try XCTUnwrap(NSEvent(cgEvent: wheel))
        XCTAssertGreaterThan(abs(event.scrollingDeltaY), abs(event.scrollingDeltaX))

        inner.scrollWheel(with: event)

        XCTAssertEqual(outer.receivedWheelEvents, 1)
    }

    /// A trackpad gesture is one decision. Its end and its momentum carry no
    /// delta, and a sideways wobble in the middle must not split it, or the
    /// enclosing page never hears the gesture end and cannot settle.
    @MainActor
    func testAHorizontalScrollerKeepsAWholeVerticalGestureOnItsEnclosingScroller() throws {
        let (outer, inner) = nestedScrollers()
        let gesture = [
            try wheel(dy: -10, dx: 0, phase: 1, momentum: 0),
            try wheel(dy: -12, dx: 0, phase: 2, momentum: 0),
            try wheel(dy: -1, dx: -3, phase: 2, momentum: 0),
            try wheel(dy: 0, dx: 0, phase: 4, momentum: 0),
            try wheel(dy: -8, dx: 0, phase: 0, momentum: 1),
            try wheel(dy: 0, dx: 0, phase: 0, momentum: 3),
        ]
        XCTAssertEqual(gesture[0].phase, .began)
        XCTAssertEqual(gesture[3].phase, .ended)
        XCTAssertEqual(gesture[4].momentumPhase, .began)
        XCTAssertEqual(gesture[5].momentumPhase, .ended)

        for event in gesture { inner.scrollWheel(with: event) }

        XCTAssertEqual(outer.receivedWheelEvents, gesture.count)
    }

    @MainActor
    func testAHorizontalGestureStaysOnItsOwnScrollerThroughAVerticalWobble() throws {
        let (outer, inner) = nestedScrollers()
        let gesture = [
            try wheel(dy: 0, dx: -10, phase: 1, momentum: 0),
            try wheel(dy: -4, dx: -1, phase: 2, momentum: 0),
            try wheel(dy: 0, dx: 0, phase: 4, momentum: 0),
        ]

        for event in gesture { inner.scrollWheel(with: event) }

        XCTAssertEqual(outer.receivedWheelEvents, 0)
    }

    @MainActor
    private func nestedScrollers() -> (ScrollWheelSpyView, AppKitScrollView) {
        let outer = ScrollWheelSpyView()
        outer.frame = NSRect(x: 0, y: 0, width: 200, height: 120)
        let page = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 600))
        outer.documentView = page

        let inner = AppKitScrollView()
        inner.frame = NSRect(x: 0, y: 0, width: 200, height: 40)
        inner.setItems([AppKitLayoutChild(
            view: FixedScrollTestView(width: 500, height: 36))])
        inner.apply(
            orientations: Orientations.horizontal.rawValue,
            padding: Insets(0),
            verticalBarVisibility: 2,
            horizontalBarVisibility: 0,
            offset: nil)
        page.addSubview(inner)
        return (outer, inner)
    }

    /// A continuous (trackpad) scroll event with Core Graphics' own phase
    /// numbers: scroll phase 1 began, 2 changed, 4 ended; momentum phase 1
    /// began, 3 ended.
    private func wheel(
        dy: Int32, dx: Int32, phase: Int64, momentum: Int64, at seconds: Double? = nil
    ) throws -> NSEvent {
        let event = try XCTUnwrap(CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 2,
            wheel1: dy,
            wheel2: dx,
            wheel3: 0))
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.setIntegerValueField(try XCTUnwrap(CGEventField(rawValue: 99)), value: phase)
        event.setIntegerValueField(try XCTUnwrap(CGEventField(rawValue: 123)), value: momentum)
        if let seconds { event.timestamp = CGEventTimestamp(seconds * 1_000_000_000) }
        return try XCTUnwrap(NSEvent(cgEvent: event))
    }

    /// A vertical scroller's bar visibility reaches its native scroller:
    /// `.never` takes the bar away, `.visible` keeps it from hiding, and a
    /// scroller that says neither leaves AppKit to show and hide it.
    @MainActor
    func testAVerticalScrollersBarVisibilityReachesItsNativeScroller() throws {
        let host = AppKitRuntime.running {
            VStack {
                ScrollView { Text("Default") }
                ScrollView { Text("Never") }.scrollIndicator(vertical: .never)
                ScrollView { Text("Always") }.scrollIndicator(vertical: .visible)
            }
        }
        defer { host.finish() }
        let scrollers = host.nativeViews(AppKitScrollView.self)

        XCTAssertEqual(scrollers.map { $0.hasVerticalScroller }, [true, false, true])
        XCTAssertEqual(scrollers.map { $0.autohidesScrollers }, [true, true, false])
    }

    /// A horizontal scroller's bar visibility reaches its native scroller
    /// the same way.
    @MainActor
    func testAHorizontalScrollersBarVisibilityReachesItsNativeScroller() throws {
        let host = AppKitRuntime.running {
            VStack {
                ScrollView { Text("Default") }
                    .orientations(.horizontal)
                ScrollView { Text("Never") }
                    .orientations(.horizontal)
                    .scrollIndicator(horizontal: .never)
                ScrollView { Text("Always") }
                    .orientations(.horizontal)
                    .scrollIndicator(horizontal: .visible)
            }
        }
        defer { host.finish() }
        let scrollers = host.nativeViews(AppKitScrollView.self)

        XCTAssertEqual(scrollers.map { $0.hasHorizontalScroller }, [true, false, true])
        XCTAssertEqual(scrollers.map { $0.autohidesScrollers }, [true, true, false])
    }

    /// A TRACKPAD PUSH TURNS A RUN OF CARDS BY WHAT IT PUSHED: the gesture
    /// along the run is the layout's, the run moves with the fingers, and let
    /// go still it travels on to the card it passed - the system's momentum
    /// after the lift swallowed, as the layout throws the run itself.
    @MainActor
    func testATrackpadPushTurnsARunOfCards() throws {
        let positions = Received<Int>()
        let host = AppKitRuntime.running {
            CarouselView(0..<7) { number in Text("\(number)") }
                .onPositionChanged { positions.values.append($0) }
        }
        defer { host.finish() }
        let layout = try XCTUnwrap(Self.layout(in: host))
        // The cards drawn, as a window has them before a hand reaches them: the run knows its room.
        layout.window?.contentView?.layoutSubtreeIfNeeded()
        host.displayFrameForTesting()
        host.runtime.pump.turn()

        // The hand carries the card in front: on the wheel 0.52 of a card a turn,
        // 92 to 128 points as the window draws it. The push goes 80 - past half
        // a turn, short of a whole one.
        _ = Self.taken(by: layout, try Self.scroll(phase: .began))
        _ = Self.taken(by: layout, try Self.scroll(x: -80, phase: .changed))
        // Held still before it lifts: no throw.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))
        _ = Self.taken(by: layout, try Self.scroll(phase: .ended))
        let swallowed = Self.taken(by: layout, try Self.scroll(x: -30, momentum: .continuous))

        let settled = Date(timeIntervalSinceNow: 2)
        while positions.values.last != 1, Date() < settled {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            host.displayFrameForTesting()
            host.runtime.pump.turn()
        }

        XCTAssertEqual(positions.values.last, 1)
        XCTAssertTrue(swallowed, "the momentum after the lift is the layout's to swallow")
    }

    /// A GESTURE ACROSS THE RUN IS LEFT to whatever holds the layout: its first
    /// move says whose it is.
    @MainActor
    func testAGestureAcrossTheRunIsLeftToWhatHoldsIt() throws {
        let host = AppKitRuntime.running { CarouselView(0..<7) { number in Text("\(number)") } }
        defer { host.finish() }
        let layout = try XCTUnwrap(Self.layout(in: host))
        func reader(_ event: NSEvent) -> Bool { Self.taken(by: layout, event) }

        XCTAssertTrue(reader(try Self.scroll(phase: .began)), "a gesture begun is the layout's until it moves")
        XCTAssertFalse(reader(try Self.scroll(y: -80, phase: .changed)), "moving down, it is not the run's")
        XCTAssertFalse(reader(try Self.scroll(phase: .ended)))
        XCTAssertTrue(reader(try Self.scroll(x: -40)), "a wheel along the run is")
    }

    /// A VIEW OF ANY CLASS HEARS A TRACKPAD'S HAND: a rectangle whose interaction moves a state is offered the scroll
    /// over it, and the state follows the fingers - no layout, and no scroller of AppKit's between.
    @MainActor
    func testAViewOfAnyClassHearsATrackpadsHand() throws {
        let moved = State(wrappedValue: 0.0)
        let host = AppKitRuntime.running {
            Rectangle()
                .fill(.red)
                .width(200)
                .height(100)
                .interaction(.value(moved.projectedValue, gesture: .translation(.horizontal)).release(.stay))
        }
        defer { host.finish() }
        let deadline = Date(timeIntervalSinceNow: 2)
        var panel: NSView?
        while panel == nil, Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            host.runtime.pump.turn()
            if host.frameClock.held { host.displayFrameForTesting() }
            panel = host.nativeViews(AppKitShapeView.self).first { AppKitHandScroll.hears($0) }
        }
        let view = try XCTUnwrap(panel, "the rectangle hears no hand")

        XCTAssertTrue(AppKitHandScroll.offered(try Self.scroll(phase: .began), over: view))
        XCTAssertTrue(AppKitHandScroll.offered(try Self.scroll(x: 60, phase: .changed), over: view))
        XCTAssertTrue(AppKitHandScroll.offered(try Self.scroll(phase: .ended), over: view))
        let settled = Date(timeIntervalSinceNow: 2)
        while moved.wrappedValue != 60, Date() < settled {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            host.runtime.pump.turn()
            host.displayFrameForTesting()
        }
        XCTAssertEqual(moved.wrappedValue, 60, accuracy: 0.001, "as far as the fingers went, and left there")
    }

    /// The view of the layout a hand moves, once the host stood it.
    @MainActor
    private static func layout(in host: AppKitRuntime) -> AppKitZStackView? {
        let deadline = Date(timeIntervalSinceNow: 2)
        while !host.nativeViews(AppKitZStackView.self).contains(where: { AppKitHandScroll.hears($0) }), Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            host.runtime.pump.turn()
            if host.frameClock.held { host.displayFrameForTesting() }
        }
        return host.nativeViews(AppKitZStackView.self).first { AppKitHandScroll.hears($0) }
    }

    /// Whether a hand over `layout` took `event`, as the host offers it before AppKit dispatches it.
    @MainActor
    private static func taken(by layout: AppKitZStackView, _ event: NSEvent) -> Bool {
        AppKitHandScroll.offered(event, over: layout)
    }

    /// A trackpad's scroll event moving what is under the fingers by `x` and `y` points, at a step of its gesture
    /// or of the momentum after it - a wheel's notch where it is at neither - the pointer standing `at` that point of
    /// the screen, from its top left.
    private static func scroll(
        x: Int32 = 0, y: Int32 = 0, phase: CGScrollPhase? = nil, momentum: CGMomentumScrollPhase? = nil,
        at: CGPoint? = nil
    ) throws -> NSEvent {
        let made = try XCTUnwrap(CGEvent(
            scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0))
        if let at { made.location = at }
        made.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(phase?.rawValue ?? 0))
        made.setIntegerValueField(.scrollWheelEventMomentumPhase, value: Int64(momentum?.rawValue ?? 0))
        // Stamped now, as the system stamps what it sends: a made event's time is nought.
        made.timestamp = CGEventTimestamp(clock_gettime_nsec_np(CLOCK_UPTIME_RAW))
        return try XCTUnwrap(NSEvent(cgEvent: made))
    }

    /// TWO FINGERS PUSH A CARD AS A PRESS DRAGS IT: a trackpad's gesture begun over a card whose own drag goes up and
    /// down carries it with the fingers from where the pointer stands, as a press dragged does.
    @MainActor
    func testATrackpadPushCarriesAViewsOwnDrag() throws {
        let host = AppKitRuntime.running {
            VStack {
                Rectangle().fill(.red).width(120).height(80).interaction(.drag(.vertical, begins: .directional))
            }
        }
        defer { host.finish() }
        let deadline = Date(timeIntervalSinceNow: 2)
        var hearing: NSView?
        while hearing == nil, Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            host.runtime.pump.turn()
            hearing = host.nativeViews(NSView.self).first { AppKitHandScroll.hears($0) }
        }
        let view = try XCTUnwrap(hearing)
        view.window?.contentView?.layoutSubtreeIfNeeded()
        func rectangle(in element: MountedElement?) -> MountedElement? {
            guard let element else { return nil }
            return element.type == .rectangle ? element : element.children.lazy.compactMap { rectangle(in: $0) }.first
        }
        let card = try XCTUnwrap(rectangle(in: host.runtime.tree.root))
        let middle = try XCTUnwrap(view.window)
            .convertPoint(toScreen: view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil))
        let at = CGPoint(x: middle.x, y: (NSScreen.screens.first?.frame.height ?? 0) - middle.y)

        _ = AppKitHandScroll.offered(try Self.scroll(phase: .began, at: at), over: view)
        let push = try Self.scroll(y: -40, phase: .changed, at: at)
        XCTAssertTrue(AppKitHandScroll.offered(push, over: view), "the card's")
        host.displayFrameForTesting()
        XCTAssertNotEqual(push.scrollingDeltaY, 0)
        XCTAssertEqual(card.drawingTransform.translationY, Double(push.scrollingDeltaY), accuracy: 0.5, "up with them")
        _ = AppKitHandScroll.offered(try Self.scroll(phase: .ended, at: at), over: view)
    }

    /// What the user scrolled comes back as the state it wrote, and the
    /// scroller is already there: it is not moved again, which mid-gesture is
    /// the platform's own scroll interrupted on every report.
    @MainActor
    func testAUsersScrollIsNotWrittenBackToItsScroller() throws {
        let host = AppKitRuntime.running { BoundStrip() }
        defer { host.finish() }
        let scroller = try XCTUnwrap(host.nativeViews(AppKitScrollView.self).first)
        scroller.window?.contentView?.layoutSubtreeIfNeeded()
        let moves = scroller.programmaticMovesForTesting

        scroller.contentView.scroll(to: NSPoint(x: 0, y: 120))
        scroller.reflectScrolledClipView(scroller.contentView)
        host.displayFrameForTesting()

        XCTAssertEqual(scroller.contentView.bounds.origin.y, 120, accuracy: 0.5)
        XCTAssertEqual(scroller.programmaticMovesForTesting, moves, "the user's own offset is not written back")
    }

    /// What the platform's scroller reports while it moves is taken on the next
    /// display frame, once, and the frame clock runs for as long as the
    /// scroller moves. AppKit moves the clip view from inside its own frame
    /// step; a render there holds that step's frame, and the scroll events
    /// behind it arrive merged into one jump.
    @MainActor
    func testWhatAMovingScrollerReportsIsTakenOnTheNextDisplayFrame() throws {
        let host = AppKitRuntime.running { BoundStrip() }
        defer { host.finish() }
        let scroller = try XCTUnwrap(host.nativeViews(AppKitScrollView.self).first)
        let reading = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)
        scroller.window?.contentView?.layoutSubtreeIfNeeded()
        XCTAssertFalse(host.frameClockRunningForTesting, "a still page keeps no clock")

        NotificationCenter.default.post(name: NSScrollView.willStartLiveScrollNotification, object: scroller)
        let renders = host.runtime.core.tally.renders
        for y: CGFloat in [40, 80, 120] {
            scroller.contentView.scroll(to: NSPoint(x: 0, y: y))
            scroller.reflectScrolledClipView(scroller.contentView)
        }

        XCTAssertEqual(reading.stringValue, "0 down", "nothing is taken inside the platform's scroll step")
        XCTAssertTrue(host.frameClockRunningForTesting, "a moving scroller holds the frame clock")

        host.displayFrameForTesting()
        XCTAssertEqual(reading.stringValue, "120 down")
        XCTAssertEqual(host.runtime.core.tally.renders, renders + 1, "one render for the frame")

        NotificationCenter.default.post(name: NSScrollView.didEndLiveScrollNotification, object: scroller)
        host.displayFrameForTesting()
        XCTAssertFalse(host.frameClockRunningForTesting, "a scroller that stands lets the clock go")
    }

}

@MainActor
private final class FixedScrollTestView: NSView {
    private let size: NSSize

    init(width: CGFloat, height: CGFloat) {
        size = NSSize(width: width, height: height)
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("FixedScrollTestView is created in code")
    }

    override var intrinsicContentSize: NSSize { size }
}

@MainActor
private final class ScrollWheelSpyView: NSScrollView {
    private(set) var receivedWheelEvents = 0

    override func scrollWheel(with event: NSEvent) {
        receivedWheelEvents += 1
    }
}

/// A tall strip whose offset a state carries, read back by a label.
private struct BoundStrip: View {
    @State private var offset = Point.zero

    /// Where the strip stands, read off it.
    @State private var shown = Point.zero

    var body: some View {
        VStack {
            ScrollView {
                Rectangle()
                    .fill(Color(hex: 0x3366FF))
                    .height(2_000)
            }
            .scrollOffset($offset)
            .samples(\.scrollOffset, into: $shown)
            .height(300)

            Text("\(Int(shown.y)) down")
        }
    }
}

#endif
