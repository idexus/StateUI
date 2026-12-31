// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Which of an element's two rectangles the application reads by key.
struct ViewFrameReads: Equatable {
    var layout = false
    var presentation = false

    /// Whether it reads either.
    var any: Bool { layout || presentation }
}

/// Where a view stood as its host last said it: the numbers of that moment, and where its layout put it then - worked
/// out at once, as what is left of a way is of the same moment as the numbers it is added to.
/// Design: docs/design/host/runtime.md#two-rectangles
struct StandingFrame {
    /// The host's eight numbers.
    let numbers: [Double]

    /// Where the layout puts the view, a report's eight numbers.
    let layout: [Double]

    /// Whether a way, the view's own or a layout's above it, carried the corners.
    private let cornerWorkedOut: Bool

    /// Where `numbers` say `element` stands, its layout's rectangle `last`'s where it is no other.
    @MainActor
    init(_ numbers: [Double], of element: MountedElement, after last: StandingFrame?) {
        let (frame, carried) = element.layoutFrame(from: numbers)
        self.numbers = numbers
        if let last, !MountedElement.isAnother(frame, than: last.layout, cornerWorkedOut: carried || last.cornerWorkedOut) {
            (layout, cornerWorkedOut) = (last.layout, last.cornerWorkedOut)
        } else {
            (layout, cornerWorkedOut) = (frame, carried)
        }
    }
}

/// Where an element stands, said to the tree that reads it, the same on every host.
/// Design: docs/design/host/runtime.md#where-a-view-stands
extension MountedElement {
    /// Whether the tree reads where this element itself stands: a reading of its frame by key, a layout's program or a
    /// hand's unit worked out of its room, or - a sidebar view - the state its sidebar's place drives
    /// (`reportSidebarOverlays(_:in:)`), said with it once laid out.
    public var readsOwnFrame: Bool {
        hasFrameCollector || viewFrameReads.any || driven[.sidebarOverlays] != nil || layoutProgram != nil || canvas != nil || movesByItsLength
            || holdsDismissing || interaction?.drag?.dismissal != nil
    }

    private var hasFrameCollector: Bool {
        guard let kind = frameRequest?.kind else { return false }
        var ancestor = parent
        while let view = ancestor {
            if view.frameRequest?.collects == kind { return true }
            ancestor = view.parent
        }
        return false
    }

    func refreshCollectedReaders() {
        for child in children {
            if child.frameRequest?.kind != nil { child.native.viewFrameReadersChanged() }
            child.refreshCollectedReaders()
        }
    }

    /// Whether the hand moves a value by the element's own length: the unit is read off where it stands.
    private var movesByItsLength: Bool {
        interaction?.values.contains { value in
            if case .translation(_, .containerLength, _) = value.gesture { return true }
            return false
        } == true
    }

    /// Says where the element stands, as its host read it off the toolkit - `numbers`, a frame report's eight, the
    /// view where it is now with no transform in them: kept while its frame is read by key, which is told what it
    /// shows once the frame is shown or the layout pass ends (`ShownReads.tell`).
    /// Design: docs/design/host/runtime.md#two-rectangles
    public func reportFrame(_ numbers: [Double], in runtime: HostRuntime) {
        guard lifecycle == .active else { return }
        // A layout's program works its children's places out of the room: it is told every room laid out.
        // Design: docs/design/host/layout.md#a-layout-program
        if numbers.count >= 4 {
            laidOutCorner = Point(x: numbers[0], y: numbers[1])
            if canvas != nil, laidOutRoom?.width != numbers[2] || laidOutRoom?.height != numbers[3] {
                tree?.dirtyCanvases.insert(mount)
            }
            laidOutRoom = (numbers[2], numbers[3])
            layoutProgram?.layOut(numbers[2], numbers[3])
        }
        guard viewFrameReads.any else { return }

        standingFrame = numbers.count >= 8 ? StandingFrame(numbers, of: self, after: standingFrame) : nil
        frameReportDue = false
    }

    /// Whether the layout's rectangle is another than the one last said. A place - the first four numbers -
    /// is another where any number of it is: the last step of a size coming to rest is said, however short. A
    /// corner worked out while a place travels carries its arithmetic's last digits, which are no move: one
    /// worked out, now or as it was said, is another only further than a millionth of a point.
    static func isAnother(_ frame: [Double], than said: [Double], cornerWorkedOut: Bool) -> Bool {
        guard said.count == frame.count, frame.count >= 4 else { return true }
        if frame.prefix(4) != said.prefix(4) { return true }
        guard cornerWorkedOut else { return frame != said }
        return zip(frame.dropFirst(4), said.dropFirst(4)).contains { abs($0 - $1) > 1e-6 }
    }

