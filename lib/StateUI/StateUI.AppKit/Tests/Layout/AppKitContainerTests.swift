// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitContainerTests: XCTestCase {
    /// An oval scroller draws its outline along the oval, not as its layer's border: a rectangular border under its
    /// oval mask would show only as slivers where the oval meets its bounds.
    func testAnOvalScrollerDrawsNoOutline() {
        let scroll = AppKitScrollView(frame: NSRect(x: 0, y: 0, width: 100, height: 60))
        scroll.setBox(stroke: Color.red.memberValue, lineWidth: 2, shape: BoxShape.ellipse.memberValue)
        XCTAssertEqual(scroll.layer?.borderWidth ?? 0, 0, "an oval draws its layer's rectangular border")

        scroll.setBox(stroke: Color.red.memberValue, lineWidth: 2, shape: BoxShape.rectangle.memberValue)
        XCTAssertEqual(scroll.layer?.borderWidth, 2, "a rectangle draws its outline")
    }

    /// A container handed the arrangement it already has asks nothing. A patch
    /// on its way to a descendant applies every ancestor again, and a split
    /// view that laid out its panes on each one - every scroll report of a
    /// label reading the offset - held every scroll event of the Gallery
    /// ~110 ms.
    /// The room the host states around a floating panel is where macOS stands its sidebar from the window's edges.
    /// Design: docs/design/platforms/appkit/views.md#the-room-around-a-floating-panel
    @MainActor
    func testTheStatedPanelInsetIsWhereMacOSFloatsItsSidebar() throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
                              styleMask: [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        let split = AppKitSidebarView(frame: NSRect(x: 0, y: 0, width: 1000, height: 700))
        window.contentView = split
        split.setItems([AppKitLayoutChild(view: NSView()), AppKitLayoutChild(view: NSView())])
        split.layoutSubtreeIfNeeded()
        let sidebar = try XCTUnwrap(split.splitController.splitViewItems.first?.viewController.view)
        let placed = sidebar.convert(sidebar.bounds, to: nil)
        XCTAssertEqual(placed.minX, AppKitSidebarView.floatingInset, "from the window's leading edge")
        XCTAssertEqual(placed.minY, AppKitSidebarView.floatingInset, "from its bottom edge")
    }

    @MainActor
    func testAContainerHandedTheArrangementItHasAsksNothing() {
        func item(_ view: NSView) -> AppKitLayoutChild { AppKitLayoutChild(view: view) }
        let room = NSRect(x: 0, y: 0, width: 400, height: 300)
        var containers: [(name: String, view: NSView, arrange: () -> Void)] = []

        let stack = AppKitStackView(orientation: .vertical)
        let stacked = NSView()
        containers.append(("stack", stack, { stack.setItems([item(stacked)]) }))

        let grid = AppKitGridView()
        let cell = NSView()
        containers.append(("grid", grid, { grid.setItems([item(cell)]) }))

        let layers = AppKitZStackView()
        let placed = NSView()
        containers.append(("ZStack", layers, { layers.setItems([item(placed)]) }))

        let navigation = AppKitNavigationStackView()
        let page = NSView()
        containers.append(("navigation", navigation, { navigation.setItems([item(page)]) }))

        let holder = AppKitSingleChildView()
        let held = NSView()
        containers.append(("single child", holder, { holder.setItem(item(held)) }))

        let scroll = AppKitScrollView(frame: room)
        let scrolled = NSView()
        containers.append(("scroller", scroll, { scroll.setItems([item(scrolled)]) }))

        let split = AppKitSidebarView(frame: room)
        let sidebar = NSView()
        let detail = NSView()
        containers.append(("sidebar view", split, { split.setItems([item(sidebar), item(detail)]) }))

        let tabs = AppKitTabView(frame: room)
        let tab = NSView()
        containers.append(("tabbed view", tabs, {
            tabs.setItems(
                [AppKitTab(id: .named("one"), layout: item(tab), title: "One", image: nil)],
                requestedIndex: 0)
        }))

        for container in containers {
            container.view.frame = room
            container.arrange()
            container.view.layoutSubtreeIfNeeded()
            XCTAssertFalse(container.view.needsLayout, "the \(container.name) starts laid out")

            container.arrange()

            XCTAssertFalse(
                container.view.needsLayout,
                "the \(container.name) asks nothing of an arrangement it has")
        }
    }

    @MainActor
    /// A tab asking by another key loses the capsule and the ground its first key's style gave it: nothing of the
    /// capsule drawn before stays in the layer once the box paints only its color.
    /// Design: docs/design/platforms/appkit/views.md#a-box-that-stops-drawing
    func testALayoutChangingItsStyleKeyStandsInTheNewStyleAlone() throws {
        let selected = State(wrappedValue: true)
        // Keys of the test's own: a style filed under a library key stands over the library's, whose tab has a shape.
        let sheet = StyleSheet {
            Style<Stack>(.shownTab).background(.purple).shape(.capsule)
            Style<Stack>(.plainTab).background(.transparent)
        }
        let host = AppKitRuntime.running { StyledTab(sheet: sheet, selected: selected) }
        defer { host.finish() }
        host.runtime.pump.turn()
        let tab = try XCTUnwrap(host.nativeViews(AppKitStackView.self).last)
        tab.frame = NSRect(x: 0, y: 0, width: 80, height: 24)
        tab.display()
        XCTAssertTrue(tab.box.draws, "a capsule drawn")
        XCTAssertNotNil(tab.layer?.contents, "into the layer's own picture")

        selected.wrappedValue = false
        for _ in 0..<60 {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
            host.displayFrameForTesting()
            tab.displayIfNeeded()
        }
        XCTAssertFalse(tab.box.draws, "no capsule")
        XCTAssertEqual(tab.box.layerColor?.alpha ?? 0, 0, "no ground")
        XCTAssertNil(tab.layer?.contents, "and nothing left of the capsule drawn before")
    }

    func testAStackPlacesChildrenInStableSourceOrder() {
        let first = NSView()
        let second = NSView()
        let stack = AppKitStackView(orientation: .vertical)
        stack.frame = NSRect(x: 0, y: 0, width: 100, height: 80)
        stack.spacing = 5
        stack.setItems([
            AppKitLayoutChild(view: first, width: 30, height: 10),
            AppKitLayoutChild(view: second, width: 40, height: 20),
        ])

        stack.layout()

        XCTAssertEqual(stack.subviews.count, 2)
        XCTAssertTrue(stack.subviews[0] === first)
        XCTAssertTrue(stack.subviews[1] === second)
        XCTAssertEqual(first.frame, NSRect(x: 35, y: 0, width: 30, height: 10))
        XCTAssertEqual(second.frame, NSRect(x: 30, y: 15, width: 40, height: 20))
    }

    @MainActor
    func testAStackAppliesAChangedSourceOrderToNativeSubviews() {
        let first = NSView()
        let second = NSView()
        let stack = AppKitStackView(orientation: .vertical)

        stack.setItems([
            AppKitLayoutChild(view: first),
            AppKitLayoutChild(view: second),
        ])
        stack.setItems([
            AppKitLayoutChild(view: second),
            AppKitLayoutChild(view: first),
        ])

        XCTAssertTrue(stack.subviews[0] === second)
        XCTAssertTrue(stack.subviews[1] === first)
    }

    /// A stack's spacing that is no number places its children apart by none: AppKit stops the application over a
    /// frame at NaN.
    @MainActor
    func testAStacksSpacingOfNoNumberStandsItsChildrenOnScreen() throws {
        let host = AppKitRuntime.running {
            VStack {
                HStack {
                    Text("Left")
                    Text("Right")
                }
                .spacing(.nan)
                Text("Below")
            }
            .spacing(.nan)
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.layoutIfNeeded()

        let frames = host.nativeViews(AppKitTextView.self).map(\.frame)
        XCTAssertEqual(frames.count, 3)
        XCTAssertTrue(frames.allSatisfy { $0.minX.isFinite && $0.minY.isFinite }, "\(frames)")
    }

    @MainActor
    func testHStackGivesAPaddedTextItsCompleteNativeTextWidth() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [
            .text: .string("One"),
            .fontSize: .number(13),
            .padding: .numbers([14, 8, 14, 8]),
        ]
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.properties[StackContract.orientation.token] = Orientation.horizontal.memberValue
        stack.children = .arranged([label])
        host.applyForTesting(tree(stack))

        let nativeStack = try XCTUnwrap(
            host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        let nativeLabel = try XCTUnwrap(
            host.viewForTesting(id: .named("label")) as? AppKitTextView)
        nativeStack.frame = NSRect(origin: .zero, size: nativeStack.intrinsicContentSize)
        nativeStack.layoutSubtreeIfNeeded()

        XCTAssertGreaterThanOrEqual(
            nativeLabel.textFrame.width,
            nativeLabel.nativeTextSizeForTesting.width)
    }

    @MainActor
    func testAWidthConstrainedNestedStackKeepsWrappedTextInsideItsFrame() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [
            .text: .string(String(repeating: "A line that must wrap inside its card. ", count: 8)),
            .fontSize: .number(13),
        ]
        var innerStack = HostPatch(id: .named("inner"), type: .stack)
        innerStack.properties[.padding] = .numbers([16, 16, 16, 16])
        innerStack.children = .arranged([label])
        var frame = HostPatch(id: .named("frame"), type: .zStack)
        frame.children = .arranged([innerStack])
        var outerStack = HostPatch(id: .named("outer"), type: .stack)
        outerStack.children = .arranged([frame])
        var scroll = HostPatch(id: .named("scroll"), type: .scrollView)
        scroll.properties[.orientations] = .enumeration(Orientations.vertical.rawValue)
        scroll.children = .arranged([outerStack])
        host.applyForTesting(scroll)

        let nativeScroll = try XCTUnwrap(
            host.viewForTesting(id: .named("scroll")) as? AppKitScrollView)
        let nativeFrame = try XCTUnwrap(host.viewForTesting(id: .named("frame")))
        let nativeLabel = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        nativeScroll.frame = NSRect(x: 0, y: 0, width: 300, height: 120)
        nativeScroll.layoutSubtreeIfNeeded()

        let labelFrame = nativeFrame.convert(nativeLabel.bounds, from: nativeLabel)
        XCTAssertLessThanOrEqual(labelFrame.maxY, nativeFrame.bounds.maxY + 0.001)
    }

    @MainActor
    func testAHostDrivenChildHeightRefreshesItsAncestorLayoutItem() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        let attachment = HostStateAttachment(state: handMadeState(71), direction: .inOut, door: .animated, laneKind: .number)

        var frame = HostPatch(id: .named("frame"), type: .zStack)
        frame.properties[VisualElementContract.height.token] = .number(90)
        frame.driven = .replace([VisualElementContract.height.token: attachment])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([frame])
        host.applyForTesting(stack)

        let nativeStack = try XCTUnwrap(
            host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        let nativeFrame = try XCTUnwrap(host.viewForTesting(id: .named("frame")))
        nativeStack.frame = NSRect(x: 0, y: 0, width: 300, height: 300)
        nativeStack.layoutSubtreeIfNeeded()
        XCTAssertEqual(nativeFrame.frame.height, 90, accuracy: 0.001)

        let arrived = HostChannelLanes(
            value: [160],
            destination: [160],
            velocity: [0],
            law: .none,
            completion: nil,
            stopped: 0)
        host.applyStateForTesting(handMadeState(71), value: HostBoundary.value(of: arrived))
        nativeStack.layoutSubtreeIfNeeded()

        XCTAssertEqual(nativeFrame.frame.height, 160, accuracy: 0.001)
    }

    @MainActor
    func testACompleteChildReplacementRemovesTheOldNativeView() {
        let first = NSView()
        let second = NSView()
        let page = AppKitSingleChildView()

        page.setItem(AppKitLayoutChild(view: first))
        page.setItem(AppKitLayoutChild(view: second))

        XCTAssertNil(first.superview)
        XCTAssertTrue(second.superview === page)
        XCTAssertEqual(page.subviews.count, 1)
    }

    @MainActor
    func testANegativeSizeRequestMeansNoExplicitNativeExtent() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [
            .text: .string("Measured by AppKit"),
            VisualElementContract.width.token: .number(-1),
            VisualElementContract.height.token: .number(-1),
        ]
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([label])
        host.applyForTesting(tree(stack))

        let nativeStack = try XCTUnwrap(
            host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        let nativeLabel = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        nativeStack.frame = NSRect(x: 0, y: 0, width: 240, height: 80)
        nativeStack.layoutSubtreeIfNeeded()

        XCTAssertEqual(nativeLabel.frame.width, 240)
        XCTAssertGreaterThan(nativeLabel.frame.height, 0)
        XCTAssertFalse(nativeLabel.constraints.contains {
            ($0.firstAttribute == .width || $0.firstAttribute == .height)
                && $0.relation == .equal && $0.constant < 0
        })
    }

    @MainActor
    func testAnExplicitExtentIsClampedToItsAuthoredBounds() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [
            .text: .string("Bounded"),
            VisualElementContract.width.token: .number(200),
            VisualElementContract.minimumWidth.token: .number(100),
            VisualElementContract.maximumWidth.token: .number(120),
        ]
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([label])
        host.applyForTesting(tree(stack))

        let nativeStack = try XCTUnwrap(
            host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        let nativeLabel = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        nativeStack.frame = NSRect(x: 0, y: 0, width: 300, height: 80)
        nativeStack.layoutSubtreeIfNeeded()

        XCTAssertEqual(nativeLabel.frame.width, 120)
        XCTAssertTrue(nativeLabel.constraints.contains {
            $0.firstAttribute == .width && $0.relation == .equal && $0.constant == 120
        })
    }

    @MainActor
    func testAFillAlignmentStillRespectsAMaximumExtent() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [
            .text: .string("Maximum"),
            VisualElementContract.maximumWidth.token: .number(80),
        ]
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([label])
        host.applyForTesting(tree(stack))

        let nativeStack = try XCTUnwrap(
            host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        let nativeLabel = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        nativeStack.frame = NSRect(x: 0, y: 0, width: 300, height: 80)
        nativeStack.layoutSubtreeIfNeeded()

        XCTAssertEqual(nativeLabel.frame.width, 80)
    }

    /// An explicit size wins over a filling alignment in every StateUI
    /// layout: the child keeps its size and stands in the middle of its slot.
    @MainActor
    func testAnExplicitSizeWinsOverFillAndStandsInTheMiddleOfItsSlot() throws {
        let expected: [(NodeType, Orientation?, NSPoint)] = [
            (.stack, .vertical, NSPoint(x: 128, y: 0)),
            (.stack, .horizontal, NSPoint(x: 0, y: 40)),
            (.zStack, nil, NSPoint(x: 128, y: 40)),
            (.grid, nil, NSPoint(x: 128, y: 40)),
            (.scrollView, nil, NSPoint(x: 128, y: 40)),
        ]

        for (container, orientation, origin) in expected {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            var box = HostPatch(id: .named("box"), type: .rectangle)
            box.properties = [VisualElementContract.width.token: .number(44), VisualElementContract.height.token: .number(20)]
            var layout = HostPatch(id: .named("layout"), type: container)
            if let orientation { layout.properties[StackContract.orientation.token] = orientation.memberValue }
            layout.children = .arranged([box])
            host.applyForTesting(tree(layout))

            let nativeLayout = try XCTUnwrap(host.viewForTesting(id: .named("layout")))
            let nativeBox = try XCTUnwrap(host.viewForTesting(id: .named("box")))
            nativeLayout.frame = NSRect(x: 0, y: 0, width: 300, height: 100)
            nativeLayout.layoutSubtreeIfNeeded()

            XCTAssertEqual(nativeBox.frame.size, NSSize(width: 44, height: 20), container.name)
            XCTAssertEqual(nativeBox.frame.origin, origin, container.name)
        }
    }

    @MainActor
    func testAMinimumExtentRaisesTheNativeMeasuredSize() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [
            .text: .string("Minimum"),
            VisualElementContract.minimumHeight.token: .number(44),
        ]
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([label])
        host.applyForTesting(tree(stack))

        let nativeStack = try XCTUnwrap(
            host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        let nativeLabel = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        nativeStack.frame = NSRect(x: 0, y: 0, width: 200, height: 80)
        nativeStack.layoutSubtreeIfNeeded()

        XCTAssertEqual(nativeLabel.frame.height, 44)
        XCTAssertTrue(nativeLabel.constraints.contains {
            $0.firstAttribute == .height && $0.relation == .greaterThanOrEqual
                && $0.constant == 44
        })
    }

    /// A child written invisible is hidden and takes no room: what follows it
    /// in a stack stands where it would have stood.
    @MainActor
    func testAnInvisibleChildIsHiddenAndTakesNoRoom() throws {
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([
            box("first", [VisualElementContract.height.token: .number(10)]),
            box("hidden", [VisualElementContract.height.token: .number(10), .isVisible: .bool(false)]),
            box("last", [VisualElementContract.height.token: .number(10), .isVisible: .bool(true)]),
        ])
        let host = arranged(stack, in: NSSize(width: 100, height: 100))
        defer { host.finish() }

        let nativeStack = try XCTUnwrap(host.viewForTesting(id: .named("stack")))
        XCTAssertEqual(host.viewForTesting(id: .named("hidden"))?.isHidden, true)
        XCTAssertEqual(host.viewForTesting(id: .named("last"))?.frame.minY, 10)
        XCTAssertEqual(nativeStack.intrinsicContentSize.height, 20)
    }

    /// A stack stands each child inside the stack's padding, by the child's
    /// margin and its alignment across the stack, with the stack's spacing
    /// between the children.
    @MainActor
    func testAStackPlacesChildrenByMarginAlignmentPaddingAndSpacing() throws {
        func sized(_ width: Double, _ properties: [PropertyKey: MemberValue]) -> [PropertyKey: MemberValue] {
            properties.merging([VisualElementContract.width.token: .number(width), VisualElementContract.height.token: .number(10)]) { $1 }
        }
        var column = HostPatch(id: .named("column"), type: .stack)
        column.properties = [.padding: .numbers([10, 8, 12, 6]), StackElementContract.spacing.token: .number(4)]
        column.children = .arranged([
            box("start", sized(30, [
                .margin: .numbers([5, 2, 0, 3]),
                .horizontalAlignment: .enumeration(Alignment.start.rawValue),
            ])),
            box("end", sized(30, [.horizontalAlignment: .enumeration(Alignment.end.rawValue)])),
            box("center", sized(30, [.horizontalAlignment: .enumeration(Alignment.center.rawValue)])),
        ])
        var row = HostPatch(id: .named("row"), type: .stack)
        row.properties[StackContract.orientation.token] = Orientation.horizontal.memberValue
        row.properties[.padding] = .numbers([6, 4, 6, 4])
        row.children = .arranged([
            box("bottom", sized(10, [
                .margin: .numbers([3, 0, 0, 0]),
                .verticalAlignment: .enumeration(Alignment.end.rawValue),
            ])),
            box("middle", sized(10, [.verticalAlignment: .enumeration(Alignment.center.rawValue)])),
        ])
        let columnHost = arranged(column, in: NSSize(width: 200, height: 200))
        defer { columnHost.finish() }
        let rowHost = arranged(row, in: NSSize(width: 200, height: 100))
        defer { rowHost.finish() }

        XCTAssertEqual(
            columnHost.viewForTesting(id: .named("start"))?.frame,
            NSRect(x: 15, y: 10, width: 30, height: 10))
        XCTAssertEqual(
            columnHost.viewForTesting(id: .named("end"))?.frame,
            NSRect(x: 158, y: 27, width: 30, height: 10))
        XCTAssertEqual(
            columnHost.viewForTesting(id: .named("center"))?.frame,
            NSRect(x: 84, y: 41, width: 30, height: 10))
        XCTAssertEqual(
            rowHost.viewForTesting(id: .named("bottom"))?.frame,
            NSRect(x: 9, y: 86, width: 10, height: 10))
        XCTAssertEqual(
            rowHost.viewForTesting(id: .named("middle"))?.frame,
            NSRect(x: 19, y: 45, width: 10, height: 10))
    }

    /// A ZStack's subviews stand in its children's drawing order - by `zIndex`, ties as written - restacked by a
    /// described `zIndex` and by a bound one in the frame.
    @MainActor
    func testAZStacksSubviewsFollowTheDrawingOrder() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        let attachment = HostStateAttachment(state: handMadeState(72), direction: .inOut, door: .animated, laneKind: .number)
        func layers(front: String) -> HostPatch {
            var layers = HostPatch(id: .named("layers"), type: .zStack)
            layers.children = .arranged(["red", "blue", "bound"].map { id in
                var layer = box(id, [VisualElementContract.width.token: .number(20), VisualElementContract.height.token: .number(20)])
                layer.properties[.zIndex] = .number(id == front ? 1 : 0)
                if id == "bound" { layer.driven = .replace([.zIndex: attachment]) }
                return layer
            })
            return layers
        }
        func drawn() throws -> [String] {
            let views = ["red", "blue", "bound"].map { host.viewForTesting(id: .named($0)) }
            return try XCTUnwrap(host.viewForTesting(id: .named("layers"))).subviews.map { subview in
                ["red", "blue", "bound"][views.firstIndex { $0 === subview } ?? 0]
            }
        }

        host.applyForTesting(tree(layers(front: "red")))
        XCTAssertEqual(try drawn(), ["blue", "bound", "red"])

        host.applyForTesting(changedTree(layers(front: "blue")))
        XCTAssertEqual(try drawn(), ["red", "bound", "blue"])

        let raised = HostChannelLanes(value: [5], destination: [5], velocity: [0], law: .none, completion: nil, stopped: 0)
        host.applyStateForTesting(handMadeState(72), value: HostBoundary.value(of: raised))
        XCTAssertEqual(try drawn(), ["red", "blue", "bound"])
    }

    /// A run turning its drawing order moves its children into place and takes none out of the ZStack: a child taken
    /// out and put back leaves the window, and a gesture under way on it - a drag of the scroller over a layout
    /// engine's cards - is cancelled.
    @MainActor
    func testARunTurningItsOrderTakesNoChildOut() {
        final class Watched: NSView {
            var moves = 0
            override func viewDidMoveToSuperview() {
                super.viewDidMoveToSuperview()
                moves += 1
            }
        }
        func placements(_ ranks: [Int]) -> HostPlacements {
            HostPlacements(places: ranks.map { rank in
                HostPlacement(
                    bounds: Rect(x: 0, y: 0, width: 10, height: 10), translationX: 0, translationY: 0, rotation: 0,
                    scaleX: 1, scaleY: 1, opacity: 1, zIndex: rank, shade: 0)
            }, direction: .leftToRight)
        }
        let layers = AppKitZStackView()
        layers.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        let children = [Watched(), Watched(), Watched()]
        layers.setItems(children.map { AppKitLayoutChild(view: $0) })
        layers.placements = placements([0, 1, 2])
        layers.layout()
        let standing = children.map(\.moves)

        layers.placements = placements([2, 1, 0])
        layers.layout()

        XCTAssertEqual(layers.subviews, [children[2], children[1], children[0]], "drawn in the run's new order")
        XCTAssertEqual(children.map(\.moves), standing, "and none taken out to get there")
    }

    /// A blur behind a motion layout's children stays under them through a run turning their order.
    @MainActor
    func testARunKeepsTheBlurBehindItsChildren() {
        func placements(_ ranks: [Int]) -> HostPlacements {
            HostPlacements(places: ranks.map { rank in
                HostPlacement(
                    bounds: Rect(x: 0, y: 0, width: 10, height: 10), translationX: 0, translationY: 0, rotation: 0,
                    scaleX: 1, scaleY: 1, opacity: 1, zIndex: rank, shade: 0)
            }, direction: .leftToRight)
        }
        let layers = AppKitZStackView()
        layers.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        let children = [NSView(), NSView()]
        layers.setItems(children.map { AppKitLayoutChild(view: $0) })
        layers.box.apply(
            background: Material.blur(.thick).memberValue.resolvingTheme(), stroke: nil, lineWidth: nil,
            shape: nil, clips: false, to: layers)
        let blur = layers.box.surface

        layers.placements = placements([1, 0])
        layers.layout()

        XCTAssertNotNil(blur)
        XCTAssertEqual(layers.subviews.first, blur, "the blur stays behind the children")
        XCTAssertEqual(Array(layers.subviews.dropFirst()), [children[1], children[0]], "drawn in the run's order")
    }

    /// A row whose direction is right to left fills from the right, its padding swapped; the direction is its
    /// parent's, and the parent turning lays the row out again.
    @MainActor
    func testARowRightToLeftFillsFromTheRightAndFollowsItsParentsTurn() throws {
        func outer(_ direction: LayoutDirection, arranging: Bool) -> HostPatch {
            var outer = HostPatch(id: .named("outer"), type: .stack)
            outer.properties = [.layoutDirection: .enumeration(direction.rawValue)]
            guard arranging else { return outer }
            var row = HostPatch(id: .named("row"), type: .stack)
            row.properties = [.padding: .numbers([6, 0, 2, 0]), StackElementContract.spacing.token: .number(4)]
            row.properties[StackContract.orientation.token] = Orientation.horizontal.memberValue
            row.children = .arranged([
                box("first", [VisualElementContract.width.token: .number(30), VisualElementContract.height.token: .number(10)]),
                box("second", [VisualElementContract.width.token: .number(10), VisualElementContract.height.token: .number(10)]),
            ])
            outer.children = .arranged([row])
            return outer
        }
        let host = arranged(outer(.rightToLeft, arranging: true), in: NSSize(width: 200, height: 100))
        defer { host.finish() }

        XCTAssertEqual(host.viewForTesting(id: .named("first"))?.frame.minX, 164)
        XCTAssertEqual(host.viewForTesting(id: .named("second"))?.frame.minX, 150)

        host.applyForTesting(changedTree(outer(.leftToRight, arranging: false)))
        host.viewForTesting(id: .named("outer"))?.layoutSubtreeIfNeeded()

        XCTAssertEqual(host.viewForTesting(id: .named("first"))?.frame.minX, 6)
        XCTAssertEqual(host.viewForTesting(id: .named("second"))?.frame.minX, 40)
    }

    /// A child's minimum raises it where it would be smaller, and its maximum
    /// stops it where it would fill.
    @MainActor
    func testAMinimumRaisesAndAMaximumStopsAStacksChild() throws {
        var column = HostPatch(id: .named("column"), type: .stack)
        column.children = .arranged([
            box("raised", [
                VisualElementContract.height.token: .number(10),
                .horizontalAlignment: .enumeration(Alignment.start.rawValue),
                VisualElementContract.minimumWidth.token: .number(50),
            ]),
            box("stopped", [VisualElementContract.height.token: .number(10), VisualElementContract.maximumWidth.token: .number(60)]),
        ])
        var row = HostPatch(id: .named("row"), type: .stack)
        row.properties[StackContract.orientation.token] = Orientation.horizontal.memberValue
        row.children = .arranged([
            box("tall", [
                VisualElementContract.width.token: .number(10),
                .verticalAlignment: .enumeration(Alignment.start.rawValue),
                VisualElementContract.minimumHeight.token: .number(40),
            ]),
            box("short", [VisualElementContract.width.token: .number(10), VisualElementContract.maximumHeight.token: .number(30)]),
        ])
        let columnHost = arranged(column, in: NSSize(width: 200, height: 200))
        defer { columnHost.finish() }
        let rowHost = arranged(row, in: NSSize(width: 200, height: 100))
        defer { rowHost.finish() }

        XCTAssertEqual(
            columnHost.viewForTesting(id: .named("raised"))?.frame,
            NSRect(x: 0, y: 0, width: 50, height: 10))
        XCTAssertEqual(
            columnHost.viewForTesting(id: .named("stopped"))?.frame,
            NSRect(x: 70, y: 10, width: 60, height: 10))
        XCTAssertEqual(
            rowHost.viewForTesting(id: .named("tall"))?.frame,
            NSRect(x: 0, y: 0, width: 10, height: 40))
        XCTAssertEqual(
            rowHost.viewForTesting(id: .named("short"))?.frame,
            NSRect(x: 10, y: 35, width: 10, height: 30))
    }

    /// A grid gives its fixed tracks their size and shares what remains among
    /// its proportional ones, keeps its spacing between the tracks and its
    /// padding around them, and stands each child in the cells its row, its
    /// column and its spans name.
    @MainActor
    func testAGridStandsEachChildInTheCellsItNames() throws {
        func track(_ kind: Int32, _ value: Double) -> MemberValue {
            .values([.enumeration(kind), .number(value)])
        }
        func cell(_ id: String, row: Int, column: Int, rowSpan: Int = 1, columnSpan: Int = 1) -> HostPatch {
            box(id, [
                .gridRow: .number(Double(row)),
                .gridColumn: .number(Double(column)),
                .gridRowSpan: .number(Double(rowSpan)),
                .gridColumnSpan: .number(Double(columnSpan)),
            ])
        }
        var grid = HostPatch(id: .named("grid"), type: .grid)
        grid.properties = [
            .rows: .values([track(0, 30), track(1, 1)]),
            .columns: .values([track(0, 50), track(1, 1)]),
            GridContract.rowSpacing.token: .number(5),
            .columnSpacing: .number(10),
            .padding: .numbers([4, 4, 4, 4]),
        ]
        grid.children = .arranged([
            cell("corner", row: 0, column: 0),
            cell("beside", row: 0, column: 1),
            cell("across", row: 1, column: 0, columnSpan: 2),
            cell("down", row: 0, column: 0, rowSpan: 2),
        ])
        let host = arranged(grid, in: NSSize(width: 200, height: 100))
        defer { host.finish() }

        XCTAssertEqual(
            host.viewForTesting(id: .named("corner"))?.frame,
            NSRect(x: 4, y: 4, width: 50, height: 30))
        XCTAssertEqual(
            host.viewForTesting(id: .named("beside"))?.frame,
            NSRect(x: 64, y: 4, width: 132, height: 30))
        XCTAssertEqual(
            host.viewForTesting(id: .named("across"))?.frame,
            NSRect(x: 4, y: 39, width: 192, height: 57))
        XCTAssertEqual(
            host.viewForTesting(id: .named("down"))?.frame,
            NSRect(x: 4, y: 4, width: 50, height: 92))
    }

    /// A ZStack stands a child in the area it names, in points or in fractions
    /// of the stack's room.
    @MainActor
    func testAZStackStandsChildrenInTheirAreas() throws {
        var layout = HostPatch(id: .named("layout"), type: .zStack)
        layout.children = .arranged([
            box("fixed", [.area: Area.absolute(Rect(x: 10, y: 20, width: 30, height: 40)).memberValue]),
            box("proportional", [.area: Area.proportional(Rect(x: 0.375, y: 0.5, width: 0.25, height: 0.5)).memberValue]),
        ])
        let host = arranged(layout, in: NSSize(width: 200, height: 100))
        defer { host.finish() }

        XCTAssertEqual(
            host.viewForTesting(id: .named("fixed"))?.frame,
            NSRect(x: 10, y: 20, width: 30, height: 40))
        XCTAssertEqual(
            host.viewForTesting(id: .named("proportional"))?.frame,
            NSRect(x: 75, y: 50, width: 50, height: 50))
    }

    /// A ZStack's padding narrows the room its children stand in: the whole room, and an area counted from
    /// inside it.
    @MainActor
    func testAZStacksPaddingNarrowsItsRoom() throws {
        var layout = HostPatch(id: .named("layout"), type: .zStack)
        layout.properties = [.padding: .numbers([10, 5, 20, 15])]
        layout.children = .arranged([
            box("whole", [:]),
            box("fixed", [.area: Area.absolute(Rect(x: 10, y: 20, width: 30, height: 40)).memberValue]),
        ])
        let host = arranged(layout, in: NSSize(width: 200, height: 100))
        defer { host.finish() }

        XCTAssertEqual(
            host.viewForTesting(id: .named("whole"))?.frame,
            NSRect(x: 10, y: 5, width: 170, height: 80))
        XCTAssertEqual(
            host.viewForTesting(id: .named("fixed"))?.frame,
            NSRect(x: 20, y: 25, width: 30, height: 40))
    }

    /// A layout paints its own box: a plain color is its layer's, with nothing drawn, and a gradient is drawn
    /// across it from its first stop to its last.
    @MainActor
    func testALayoutPaintsItsColorAndGradientBackgrounds() throws {
        let host = AppKitRuntime.running {
            VStack {
                ZStack().background(.red)
                ZStack().background(.linearGradient(
                    [GradientStop(.red, 0), GradientStop(.blue, 1)],
                    from: Point(x: 0, y: 0),
                    to: Point(x: 1, y: 0)))
            }
        }
        defer { host.finish() }
        let boxes = host.nativeViews(AppKitZStackView.self)
        XCTAssertEqual(boxes.count, 2)
        guard boxes.count == 2 else { return }
        for box in boxes { box.frame = NSRect(x: 0, y: 0, width: 40, height: 20) }

        XCTAssertFalse(boxes[0].box.draws, "a plain color is drawn by no one")
        let red = try XCTUnwrap(boxes[0].layer?.backgroundColor.flatMap(NSColor.init(cgColor:)))
        XCTAssertGreaterThan(red.redComponent, 0.9)
        XCTAssertLessThan(red.blueComponent, 0.1)

        XCTAssertTrue(boxes[1].box.draws)
        let gradient = try bitmap(of: boxes[1])
        let start = try XCTUnwrap(gradient.colorAt(x: 2, y: 10))
        let end = try XCTUnwrap(gradient.colorAt(x: 37, y: 10))
        XCTAssertGreaterThan(start.redComponent, start.blueComponent)
        XCTAssertGreaterThan(end.blueComponent, end.redComponent)
    }

    /// A layout that clips cuts what it holds to its shape - a picture in a rounded card has rounded corners, one in
    /// an ellipse is cut by its outline - and one that does not leaves it whole, its shape drawn all the same.
    @MainActor
    func testALayoutThatClipsCutsWhatItHoldsToItsShape() throws {
        let host = AppKitRuntime.running {
            VStack {
                ZStack {
                    Rectangle()
                        .fill(Color(hex: 0xFF0000))
                }.shape(.roundedRectangle(16)).clipsContent(true)
                    .width(100).height(100)
                ZStack {
                    Rectangle()
                        .fill(Color(hex: 0xFF0000))
                }
                    .shape(.ellipse).clipsContent(true).width(100).height(60)
                ZStack {
                    Rectangle()
                        .fill(Color(hex: 0xFF0000))
                }.clipsContent(true).width(100).height(40)
                ZStack {
                    Rectangle()
                        .fill(Color(hex: 0xFF0000))
                }.shape(.roundedRectangle(16)).width(100).height(40)
            }
        }
        defer { host.finish() }
        let boxes = host.nativeViews(AppKitZStackView.self)
        XCTAssertEqual(boxes.count, 4)
        guard boxes.count == 4 else { return }
        boxes.first?.window?.contentView?.layoutSubtreeIfNeeded()

        let rounded = try XCTUnwrap(boxes[0].layer, "the layout clips on a layer of its own")
        XCTAssertTrue(rounded.masksToBounds, "what the layout holds is clipped")
        XCTAssertEqual(rounded.cornerRadius, 16)

        let ellipse = try XCTUnwrap(boxes[1].layer)
        let outline = try XCTUnwrap(ellipse.mask as? CAShapeLayer, "an ellipse cuts by its outline")
        XCTAssertEqual(outline.path?.boundingBox, CGRect(x: 0, y: 0, width: 100, height: 60))

        let plain = try XCTUnwrap(boxes[2].layer)
        XCTAssertTrue(plain.masksToBounds, "a rectangle clips to its bounds")
        XCTAssertEqual(plain.cornerRadius, 0)

        let whole = try XCTUnwrap(boxes[3].layer)
        XCTAssertFalse(whole.masksToBounds, "a layout that does not clip cuts nothing")
        XCTAssertTrue(boxes[3].box.draws, "its rounded shape is drawn all the same")
    }

    /// A scroller paints its background and outlines itself in its stroke's color on its shape, cutting what it
    /// shows to that shape - and keeps all of it through AppKit's own repaint of a scroller's layer.
    @MainActor
    func testAScrollerOutlinesItselfAndCutsWhatItShowsToItsShape() throws {
        let host = AppKitRuntime.running {
            VStack {
                ScrollView { Text("code") }
                    .orientations(.horizontal)
                    .background(Color(hex: 0x00FF00))
                    .stroke(Color(hex: 0xFF0000))
                    .lineWidth(2)
                    .shape(.roundedRectangle(12))
                    .height(60)
            }
        }
        defer { host.finish() }
        let scroll = try XCTUnwrap(host.nativeViews(AppKitScrollView.self).first)
        scroll.window?.contentView?.layoutSubtreeIfNeeded()
        // AppKit repaints a scroller's layer as it displays it; the box must come through that.
        scroll.needsDisplay = true
        scroll.displayIfNeeded()
        CATransaction.flush()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))

        let layer = try XCTUnwrap(scroll.layer)
        XCTAssertTrue(layer.masksToBounds)
        XCTAssertEqual(layer.cornerRadius, 12)
        XCTAssertEqual(layer.borderWidth, 2)
        let outline = try XCTUnwrap(layer.borderColor.flatMap(NSColor.init(cgColor:)))
        XCTAssertGreaterThan(outline.redComponent, 0.9)
        let ground = try XCTUnwrap(layer.backgroundColor.flatMap(NSColor.init(cgColor:)))
        XCTAssertGreaterThan(ground.greenComponent, 0.9)
    }

    /// A layout keeps its padding between its outline and what it holds, and strokes its outline in its stroke's
    /// color, as wide as its stroke width.
    @MainActor
    func testALayoutPadsWhatItHoldsAndStrokesItsOutline() throws {
        var layout = HostPatch(id: .named("layout"), type: .zStack)
        layout.properties = [
            .padding: .numbers([4, 6, 8, 10]),
            .background: .color(red: 0, green: 0, blue: 255, alpha: 255),
            BorderElementContract.stroke.token: Brush.solidColor(Color(hex: 0xFF0000)).memberValue,
            BorderElementContract.lineWidth.token: .number(6),
        ]
        layout.children = .arranged([box("inside", [:])])
        let host = arranged(layout, in: NSSize(width: 100, height: 60))
        defer { host.finish() }

        XCTAssertEqual(
            host.viewForTesting(id: .named("inside"))?.frame,
            NSRect(x: 4, y: 6, width: 88, height: 44))

        let drawn = try bitmap(of: try XCTUnwrap(host.viewForTesting(id: .named("layout"))))
        let outline = try XCTUnwrap(drawn.colorAt(x: 2, y: 30))
        let within = try XCTUnwrap(drawn.colorAt(x: 10, y: 30))
        XCTAssertGreaterThan(outline.redComponent, 0.9, "the stroke's color at the edge")
        XCTAssertLessThan(outline.blueComponent, 0.1)
        XCTAssertGreaterThan(within.blueComponent, 0.9, "the background beyond the stroke's width")
        XCTAssertLessThan(within.redComponent, 0.1)
    }

    /// A scroller keeps its padding around what it holds.
    @MainActor
    func testAScrollViewKeepsItsPaddingAroundWhatItHolds() throws {
        var scroll = HostPatch(id: .named("scroll"), type: .scrollView)
        scroll.properties = [
            .orientations: .enumeration(Orientations.horizontal.rawValue),
            .padding: .numbers([5, 3, 11, 7]),
        ]
        scroll.children = .arranged([box("wide", [VisualElementContract.width.token: .number(500), VisualElementContract.height.token: .number(36)])])
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        host.applyForTesting(tree(scroll))

        let nativeScroll = try XCTUnwrap(host.viewForTesting(id: .named("scroll")))
        XCTAssertEqual(nativeScroll.intrinsicContentSize, NSSize(width: 516, height: 46))
    }

    // MARK: - Helpers

    private func box(_ id: String, _ properties: [PropertyKey: MemberValue]) -> HostPatch {
        var box = HostPatch(id: .named(id), type: .rectangle)
        box.properties = properties
        return box
    }

    /// A runtime showing `layout` arranged in a room of `size`.
    @MainActor
    private func arranged(_ layout: HostPatch, in size: NSSize) -> AppKitRuntime {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        host.applyForTesting(tree(layout))
        if let native = host.viewForTesting(id: layout.id) {
            native.frame = NSRect(origin: .zero, size: size)
            native.layoutSubtreeIfNeeded()
        }
        return host
    }
}

#endif

/// A tab asking by the shown tab's key or the plain one, under the application's styles.
private struct StyledTab: View {
    @Environment(\.application) private var application
    let sheet: StyleSheet
    let selected: State<Bool>

    var body: some View {
        HStack { Text("Tab") }
            .style(selected.wrappedValue ? .shownTab : .plainTab)
            .id("tab")
            .onCreated { application.styles = sheet }
    }
}

private extension StyleKey where Target == Stack {
    /// The shown tab's look in these tests.
    static var shownTab: Self { Self("ShownTab") }

    /// A plain tab's look in these tests.
    static var plainTab: Self { Self("PlainTab") }
}
