// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A scroller the display's frames serve while it moves or has something to say.
@_spi(Host) @MainActor public protocol FramedScroller: AnyObject {
    /// Whether it still wants the display's frames.
    var wantsFrames: Bool { get }

    /// Says what the frame at `now` saw it do.
    func frame(now: Double)
}

/// An element whose frame the tree reads.
@_spi(Host) @MainActor public protocol ViewFrameReporter: AnyObject {
    /// Says where it stands, where that changed.
    func reportFrame()
}

/// What the display's frames serve besides the core's cycle: every scroller moving or with something to say, and
/// every element whose frame the tree reads - each in the order its view was made, as one user's transaction a
/// frame.
/// Design: docs/design/host/runtime.md#where-a-view-stands
@_spi(Host) @MainActor public final class FrameFollowers {
    private unowned let runtime: HostRuntime
    private var scrollers: [Int64: Weak<AnyObject>] = [:]
    private var reporters: [UInt64: Weak<AnyObject>] = [:]
    private var moved = false

    /// Whether a frame placed views elsewhere than their last report said, which their toolkit answers for once its
    /// layout pass ends: no reading joins the old place with what the frame shows.
    /// Design: docs/design/host/runtime.md#two-rectangles
    private(set) var placesOwed = false

    /// Whether anything reads where a view stands: a host then lays out within its frame, for what that says to be drawn
    /// in it.
    public var followsViews: Bool { !reporters.isEmpty || !runtime.tree.frameCollectors.isEmpty || endsWaitForAFrame }

    /// How many scrollers and reporters the frames serve.
    var entries: Int { scrollers.count + reporters.count }

    init(runtime: HostRuntime) {
        self.runtime = runtime
    }

    /// Keeps the display's frames coming for `scroller`, made `order`th, until it stands and has said everything.
    public func serve(_ scroller: any FramedScroller, order: Int64) {
        scrollers[order] = Weak(scroller as AnyObject)
        runtime.displayCycle.hold()
    }

    /// Follows where `reporter`, the view of `element`, stands while `reads`, in the order the element was made:
    /// it says where it stands on the next frame as it comes to be read, and again while a reader come since waits
    /// for it; let go once the tree reads it no more, or the element leaves.
    public func follow(_ reporter: any ViewFrameReporter, of element: MountedElement, reads: Bool) {
        let mount = element.mount
        guard reads else { return reporters[mount] = nil }
        let followed = reporters[mount] != nil
        reporters[mount] = Weak(reporter as AnyObject)
        if !followed || element.frameReportDue { laidOut() }
    }

    /// The element `mount` left the tree: where its view stands is said no more.
    func forget(_ mount: UInt64) {
        reporters[mount] = nil
        ends[mount] = nil
    }

    /// The lists whose room is checked once the toolkit laid out and the host came to rest, by their element's mount.
    private var lists: [UInt64: Weak<ItemHolders>] = [:]
    /// Whether anything was laid out since the lists were last checked, and whether the toolkit then said it laid
    /// out: only its own word follows its pass, a frame's presenting comes before it.
    private var layoutSinceCheck = false
    private var roomsOwed = false

    /// Checks `list`'s room whenever its toolkit lays out and the host comes to rest, while it lives.
    /// Design: docs/design/host/items.md#a-list-with-no-room
    func watchRoom(of list: ItemHolders) {
        guard let mount = list.element?.mount else { return }
        lists[mount] = Weak(list)
    }

    /// What a list that may have come to its end waits for: its toolkit's layout, a frame at the longest - where the toolkit
    /// had nothing to lay out - then whatever layout comes next.
    private enum EndWait {
        case layout, frame, nextLayout
    }

    /// The lists holding an item near their end in view, by their element's mount, until it is known whether the user sees it.
    /// Design: docs/design/host/items.md#the-end-reached
    private var ends: [UInt64: (list: Weak<ItemHolders>, wait: EndWait)] = [:]

    private var endsWaitForAFrame: Bool { ends.values.contains { $0.wait != .nextLayout } }

    /// `list` may have come to its end.
    func asksForItsEnd(_ list: ItemHolders) {
        guard let mount = list.element?.mount, ends[mount]?.wait ?? .nextLayout == .nextLayout else { return }
        ends[mount] = (Weak(list), .layout)
        runtime.displayCycle.hold()
    }

