// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A change measures only the native views whose size it can change. A frame
/// that moves one view's extent re-measures that view's ancestors and never
/// the unchanged text beside them; a frame that moves only presentation
/// arranges and measures nothing at all.
@MainActor
final class AppKitMeasurementTests: XCTestCase {
    @MainActor
    func testASizeFrameDoesNotMeasureUnchangedTextAgain() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        host.applyForTesting(samplePage())
        let scroll = try XCTUnwrap(
            host.viewForTesting(id: .named("page")) as? AppKitScrollView)
        let code = try XCTUnwrap(
            host.viewForTesting(id: .named("code")) as? AppKitTextView)
        let box = try XCTUnwrap(host.viewForTesting(id: .named("box")))
        scroll.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
        scroll.layoutSubtreeIfNeeded()
        let measuredBeforeMotion = code.nativeMeasurementCountForTesting

        var growing = HostPatch(id: .named("box"), type: .rectangle)
        growing.properties[VisualElementContract.width.token] = .number(300)
        growing.describedMotions[VisualElementContract.width.token] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(path(to: growing))
        scroll.layoutSubtreeIfNeeded()

        now = 100
        host.advanceAnimationsForTesting()
        scroll.layoutSubtreeIfNeeded()

        XCTAssertEqual(box.frame.width, 210, accuracy: 0.001)
        XCTAssertEqual(code.nativeMeasurementCountForTesting, measuredBeforeMotion)
    }

    @MainActor
    func testAPresentationOnlyChannelFrameArrangesAndMeasuresNothing() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var card = HostPatch(id: .named("card"), type: .rectangle)
        card.properties[VisualElementContract.width.token] = .number(120)
        card.properties[VisualElementContract.height.token] = .number(60)
        card.driven = .replace([
            .translationX: HostStateAttachment(state: handMadeState(91), direction: .inOut, door: .animated, laneKind: .number),
        ])
        var caption = HostPatch(id: .named("caption"), type: .text)
        caption.properties[.text] = .string("A card that slides sideways")
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([card, caption])
        var outer = HostPatch(id: .named("outer"), type: .stack)
        outer.children = .arranged([stack])
        host.applyForTesting(outer)

        let nativeOuter = try XCTUnwrap(
            host.viewForTesting(id: .named("outer")) as? AppKitStackView)
        let nativeStack = try XCTUnwrap(
            host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        let nativeCaption = try XCTUnwrap(
            host.viewForTesting(id: .named("caption")) as? AppKitTextView)
        let nativeCard = try XCTUnwrap(host.viewForTesting(id: .named("card")))
        nativeOuter.frame = NSRect(x: 0, y: 0, width: 400, height: 300)
        nativeOuter.layoutSubtreeIfNeeded()
        let stackArrangements = nativeStack.arrangementCountForTesting
        let outerArrangements = nativeOuter.arrangementCountForTesting
        let captionMeasurements = nativeCaption.nativeMeasurementCountForTesting

        host.applyStateForTesting(handMadeState(91), value: HostBoundary.value(of: HostChannelLanes(
            value: [40],
            destination: [60],
            velocity: [0],
            law: .eased(.milliseconds(400), curve: .linear),
            completion: nil,
            stopped: 0)))
        nativeOuter.layoutSubtreeIfNeeded()

        XCTAssertEqual(
            try XCTUnwrap(nativeCard.layer).affineTransform().tx, 40, accuracy: 0.001)
        XCTAssertEqual(nativeStack.arrangementCountForTesting, stackArrangements)
        XCTAssertEqual(nativeOuter.arrangementCountForTesting, outerArrangements)
        XCTAssertEqual(nativeCaption.nativeMeasurementCountForTesting, captionMeasurements)
    }

    @MainActor
    func testChangedNestedTextStillGrowsEveryAncestor() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(samplePage())
        let scroll = try XCTUnwrap(
            host.viewForTesting(id: .named("page")) as? AppKitScrollView)
        let frame = try XCTUnwrap(host.viewForTesting(id: .named("frame")))
        let notes = try XCTUnwrap(host.viewForTesting(id: .named("notes")))
        scroll.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
        scroll.layoutSubtreeIfNeeded()
        let shortHeight = frame.frame.height

        var longer = HostPatch(id: .named("notes"), type: .text)
        longer.properties[.text] = .string(
            String(repeating: "Press Size and watch the panel grow smoothly. ", count: 30))
        host.applyForTesting(path(to: longer, through: Array(route.dropLast())))
        scroll.layoutSubtreeIfNeeded()

        XCTAssertGreaterThan(frame.frame.height, shortHeight + 20)
        let notesFrame = frame.convert(notes.bounds, from: notes)
        XCTAssertLessThanOrEqual(notesFrame.maxY, frame.bounds.maxY + 0.001)
    }

    @MainActor
    func testASpanTransitionReachesTheTextThatPresentsIt() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var span = HostPatch(id: .named("span"), type: .textSpan)
        span.properties[.text] = .string("Sold out")
        span.properties[.textColor] = .color(red: 0, green: 0, blue: 0, alpha: 255)
        var formatted = HostPatch(id: .named("formatted"), type: .textSpans)
        formatted.children = .arranged([span])
        var label = HostPatch(id: .named("label"), type: .text)
        label.children = .arranged([formatted])
        host.applyForTesting(label)

        var red = HostPatch(id: .named("span"), type: .textSpan)
        red.properties[.textColor] = .color(red: 255, green: 0, blue: 0, alpha: 255)
        red.describedMotions[.textColor] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        var formattedPath = HostPatch(id: .named("formatted"), type: .textSpans)
        formattedPath.children = .changed([red])
        var labelPath = HostPatch(id: .named("label"), type: .text)
        labelPath.children = .changed([formattedPath])
        host.applyForTesting(labelPath)

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("label")) as? AppKitTextView)
        func redComponent() throws -> CGFloat {
            let color = try XCTUnwrap(native.attributedStringValue.attribute(
                .foregroundColor, at: 0, effectiveRange: nil) as? NSColor)
            return try XCTUnwrap(color.usingColorSpace(.sRGB)).redComponent
        }

        now = 100
        host.advanceAnimationsForTesting()
        let midpoint = try redComponent()
        XCTAssertGreaterThan(midpoint, 0.1)
        XCTAssertLessThan(midpoint, 0.9)

        now = 200
        host.advanceAnimationsForTesting()
        XCTAssertEqual(try redComponent(), 1, accuracy: 0.001)
    }

    @MainActor
    func testReapplyingAnUnchangedImageSourceKeepsTheNativeImage() throws {
        let host = testRuntime(resourceDirectory: TestPictures.directory, presentsWindows: false)
        defer { host.finish() }

        var image = HostPatch(id: .named("image"), type: .image)
        image.properties[ImageContract.source.token] = .string("picture.png")
        host.applyForTesting(image)
        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("image")) as? AppKitImageView)
        let shown = try XCTUnwrap(native.image)

        var faded = HostPatch(id: .named("image"), type: .image)
        faded.properties[.opacity] = .number(0.5)
        host.applyForTesting(faded)

        XCTAssertTrue(native.image === shown)
    }

    @MainActor
    func testAPlacedChildsOwnFrameKeepsItsPlacement() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var card = HostPatch(id: .named("card"), type: .rectangle)
        card.properties[.opacity] = .number(1)
        var layout = HostPatch(id: .named("layout"), type: .zStack)
        layout.layout = AppKitRuntime.programForTesting(slot: 95) {
            Placements([Placement(Rect(x: 0, y: 0, width: 100, height: 60), transform: .rotate(30))])
        }
        layout.children = .arranged([card])
        host.applyForTesting(layout)
        host.presentLayoutForTesting(95)

        let nativeLayout = try XCTUnwrap(host.viewForTesting(id: .named("layout")))
        let nativeCard = try XCTUnwrap(host.viewForTesting(id: .named("card")))
        nativeLayout.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        nativeLayout.layoutSubtreeIfNeeded()
        let placed = try XCTUnwrap(nativeCard.layer).affineTransform()
        XCTAssertEqual(placed.b, sin(30 * .pi / 180), accuracy: 0.001)

        var fading = HostPatch(id: .named("card"), type: .rectangle)
        fading.properties[.opacity] = .number(0.4)
        fading.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        var path = HostPatch(id: .named("layout"), type: .zStack)
        path.children = .changed([fading])
        host.applyForTesting(path)
        nativeLayout.layoutSubtreeIfNeeded()

        now = 100
        host.advanceAnimationsForTesting()
        nativeLayout.layoutSubtreeIfNeeded()

        XCTAssertEqual(
            try XCTUnwrap(nativeCard.layer).affineTransform().b, placed.b, accuracy: 0.001)
    }

    /// A placing layout's run moves its children and nothing else: the run is
    /// the layout's own arithmetic over the room it was given, so a frame of it
    /// neither measures the page again nor arranges the layout's parent - what a
    /// run of cards turned by the hand does on every frame.
    @MainActor
    func testAPlacementRunFrameMovesItsChildrenAndMeasuresNothingElse() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var card = HostPatch(id: .named("card"), type: .rectangle)
        card.properties[.opacity] = .number(1)
        var layout = HostPatch(id: .named("layout"), type: .zStack)
        layout.properties[VisualElementContract.height.token] = .number(120)
        let held = HeldRun(Placements([Placement(Rect(x: 0, y: 0, width: 100, height: 60))]))
        layout.layout = AppKitRuntime.programForTesting(slot: 96) { held.placements }
        layout.children = .arranged([card])
        var caption = HostPatch(id: .named("caption"), type: .text)
        caption.properties[.text] = .string("The card in front")
        var outer = HostPatch(id: .named("outer"), type: .stack)
        outer.children = .arranged([layout, caption])
        host.applyForTesting(outer)
        host.presentLayoutForTesting(96)

        let nativeOuter = try XCTUnwrap(
            host.viewForTesting(id: .named("outer")) as? AppKitStackView)
        let nativeCaption = try XCTUnwrap(
            host.viewForTesting(id: .named("caption")) as? AppKitTextView)
        let nativeCard = try XCTUnwrap(host.viewForTesting(id: .named("card")))
        nativeOuter.frame = NSRect(x: 0, y: 0, width: 400, height: 300)
        nativeOuter.layoutSubtreeIfNeeded()
        let arrangements = nativeOuter.arrangementCountForTesting
        let measurements = nativeCaption.nativeMeasurementCountForTesting

        held.placements = Placements([Placement(Rect(x: 80, y: 20, width: 100, height: 60))])
        host.presentLayoutForTesting(96)
        nativeOuter.layoutSubtreeIfNeeded()

        XCTAssertEqual(nativeCard.frame.origin.x, 80, accuracy: 0.001, "the run moved the card")
        XCTAssertEqual(nativeOuter.arrangementCountForTesting, arrangements, "the layout's parent arranged nothing")
        XCTAssertEqual(
            nativeCaption.nativeMeasurementCountForTesting, measurements,
            "nothing beside the layout was measured again")
    }

    /// The containers from the page scroller down to the moving box, in the
    /// order a sparse patch walks them.
    private let route: [(String, NodeType)] = [
        ("page", .scrollView),
        ("content", .stack),
        ("part", .stack),
        ("frame", .zStack),
        ("boxed", .stack),
        ("sample", .stack),
    ]

    /// A sparse patch reaching one element through its unchanged ancestors.
    private func path(
        to leaf: HostPatch,
        through ancestors: [(String, NodeType)]? = nil
    ) -> HostPatch {
        (ancestors ?? route).reversed().reduce(leaf) { child, ancestor in
            var parent = HostPatch(id: .named(ancestor.0), type: ancestor.1)
            parent.children = .changed([child])
            return parent
        }
    }

    /// A change inside a pane is laid out inside it: a pane gives its page all
    /// of its room, so neither the pane nor anything around it is asked. A
    /// label's report that reached a sidebar view item's glass container held
    /// every scroll event of the Gallery ~90 ms.
    @MainActor
    func testAChangeInsideAPaneIsLaidOutInsideIt() {
        let label = NSTextField(labelWithString: "12")
        let stack = AppKitStackView(orientation: .vertical)
        stack.setItems([AppKitLayoutChild(view: label)])
        let page = AppKitSingleChildView()
        page.setItem(AppKitLayoutChild(view: stack))
        let pane = AppKitPaneView()
        pane.setItem(AppKitLayoutChild(view: page))
        let plain = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        plain.addSubview(pane)
        pane.frame = plain.bounds
        let holder = AppKitSingleChildView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        holder.setItem(AppKitLayoutChild(view: plain))
        holder.layoutSubtreeIfNeeded()
        pane.layoutSubtreeIfNeeded()
        for view in [holder, plain, pane, page, stack] {
            XCTAssertFalse(view.needsLayout, "\(type(of: view)) starts laid out")
        }

        label.invalidateMeasurements()

        XCTAssertTrue(stack.needsLayout, "the stack holding the change lays out")
        XCTAssertTrue(page.needsLayout, "and the page")
        XCTAssertFalse(pane.needsLayout, "the pane is not asked")
        XCTAssertFalse(plain.needsLayout, "nor anything around it")
        XCTAssertFalse(holder.needsLayout)
    }

    /// A change inside a window's page is laid out by the page: the window's
    /// content gives its page all of its room and is not asked.
    @MainActor
    func testAChangeInsideAWindowsPageDoesNotAskTheWindow() {
        let label = NSTextField(labelWithString: "12")
        let page = AppKitSingleChildView()
        page.setItem(AppKitLayoutChild(view: label))
        let content = AppKitWindowContentView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        content.set(page: page, overlays: [])
        content.layoutSubtreeIfNeeded()

        label.invalidateMeasurements()

        XCTAssertTrue(page.needsLayout)
        XCTAssertFalse(content.needsLayout)
    }

    /// A change in a scroller reaches the scroller over the clip view it keeps,
    /// because the scroller measures what it holds.
    @MainActor
    func testAChangeInAScrollerReachesTheScrollerOverItsClipView() {
        let label = NSTextField(labelWithString: "12")
        let scroll = AppKitScrollView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        scroll.setItems([AppKitLayoutChild(view: label)])
        scroll.layoutSubtreeIfNeeded()

        label.invalidateMeasurements()

        XCTAssertTrue(scroll.needsLayout)
    }

    /// A change in a tab reaches its tabbed view over the native tab view,
    /// because the tabbed view measures its pages.
    @MainActor
    func testAChangeInATabReachesItsTabView() {
        let label = NSTextField(labelWithString: "12")
        let page = AppKitSingleChildView()
        page.setItem(AppKitLayoutChild(view: label))
        let tabs = AppKitTabView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        tabs.setItems(
            [AppKitTab(id: .named("one"), layout: AppKitLayoutChild(view: page), tab: ShownChoice("One", picture: nil), image: nil)],
            requestedIndex: 0)
        tabs.layoutSubtreeIfNeeded()

        label.invalidateMeasurements()

        XCTAssertTrue(tabs.needsLayout)
    }

    /// A plain native view that counts how often it is asked its size.
    private final class CountingView: NSView {
        private(set) var measured = 0

        override var intrinsicContentSize: NSSize {
            measured += 1
            return NSSize(width: 40, height: 20)
        }
    }

    /// A VIEW APPKIT SIZED ANEW, WITH NOTHING THE TREE CHANGED, IS PLACED AGAIN BY THE LAYOUT MEASURING IT: a
    /// picture that arrives - told to its view as a late file is - stands the words after it right of its width,
    /// with no patch behind it.
    /// Design: docs/design/host/layout.md#a-view-its-toolkit-sized-anew
    @MainActor
    func testAPictureThatArrivesIsPlacedAgainByTheLayoutMeasuringIt() throws {
        let host = AppKitRuntime.running {
            Layout([0, 1], parameters: State(wrappedValue: 0.0).projectedValue) { index in
                if index == 0 { Image("arrives-late") } else { Text("after") }
            } placements: { context, _ in
                var across = 0.0
                return context.subviews.map { view in
                    let size = view.sizeThatFits()
                    defer { across += size.width }
                    return Placement(Rect(x: across, y: 0, width: size.width, height: size.height))
                }
            }
        }
        defer { host.finish() }
        let picture = try XCTUnwrap(host.nativeViews(AppKitImageView.self).first)
        let layout = try XCTUnwrap(host.runtime.tree.root?.first(type: .layout))
        // Where the layout's program puts the words: after the picture, as wide as it measured.
        let words = { layout.placements?.places.last?.bounds.x ?? 0 }
        func settle(until done: () -> Bool) {
            for _ in 0..<150 {
                guard !done() else { break }
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
                host.runtime.pump.turn()
                host.displayFrameForTesting()
                host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()
            }
        }
        var turns = 0
        settle {
            turns += 1
            return turns > 5
        }
        XCTAssertEqual(words(), 0, "no picture yet: the words stand where the row begins")

        picture.apply(image: NSImage(size: NSSize(width: 64, height: 16)), aspect: .fit, animationPlaying: false)
        settle { words() > 0 }

        XCTAssertEqual(words(), 64, accuracy: 0.5, "placed by the size the picture arrived at")
    }

    /// Every StateUI container measures itself. One a parent measured through
    /// AppKit's fitting built a constraint engine for every question: the
    /// grids of the Gallery's scroll sample, asked again on each scroll report,
    /// held every scroll event ~110 ms.
    @MainActor
    func testEveryContainerMeasuresItself() {
        let containers: [NSView] = [
            AppKitStackView(orientation: .vertical),
            AppKitGridView(),
            AppKitZStackView(),
            AppKitNavigationStackView(),
            AppKitSingleChildView(),
            AppKitScrollView(frame: .zero),
            AppKitTabView(frame: .zero),
        ]

        for container in containers {
            XCTAssertTrue(
                container is AppKitWidthConstrainedMeasuring,
                "\(type(of: container)) measures itself")
        }
    }

    func testANestedWrappingColumnMeasuresAgainstItsOfferedHeight() {
        let column = AppKitStackView(orientation: .vertical)
        column.lines = .wrapped()
        column.spacing = 8
        column.setItems([20, 30, 12].map { height in
            AppKitLayoutChild(view: NSView(), width: 40, height: CGFloat(height))
        })
        let child = AppKitLayoutChild(view: column)

        XCTAssertEqual(child.size(offered: 120, height: 58), Size(width: 88, height: 58))
        XCTAssertEqual(child.size(offered: 120), Size(width: 40, height: 78))
        XCTAssertEqual(child.size(offered: 120, height: 58), Size(width: 88, height: 58))
    }

    /// A grid keeps what it measured: asked again, it asks its children
    /// nothing until something under it changes.
    @MainActor
    func testAGridMeasuredAgainAsksItsChildrenNothing() {
        let child = CountingView()
        let grid = AppKitGridView()
        grid.rows = Thresholds([.automatic])
        grid.columns = Thresholds([.automatic])
        grid.setItems([AppKitLayoutChild(view: child)])

        let first = AppKitLayoutChild(view: grid).fittingSize()
        let measured = child.measured
        let again = AppKitLayoutChild(view: grid).fittingSize()

        XCTAssertEqual(again, first)
        XCTAssertGreaterThan(measured, 0)
        XCTAssertEqual(child.measured, measured, "the grid kept its answer")

        child.invalidateMeasurements()
        _ = AppKitLayoutChild(view: grid).fittingSize()
        XCTAssertGreaterThan(child.measured, measured, "and forgets it when a child changes")
    }

    /// A child that fills its holder is laid out without being measured: its
    /// natural size decides nothing.
    @MainActor
    func testAChildThatFillsItsHolderIsNotMeasuredToBeLaidOut() {
        let child = CountingView()
        let holder = AppKitSingleChildView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        holder.setItem(AppKitLayoutChild(view: child))

        holder.layoutSubtreeIfNeeded()

        XCTAssertEqual(child.frame, holder.bounds)
        XCTAssertEqual(child.measured, 0)
    }

    /// A page shaped like a Gallery sample: an example in a bordered card,
    /// its notes, and a long code listing in a horizontal scroller below it.
    private func samplePage() -> HostPatch {
        func label(_ id: String, _ text: String) -> HostPatch {
            var label = HostPatch(id: .named(id), type: .text)
            label.properties[.text] = .string(text)
            label.properties[.fontSize] = .number(13)
            return label
        }

        func node(
            _ id: String,
            _ type: NodeType,
            _ properties: [PropertyKey: MemberValue] = [:],
            _ children: [HostPatch]
        ) -> HostPatch {
            var node = HostPatch(id: .named(id), type: type)
            node.properties = properties
            node.children = .arranged(children)
            return node
        }

        var box = HostPatch(id: .named("box"), type: .rectangle)
        box.properties[VisualElementContract.width.token] = .number(120)
        box.properties[VisualElementContract.height.token] = .number(56)
        box.properties[.horizontalAlignment] = .enumeration(HorizontalAlignment.start.rawValue)
        var button = HostPatch(id: .named("size"), type: .button)
        button.properties[.text] = .string("Size")

        let listing = (1...80)
            .map { "        let line\($0) = panel.width(wide ? 300 : 120) // \($0)" }
            .joined(separator: "\n")

        return node("page", .scrollView, [
            .orientations: .enumeration(Orientations.vertical.rawValue),
        ], [
            node("content", .stack, [
                .padding: .numbers([24, 24, 24, 24]),
                StackElementContract.spacing.token: .number(16),
            ], [
                node("part", .stack, [StackElementContract.spacing.token: .number(16)], [
                    label("title", "EXAMPLE"),
                    node("frame", .zStack, [:], [
                        node("boxed", .stack, [
                            .padding: .numbers([16, 16, 16, 16]),
                            StackElementContract.spacing.token: .number(10),
                        ], [
                            node("sample", .stack, [StackElementContract.spacing.token: .number(10)], [
                                box,
                                node("buttons", .stack, [StackContract.orientation.token: Orientation.horizontal.memberValue, StackElementContract.spacing.token: .number(8)], [button]),
                            ]),
                            label("notes", "Press Size."),
                        ]),
                    ]),
                ]),
                node("listing", .stack, [StackElementContract.spacing.token: .number(8)], [
                    label("heading", "IN SWIFT"),
                    node("codeFrame", .zStack, [:], [
                        node("codeScroll", .scrollView, [
                            .orientations: .enumeration(Orientations.horizontal.rawValue),
                        ], [
                            node("codeStack", .stack, [:], [label("code", listing)]),
                        ]),
                    ]),
                ]),
            ]),
        ])
    }
}

/// The run a layout program written by hand answers, which a test replaces between two frames.
@MainActor
private final class HeldRun {
    var placements: Placements
    init(_ placements: Placements) { self.placements = placements }
}
#endif
