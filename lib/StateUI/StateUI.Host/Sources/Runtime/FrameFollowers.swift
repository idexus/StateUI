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
@_spi(Host) @MainActor public protocol FrameReporter: AnyObject {
    /// Says where it stands, where that changed.
    func reportFrame()
}

/// What the display's frames serve besides the core's cycle: every scroller moving or with something to say, and
/// every element whose frame the tree reads - each in the order its view was made, as one user's transaction a
/// frame.
/// Design: docs/design/host/runtime.md#where-a-view-stands
@_spi(Host) @MainActor public final class FrameFollowers {
    private unowned let runtime: HostRuntime
    private var scrollers: [Int64: HeldScroller] = [:]
    private var reporters: [UInt64: HeldReporter] = [:]
    private var moved = false

    /// How many scrollers and reporters the frames serve.
    var entries: Int { scrollers.count + reporters.count }

    private struct HeldScroller {
        weak var scroller: (any FramedScroller)?
    }

    private struct HeldReporter {
        weak var reporter: (any FrameReporter)?
    }

    init(runtime: HostRuntime) {
        self.runtime = runtime
    }

    /// Keeps the display's frames coming for `scroller`, made `order`th, until it stands and has said everything.
    public func serve(_ scroller: any FramedScroller, order: Int64) {
        scrollers[order] = HeldScroller(scroller: scroller)
        runtime.displayCycle.hold()
    }

    /// Follows where `reporter`, the view of `element`, stands while `reads`, in the order the element was made:
    /// it says where it stands on the next frame as it comes to be read, and again while a reader come since waits
    /// for it; let go once the tree reads it no more, or the element leaves.
    public func follow(_ reporter: any FrameReporter, of element: MountedElement, reads: Bool) {
        let mount = element.mount
        guard reads else { return reporters[mount] = nil }
        let followed = reporters[mount] != nil
        reporters[mount] = HeldReporter(reporter: reporter)
        if !followed || element.frameReportDue { laidOut() }
    }

    /// The element `mount` left the tree: where its view stands is said no more.
    func forget(_ mount: UInt64) {
        reporters[mount] = nil
    }

    /// Something was laid out or moved: whoever reads a frame says it on the display's next frame.
    public func laidOut() {
        guard !reporters.isEmpty, !moved else { return }
        moved = true
        runtime.displayCycle.hold()
    }

    /// Whether a scroller moves or has something to say, or a frame read may have moved.
    public var wantsFrames: Bool {
        moved || scrollers.values.contains { $0.scroller?.wantsFrames == true }
    }

    /// Lets every moving scroller say what the frame at `now` saw it do, then every reporter say where it stands,
    /// each in the order it was made, as one user's transaction.
    public func commit(now: Double) {
        guard !scrollers.isEmpty || moved else { return }
        runtime.performUserTransaction {
            for order in scrollers.keys.sorted() {
                guard let scroller = scrollers[order]?.scroller else {
                    scrollers[order] = nil
                    continue
                }
                scroller.frame(now: now)
                if !scroller.wantsFrames { scrollers[order] = nil }
            }

            reportEveryFrame()
        }
    }

    /// Every element whose frame is read says where it stands at once, where something was laid out since it last
    /// said - for a toolkit telling, once it has laid out and before it draws, that it did: what the reports change
    /// is then drawn in the same frame. A scroller says what it did on the display's frame alone.
    /// Design: docs/design/host/runtime.md#where-a-view-stands
    /// - Returns: whether anything was laid out to say.
    @discardableResult
    public func reportLaidOut() -> Bool {
        guard moved else { return false }
        runtime.displayCycle.inLayoutPass {
            runtime.performUserTransaction {
                reportEveryFrame()
                // What the pass laid out is what is drawn: a frame read by key is read now, in the same transaction.
                runtime.displayCycle.tellReadings()
            }
        }
        return true
    }

    /// Every element whose frame is read says where it stands, in the order it was made, where something moved.
    private func reportEveryFrame() {
        guard moved else { return }
        moved = false
        for order in reporters.keys.sorted() {
            guard let reporter = reporters[order]?.reporter else {
                reporters[order] = nil
                continue
            }
            reporter.reportFrame()
        }
    }
}