    /// Asks the lists for their end, in the order they were made: every one as the toolkit laid out, else those that waited a
    /// frame for it.
    private func findEnds(laidOut: Bool) {
        for mount in ends.keys.sorted() {
            guard let (list, wait) = ends[mount] else { continue }
            if laidOut || wait == .frame {
                // Off the table first: what hears the end may bring another question.
                ends[mount] = nil
                if list.object?.findEnd() == true, ends[mount] == nil { ends[mount] = (list, .nextLayout) }
            } else if wait == .layout {
                ends[mount]?.wait = .frame
            }
        }
    }

    /// Checks every list's room now, in the order the lists were made: for a host whose layout and rest are one
    /// moment, as the test model's.
    public func checkRooms() {
        roomsOwed = false
        layoutSinceCheck = false
        for mount in lists.keys.sorted() {
            guard let list = lists[mount]?.object, list.element != nil else {
                lists[mount] = nil
                continue
            }
            list.checkRoom()
        }
    }

    /// The host came to rest: the lists laid out since are checked, the toolkit's last layout standing.
    func cameToRest() {
        if roomsOwed { checkRooms() }
    }

    /// Something was laid out or moved: whoever reads a frame says it on the display's next frame.
    public func laidOut() {
        if !lists.isEmpty { layoutSinceCheck = true }
        guard !reporters.isEmpty || !runtime.tree.frameCollectors.isEmpty, !moved else { return }
        moved = true
        runtime.displayCycle.hold()
    }

    /// A presentation placed views elsewhere, and is done: where their toolkit lays out after it, its pass says where they
    /// stand; where a view stands as it is set, they say so now, `inAFrame` that draws them. Between two frames they wait
    /// for the next: what a reading writes takes a turn, whose time has gone on and moves the views again.
    /// Design: docs/design/host/runtime.md#two-rectangles
    func placesPresented(inAFrame: Bool) {
        guard moved, !reporters.isEmpty else { return }
        guard inAFrame, runtime.toolkit?.laysOutAfterFrame == false else { return placesOwed = true }
        runtime.performUserTransaction { reportEveryViewFrame() }
    }

    /// Whether a scroller moves or has something to say, or a frame read may have moved.
    public var wantsFrames: Bool {
        moved || endsWaitForAFrame || scrollers.values.contains { ($0.object as? any FramedScroller)?.wantsFrames == true }
    }

    /// Lets every moving scroller say what the frame at `now` saw it do, then every reporter say where it stands,
    /// each in the order it was made, as one user's transaction.
    public func commit(now: Double) {
        guard !scrollers.isEmpty || moved || endsWaitForAFrame else { return }
        runtime.performUserTransaction {
            for order in scrollers.keys.sorted() {
                guard let scroller = scrollers[order]?.object as? any FramedScroller else {
                    scrollers[order] = nil
                    continue
                }
                scroller.frame(now: now)
                if !scroller.wantsFrames { scrollers[order] = nil }
            }

            let owed = placesOwed
            reportEveryViewFrame()
            findEnds(laidOut: false)
            // The pass the last frame's places waited for said nothing: told now as they stand, never held on. Where a view
            // stands as it is set the frame under way says it.
            if owed, runtime.toolkit?.laysOutAfterFrame == true { runtime.displayCycle.readLayoutWhenShown() }
        }
    }

    /// Every element whose frame is read says where it stands at once, where something was laid out since it last
    /// said - for a toolkit telling, once it has laid out and before it draws, that it did: what the reports change
    /// is then drawn in the same frame. A scroller says what it did on the display's frame alone.
    /// Design: docs/design/host/runtime.md#where-a-view-stands
    /// - Returns: whether anything was laid out to say.
    @discardableResult
    public func reportLaidOut() -> Bool {
        if layoutSinceCheck { roomsOwed = true }
        defer { if roomsOwed, runtime.displayCycle.isAtRest { checkRooms() } }
        guard moved || !ends.isEmpty else { return false }
        runtime.displayCycle.inLayoutPass {
            runtime.performUserTransaction {
                reportEveryViewFrame()
                findEnds(laidOut: true)
                runtime.displayCycle.readLayoutWhenShown()
            }
        }
        return true
    }

    /// Every element whose frame is read says where it stands, in the order it was made, where something moved.
    private func reportEveryViewFrame() {
        guard moved else { return }
        (moved, placesOwed) = (false, false)
        for order in reporters.keys.sorted() {
            guard let reporter = reporters[order]?.object as? any ViewFrameReporter else {
                reporters[order] = nil
                continue
            }
            reporter.reportFrame()
        }
        runtime.tree.reportFrameSets()
    }
}