    /// Where the safe area of the room this element stands in - its page, a popover - begins in its window: the corner
    /// there of what the room's space was said in (`standsContent(in:)`), which its host answers as `corner`, and what
    /// stands clear in that space; nil in no room, or in one whose view stands nowhere yet.
    /// Design: docs/design/host/runtime.md#where-the-safe-area-begins
    public func safeAreaCorner(room corner: (_ room: MountedElement) -> Point?) -> Point? {
        var each: MountedElement? = self
        while let element = each, !element.isRoom { each = element.parent }
        guard let room = each, let at = corner(room) else { return nil }
        let safe = room.roomSpace?.safe
        return Point(x: at.x + (safe?.x ?? 0), y: at.y + (safe?.y ?? 0))
    }

    /// The element's frame is read as `reads` says from now on: a read come since is due the standing report, and with
    /// none left what the host last said is kept no more - one that comes later is told where the view stands then.
    func readFrame(as reads: ViewFrameReads) {
        viewFrameReads = reads
        frameReportDue = reads.any
        guard !reads.any else { return }
        standingFrame = nil
    }

    /// What a key reads of the element's frame - `.layoutFrame` or `.presentationFrame` - a report's eight numbers,
    /// from what its host last said, a transform as it is presented now; nil until its host said where it stands.
    /// Design: docs/design/host/runtime.md#a-frame-read-by-key
    func shownFrame(_ property: PropertyKey) -> MemberValue? {
        standingFrame.map { .numbers(property == .layoutFrame ? $0.layout : presentationFrame(from: $0.numbers)) }
    }

    /// Where the element's place stands now and where its layout puts it, while the two differ: a child its
    /// layout's motion carries, or one a layout program's body brings onto its place.
    var travel: (standing: Rect, destination: Rect)? {
        tree?.travelingLayouts.travel(of: mount) ?? parent?.programTravel(of: self)
    }

    /// The layout's rectangle from the host's report: the element where its layout puts it - at its destination where
    /// its place travels - and its corners where they stand once it and every layout above it have come to theirs;
    /// and whether a way, its own or a layout's above it, carried those corners.
    func layoutFrame(from numbers: [Double]) -> (frame: [Double], carried: Bool) {
        guard numbers.count >= 8 else { return (numbers, false) }

        var frame = numbers
        var (across, down) = (0.0, 0.0)
        if let own = travel {
            // What is left of its own way, from where the toolkit holds it now - the numbers its corner was read with.
            if let paneFrame {
                across += own.destination.x - paneFrame.slot.x
                down += own.destination.y - paneFrame.slot.y
                frame[0] += across
                frame[1] += down
            } else {
                across += own.destination.x - numbers[0]
                down += own.destination.y - numbers[1]
                frame.replaceSubrange(
                    0..<4, with: [own.destination.x, own.destination.y, own.destination.width, own.destination.height])
            }
        }
        var above = layoutDrawnIn
        while let layout = above {
            if let carried = layout.travel {
                across += carried.destination.x - carried.standing.x
                down += carried.destination.y - carried.standing.y
            }
            above = layout.layoutDrawnIn
        }
        guard across != 0 || down != 0 else { return (frame, false) }
        frame[4] += across
        frame[5] += down
        frame[6] += across
        frame[7] += down
        return (frame, true)
    }

    /// How the element stands now, for whoever asks: where its layout puts it, the rectangle around what is drawn
    /// of it and how it is drawn, a motion's sample where one runs; nil while it is the application's no more, its
    /// view stands in no window, or no layout placed it yet.
    /// Design: docs/design/core/acts.md#where-a-view-stands-asked
    public var presentationSample: PresentationSample? {
        guard lifecycle == .active, let numbers = native.frameNumbers(), numbers.count >= 8 else { return nil }

        let placed = layoutFrame(from: numbers).frame
        let drawn = presentationFrame(from: numbers)
        let transform = drawingTransform
        return PresentationSample(
            layoutFrame: Rect(x: placed[0], y: placed[1], width: placed[2], height: placed[3]),
            presentationFrame: Rect(x: drawn[0], y: drawn[1], width: drawn[2], height: drawn[3]),
            translation: Point(x: transform.translationX, y: transform.translationY), scaleX: transform.scaleX,
            scaleY: transform.scaleY, rotation: transform.rotation, opacity: number(.opacity) ?? 1)
    }

    /// The presentation's rectangle from the host's report: the one around the element as it is drawn where it
    /// stands now, under its own transform - its move, its turn and its scales about its pivot.
    func presentationFrame(from numbers: [Double]) -> [Double] {
        guard numbers.count >= 8 else { return numbers }

        let place = Rect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
        let drawn = drawingTransform.bounds(of: place)
        guard drawn != place else { return numbers }
        let (across, down) = (drawn.x - place.x, drawn.y - place.y)
        return [
            drawn.x, drawn.y, drawn.width, drawn.height, numbers[4] + across, numbers[5] + down,
            numbers[6] + across, numbers[7] + down,
        ]
    }

    /// Whether a view may say where it stands: once a layout placed it - StateUI's (`placed`), or its toolkit's
    /// giving it a size - and never before, as a view meets a display frame before the pass that places it.
    public static func isLaidOut(placed: Bool, width: Double, height: Double) -> Bool {
        placed || width > 0 || height > 0
    }

    /// A frame report's eight numbers for a view standing at `place` in its parent, its top left corner at
    /// `corner` in its window, and the window's content - clear of its chrome - beginning at `content`: the place,
    /// the corner in the window, and the corner from the content's.
    public static func frameNumbers(place: Rect, corner: Point, content: Point) -> [Double] {
        [place.x, place.y, place.width, place.height, corner.x, corner.y, corner.x - content.x, corner.y - content.y]
    }

    /// Where the top left corner of the element's laid-out rectangle stands in its window, no transform in it: the
    /// toolkit's own (`toolkit`) where no transform and no layout's program stands on the element or a layout above
    /// it, else the corner of the layout placing it, with its `place` there added and that layout's `scrolled`
    /// offset taken away. What the hand moves is taken back from the toolkit's corner (`movedByTheHand`).
    /// Design: docs/design/host/runtime.md#a-corner-in-the-window
    public func cornerInWindow(
        toolkit: (MountedElement) -> Point? = { $0.native.cornerAsDrawn },
        place: (MountedElement) -> Point?, scrolled: (MountedElement) -> Point
    ) -> Point? {
        guard standsApartFromItsToolkit, let parent = layoutDrawnIn, let at = place(self),
              let above = parent.cornerInWindow(toolkit: toolkit, place: place, scrolled: scrolled)
        else {
            let moved = movedByTheHand
            return toolkit(self).map { Point(x: $0.x - moved.x, y: $0.y - moved.y) }
        }
        if let paneFrame {
            let local = paneFrame.place(at)
            return Point(x: above.x + local.x, y: above.y + local.y)
        }
        let scroll = scrolled(parent)
        return Point(x: above.x + at.x - scroll.x, y: above.y + at.y - scroll.y)
    }

    /// Whether its toolkit's corner may not be where the element stands: a transform - a move, a turn, a size - stands
    /// on it or on a layout above it, or a layout's program places one of them, which a toolkit laying out apart from
    /// the display frame stands there only at its next pass.
    var standsApartFromItsToolkit: Bool {
        var each: MountedElement? = self
        while let element = each {
            if Self.transforms.contains(where: { (element.drawn($0.property) ?? $0.none) != $0.none }) { return true }
            if element.placingTransform != nil { return true }
            each = element.layoutDrawnIn
        }
        return false
    }

    /// The layout this one is drawn in, the nearest above it with a view; nil for what stands elsewhere whatever view declared it -
    /// a sheet's page, a popover, an overlay - whose corner its toolkit says. `layoutParent` is the one that places it.
    private var layoutDrawnIn: MountedElement? {
        guard type != .overlay, let holder = drawnIn else { return nil }
        return holder.native.presentsView ? holder : holder.layoutDrawnIn
    }

    /// How far a press or the hand moves the view and what it is drawn in: in a toolkit's corner, and in no place - but in the place
    /// a layout's program gives.
    private var movedByTheHand: Point {
        var (moved, each): (Point, MountedElement?) = (.zero, self)
        while let view = each {
            if view.programPlacing == nil {
                let (pressed, held) = (view.local.pressed.translation, view.local.held ?? .zero)
                moved = Point(x: moved.x + pressed.x + held.x, y: moved.y + pressed.y + held.y)
            }
            each = view.layoutDrawnIn
        }
        return moved
    }

    /// The properties transforming what a view draws, each with the value that leaves it as it stands.
    private static let transforms: [(property: PropertyKey, none: Double)] = [
        (.translationX, 0), (.translationY, 0), (.rotation, 0), (.rotationX, 0), (.rotationY, 0),
        (.scale, 1), (.scaleX, 1), (.scaleY, 1),
    ]
}
