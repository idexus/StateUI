// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

/// A split button whose enablement a test turns.
private struct SplitPage: View {
    let enabled: State<Bool>

    var body: some View {
        Button("Save") {}.menu { Button("Save as") {} }.isEnabled(enabled.projectedValue)
    }
}

@MainActor
final class AppKitButtonViewTests: XCTestCase {
    /// A caption the tree wraps stands as many lines tall as its words take at a narrower width, a width stated on
    /// the button notwithstanding; a caption on one line keeps the push button's height.
    /// Design: docs/design/platforms/appkit/views.md#a-buttons-wrapped-caption
    @MainActor
    func testAWrappedCaptionStandsAsTallAsItsLines() {
        func button(wraps: Bool) -> AppKitButtonView {
            let button = AppKitButtonView(frame: NSRect(x: 0, y: 0, width: 100, height: 24))
            button.apply(
                text: "Words enough to break across more than one line", image: nil, imagePosition: .noImage,
                imageScaling: .scaleNone, font: .systemFont(ofSize: 13), textColor: .controlTextColor, letterSpacing: 0,
                backgroundColor: nil, strokeColor: nil, lineWidth: 0, shape: .rectangle,
                lineBreakMode: wraps ? .byWordWrapping : .byClipping, wraps: wraps, enabled: true)
            button.widthAnchor.constraint(equalToConstant: 100).isActive = true
            return button
        }
        let one = button(wraps: false).fittingContentSize(width: 100)
        let wrapped = button(wraps: true).fittingContentSize(width: 100)

        XCTAssertEqual(wrapped.width, 100)
        XCTAssertGreaterThan(wrapped.height, one.height * 2, "the wrapped caption over its lines")
    }

    /// A disabled split button opens no menu, its arrow part neither - pressed where AppKit's own hit test finds
    /// it, or by a screen reader - and opens it again once enabled.
    @MainActor
    func testADisabledSplitButtonsArrowOpensNoMenu() throws {
        var opened = 0
        let showing = AppKitButtonView.showsMenu
        AppKitButtonView.showsMenu = { _, _, _ in opened += 1 }
        defer { AppKitButtonView.showsMenu = showing }
        let enabled = State(wrappedValue: false)
        let host = autoreleasepool { AppKitRuntime.running { SplitPage(enabled: enabled) } }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        button.window?.contentView?.layoutSubtreeIfNeeded()
        func pressArrow() throws {
            let point = NSPoint(x: button.bounds.maxX - 6, y: button.bounds.midY)
            let hit = try XCTUnwrap(button.hitTest(button.convert(point, to: button.superview)))
            let down = try XCTUnwrap(NSEvent.mouseEvent(
                with: .leftMouseDown, location: button.convert(point, to: nil), modifierFlags: [], timestamp: 0,
                windowNumber: button.window?.windowNumber ?? 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            hit.mouseDown(with: down)
            _ = hit.accessibilityPerformPress()
        }

        try pressArrow()
        XCTAssertEqual(opened, 0, "disabled, its arrow opens nothing")
        enabled.wrappedValue = true
        host.runtime.pump.turn()
        try pressArrow()
        XCTAssertGreaterThan(opened, 0, "enabled, its arrow opens its menu")
    }

    @MainActor
    func testTextAndImageUseOneNativeButtonSurface() {
        let button = AppKitButtonView(frame: NSRect(x: 0, y: 0, width: 120, height: 32))
        let image = NSImage(size: NSSize(width: 12, height: 12))

        button.apply(
            text: "Save",
            image: image,
            imagePosition: .imageTrailing,
            imageScaling: .scaleProportionallyUpOrDown,
            font: .systemFont(ofSize: 15),
            textColor: .systemPurple,
            letterSpacing: 2,
            backgroundColor: .systemYellow,
            strokeColor: .systemBlue,
            lineWidth: 2,
            shape: .roundedRectangle(6),
            lineBreakMode: .byTruncatingTail, wraps: false,
            enabled: false)

        XCTAssertEqual(button.title, "Save")
        XCTAssertTrue(button.image === image)
        XCTAssertEqual(button.imagePosition, .imageTrailing)
        XCTAssertEqual(button.imageScaling, .scaleProportionallyUpOrDown)
        XCTAssertEqual(button.font?.pointSize, 15)
        XCTAssertEqual(button.attributedTitle.attribute(.kern, at: 0, effectiveRange: nil) as? Double, 2)
        XCTAssertFalse(button.isEnabled)
        XCTAssertEqual(button.layer?.cornerRadius, 6)
        XCTAssertEqual(button.layer?.borderWidth, 2)
    }

    /// A button wider than its words keeps its icon beside them, the two in the middle together - not the icon at
    /// the button's edge and the words alone in the middle.
    @MainActor
    func testAWideButtonsIconStandsBesideItsWords() throws {
        for position in [NSControl.ImagePosition.imageLeading, .imageTrailing] {
            let button = AppKitButtonView(frame: NSRect(x: 0, y: 0, width: 300, height: 32))
            button.apply(
                text: "Log out", image: NSImage(size: NSSize(width: 16, height: 16)), imagePosition: position,
                imageScaling: .scaleProportionallyDown, font: .systemFont(ofSize: 13), textColor: .labelColor,
                letterSpacing: 0, backgroundColor: nil, strokeColor: nil, lineWidth: 0, shape: .rectangle,
                lineBreakMode: .byTruncatingTail, wraps: false, enabled: true)
            let cell = try XCTUnwrap(button.cell as? NSButtonCell)
            let image = cell.imageRect(forBounds: button.bounds)
            let words = cell.titleRect(forBounds: button.bounds)
            let gap = position == .imageLeading ? words.minX - image.maxX : image.minX - words.maxX

            XCTAssertLessThan(gap, 12, "\(position.rawValue): the icon \(image) apart from its words \(words)")
        }
    }

    @MainActor
    func testImageOnlyButtonHasNoInventedCaption() {
        let button = AppKitButtonView()
        button.apply(
            text: "",
            image: NSImage(size: NSSize(width: 16, height: 16)),
            imagePosition: .imageOnly,
            imageScaling: .scaleNone,
            font: .systemFont(ofSize: 13),
            textColor: .controlTextColor,
            letterSpacing: 0,
            backgroundColor: nil,
            strokeColor: nil,
            lineWidth: 1,
            shape: .rectangle,
            lineBreakMode: .byClipping, wraps: false,
            enabled: true)

        XCTAssertEqual(button.title, "")
        XCTAssertEqual(button.imagePosition, .imageOnly)
        XCTAssertTrue(button.isEnabled)
    }

    @MainActor
    func testPointerPhasesAndClickAreReportedExactlyOnce() {
        let button = AppKitButtonView()
        var events: [String] = []
        button.onPressed = { events.append("pressed") }
        button.onClicked = { events.append("clicked") }
        button.onReleased = { events.append("released") }

        button.clickForTesting()

        XCTAssertEqual(events, ["pressed", "clicked", "released"])
    }

    /// A disabled button hears no press: a real mouse-down reaches AppKit's own check, which lets nothing through.
    @MainActor
    func testADisabledButtonHearsNoPress() throws {
        let button = AppKitButtonView()
        button.isEnabled = false
        var events: [String] = []
        button.onPressed = { events.append("pressed") }
        button.onReleased = { events.append("released") }
        let down = try XCTUnwrap(NSEvent.mouseEvent(
            with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1))

        button.mouseDown(with: down)

        XCTAssertEqual(events, [])
    }

    /// A button's own fill keeps nine tenths of its opacity under the pointer, and all of it once the pointer leaves.
    @MainActor
    func testAButtonsOwnFillFadesUnderThePointer() throws {
        let button = AppKitButtonView()
        button.apply(
            text: "Save", image: nil, imagePosition: .noImage, imageScaling: .scaleNone,
            font: .systemFont(ofSize: 13), textColor: .labelColor, letterSpacing: 0, backgroundColor: .systemBlue,
            strokeColor: nil,
            lineWidth: 0, shape: .rectangle, lineBreakMode: .byTruncatingTail, wraps: false, enabled: true)
        let alpha = { Double(button.layer?.backgroundColor?.alpha ?? 0) }
        let crossing = { (type: NSEvent.EventType) in
            try XCTUnwrap(NSEvent.enterExitEvent(
                with: type, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
                eventNumber: 0, trackingNumber: 0, userData: nil))
        }

        button.mouseEntered(with: try crossing(.mouseEntered))
        XCTAssertEqual(alpha(), PressedFillArithmetic.underPointer, accuracy: 0.001)

        button.mouseExited(with: try crossing(.mouseExited))
        XCTAssertEqual(alpha(), 1, accuracy: 0.001)
    }

    /// The side of its caption an icon stands on reaches the native button.
    /// Leading and trailing are AppKit's own sides of a line, which follow
    /// the layout direction.
    @MainActor
    func testAButtonsIconSideComesThroughTheHost() throws {
        let host = AppKitRuntime.running {
            VStack {
                Button("Leading").icon("save.png").iconSide(.start)
                Button("Top").icon("save.png").iconSide(.top)
                Button("Trailing").icon("save.png").iconSide(.end)
                Button("Bottom").icon("save.png").iconSide(.bottom)
            }
        }
        defer { host.finish() }
        let buttons = host.nativeViews(AppKitButtonView.self)

        XCTAssertEqual(
            buttons.map { $0.imagePosition },
            [.imageLeading, .imageAbove, .imageTrailing, .imageBelow])
    }

    /// A button's padding keeps what it shows clear of its edges: a picture alone in a stated size fits the room
    /// inside the padding, not the whole button.
    @MainActor
    func testAButtonsPaddingKeepsItsPictureClearOfItsEdges() throws {
        Renderer.shared.setApplication(OneWindowApplication(page: {
            VStack {
                Button().icon("test_wide.svg").contentMode(.fit).width(64).height(64).padding(12)
                    .background(Color(hex: 0xFFFFFF)).shape(.roundedRectangle(12))
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }))
        let host = testRuntime(resourceDirectory: AppKitDriver.pictures, presentsWindows: false)
        host.startForTesting()
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()

        // The columns the picture's color is drawn in.
        let drawn = try XCTUnwrap(button.bitmapImageRepForCachingDisplay(in: button.bounds))
        button.cacheDisplay(in: button.bounds, to: drawn)
        let columns = (0..<drawn.pixelsWide).filter { x in
            (0..<drawn.pixelsHigh).contains { y in
                guard let color = drawn.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { return false }
                return color.blueComponent > 0.45 && color.blueComponent - color.redComponent > 0.2
                    && color.alphaComponent > 0.9
            }
        }
        let scale = CGFloat(drawn.pixelsWide) / button.bounds.width
        let width = CGFloat((columns.last ?? 0) - (columns.first ?? 0) + 1) / scale

        XCTAssertFalse(columns.isEmpty, "the picture is drawn")
        XCTAssertEqual(width, 40, accuracy: 1.5, "as wide as the room inside the padding")
    }

    /// A platform icon in a square of a written size shows as large in a button as in an image of that size.
    @MainActor
    func testAnIconInASquareIsAsLargeInAButtonAsInAnImage() throws {
        let host = AppKitRuntime.running {
            VStack {
                Button("Info").icon(.info).shows(.iconOnly).iconSize(14).textColor(Color(hex: 0xFF0000))
                Image(.info).width(14).height(14)
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        defer { host.finish() }
        host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        let image = try XCTUnwrap(host.nativeViews(AppKitImageView.self).first)
        let red = { (color: NSColor) in color.redComponent > 0.75 && color.greenComponent < 0.4 && color.alphaComponent > 0.5 }

        let (inButton, inImage) = (try Self.inkWidth(of: button, red), try Self.inkWidth(of: image) { $0.alphaComponent > 0.5 })
        XCTAssertGreaterThan(inImage, 10, "the probe reads the glyph")
        XCTAssertEqual(inButton, inImage, accuracy: 1, "button \(inButton), image \(inImage)")
    }

    /// The width, in points, of the columns `view` draws `ink` in.
    @MainActor
    private static func inkWidth(of view: NSView, _ ink: (NSColor) -> Bool) throws -> CGFloat {
        let drawn = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: drawn)
        let columns = (0..<drawn.pixelsWide).filter { x in
            (0..<drawn.pixelsHigh).contains { y in drawn.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB).map(ink) == true }
        }
        let scale = CGFloat(drawn.pixelsWide) / view.bounds.width
        return CGFloat((columns.last ?? 0) - (columns.first ?? 0) + 1) / scale
    }

    /// A button standing taller than AppKit's push button stands as tall as it is placed - its bezel the flexible
    /// push button's - and one of the push button's height keeps the push button's bezel.
    @MainActor
    func testATallButtonsBezelIsAsTallAsTheButton() throws {
        let host = AppKitRuntime.running {
            VStack {
                Button().icon("save.png").width(48).height(48).padding(10)
                Button("Save")
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        defer { host.finish() }
        host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()
        let buttons = host.nativeViews(AppKitButtonView.self)

        XCTAssertEqual(buttons.map(\.bezelStyle), [.flexiblePush, .push])
    }

    /// A destructive action's words stand in the system's red where the tree colors them not, the main action is
    /// AppKit's accent, and a color the tree states wins over the role's.
    @MainActor
    func testARoleDrawsAsAppKitDrawsIt() throws {
        let host = AppKitRuntime.running {
            VStack {
                Button("Delete").role(.destructive)
                Button("Save").role(.primary)
                Button("Erase").role(.destructive).textColor(.blue)
                Button("Plain")
            }
        }
        defer { host.finish() }
        let buttons = host.nativeViews(AppKitButtonView.self)
        let words = buttons.map { $0.attributedTitle.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor }

        XCTAssertEqual(words[0], .systemRed, "a destructive action's words")
        XCTAssertEqual(buttons[1].bezelColor, .controlAccentColor, "the main action's accent")
        XCTAssertNotEqual(words[2], .systemRed, "the tree's color wins")
        XCTAssertEqual(words[3], .controlTextColor)
    }

    /// What happens to a caption too long for its button reaches the native
    /// cell.
    @MainActor
    func testAButtonsLineBreakReachesItsNativeCell() throws {
        let host = AppKitRuntime.running {
            VStack {
                Button("Clip").lineBreak(.noWrap)
                Button("Words").lineBreak(.wordWrap)
                Button("Characters").lineBreak(.characterWrap)
                Button("Head").lineBreak(.headTruncation)
                Button("Tail").lineBreak(.tailTruncation)
                Button("Middle").lineBreak(.middleTruncation)
            }
        }
        defer { host.finish() }
        let buttons = host.nativeViews(AppKitButtonView.self)

        XCTAssertEqual(buttons.map { $0.cell?.lineBreakMode }, [
            .byClipping, .byWordWrapping, .byCharWrapping,
            .byTruncatingHead, .byTruncatingTail, .byTruncatingMiddle,
        ])
    }

    /// A button keeps its padding around its caption and draws its outline
    /// and corners as written. Its icon is stretched, stands at its own size,
    /// or is fitted - which is also what a covering aspect does on a button.
    @MainActor
    func testAButtonsPaddingOutlineAndIconAspectComeThroughTheHost() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        func button(_ id: String, _ properties: [PropertyKey: MemberValue]) -> HostPatch {
            var button = HostPatch(id: .named(id), type: .button)
            button.properties = properties
            return button
        }
        func icon(_ aspect: ContentMode) -> [PropertyKey: MemberValue] {
            [.icon: .string("save.png"), .contentMode: .enumeration(aspect.rawValue)]
        }
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([
            button("padded", [
                .text: .string("Save"),
                .padding: .numbers([20, 10, 20, 10]),
                BorderElementContract.stroke.token: Brush.solidColor(Color(hex: 0xFF0000)).memberValue,
                BorderElementContract.lineWidth.token: .number(2),
                .shape: BoxShape.roundedRectangle(6).memberValue,
            ]),
            button("stretched", icon(.stretch)),
            button("centered", icon(.center)),
            button("covering", icon(.fill)),
        ])
        host.applyForTesting(tree(stack))

        let padded = try XCTUnwrap(host.viewForTesting(id: .named("padded")) as? NSButton)
        // A corner rounds no more than half the side it rounds: the button's sides are known once it is laid out.
        padded.frame.size = padded.fittingSize
        padded.layoutSubtreeIfNeeded()
        let intrinsic = padded.intrinsicContentSize
        XCTAssertEqual(padded.fittingSize.width, intrinsic.width + 40, accuracy: 0.5)
        XCTAssertEqual(padded.fittingSize.height, intrinsic.height + 20, accuracy: 0.5)
        let outline = try XCTUnwrap(padded.layer)
        assertChannels(channels(outline.borderColor), [1, 0, 0, 1])
        XCTAssertEqual(outline.borderWidth, 2)
        XCTAssertEqual(outline.cornerRadius, 6)

        func scaling(_ id: String) -> NSImageScaling? {
            (host.viewForTesting(id: .named(id)) as? NSButton)?.imageScaling
        }
        XCTAssertEqual(scaling("stretched"), .scaleAxesIndependently)
        XCTAssertEqual(scaling("centered"), .scaleNone)
        XCTAssertEqual(scaling("covering"), .scaleProportionallyUpOrDown)
    }

    /// A button whose click opens its menu wears its box - AppKit's own menu buttons take none - and an arrow
    /// pointing down just after its words, inside the room it keeps; it is a menu button to assistive technology.
    @MainActor
    func testAButtonOpeningAMenuWearsItsBoxAndAnArrowDown() throws {
        let host = AppKitRuntime.running {
            HStack {
                Menu("Share") {
                    Button("Mail")
                    Button("Message")
                }
                .background(Color(hex: 0x8E6BF0)).textColor(Color(hex: 0xFFFFFF)).shape(.capsule)
                .padding(horizontal: 16, vertical: 8)
            }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        button.frame = NSRect(origin: .zero, size: button.fittingSize)
        button.layoutSubtreeIfNeeded()

        XCTAssertEqual(button.opening, .click)
        XCTAssertEqual(button.offeredItems.map(\.title), ["Mail", "Message"])
        XCTAssertNotNil(button.layer?.backgroundColor, "its box")
        XCTAssertTrue(button.showsMenuMark)
        let mark = try XCTUnwrap(button.subviews.first { $0 is NSImageView })
        let cell = try XCTUnwrap(button.cell)
        let words = cell.titleRect(forBounds: button.bounds)
        let wordsEnd = words.midX + button.attributedTitle.size().width / 2
        XCTAssertGreaterThanOrEqual(mark.frame.minX, wordsEnd, "after the words: \(mark.frame), \(words)")
        XCTAssertLessThanOrEqual(mark.frame.maxX, button.bounds.maxX - 8, "inside the padding: \(mark.frame)")
        XCTAssertEqual(cell.accessibilityRole(), .menuButton)

        // From right to left the far edge is the left one: the mark before the words there.
        button.userInterfaceLayoutDirection = .rightToLeft
        button.needsLayout = true
        button.layoutSubtreeIfNeeded()
        let turned = cell.titleRect(forBounds: button.bounds)
        let wordsStart = turned.midX - button.attributedTitle.size().width / 2
        XCTAssertLessThanOrEqual(mark.frame.maxX, wordsStart, "from right to left, before the words: \(mark.frame), \(turned)")
        XCTAssertGreaterThanOrEqual(mark.frame.minX, button.bounds.minX)
    }

    /// A split button's click is its own; its arrow is a part of its own at its trailing edge, set off by a line, its
    /// words clear of it.
    @MainActor
    func testASplitButtonsArrowIsAPartOfItsOwn() throws {
        let heard = Received<String>()
        let host = AppKitRuntime.running {
            HStack {
                Button("Save") { heard.values.append("save") }.menu {
                    Button("Save as")
                    Button("Save a copy")
                }
            }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        button.frame = NSRect(origin: .zero, size: button.fittingSize)
        button.layoutSubtreeIfNeeded()

        XCTAssertEqual(button.offeredItems.map(\.title), ["Save as", "Save a copy"])
        XCTAssertFalse(button.showsMenuMark)
        let part = try XCTUnwrap(button.subviews.compactMap { $0 as? NSButton }.first)
        XCTAssertEqual(part.frame.maxX, button.bounds.maxX, accuracy: 0.5)
        XCTAssertEqual(part.frame.height, button.bounds.height, accuracy: 0.5)
        let words = try XCTUnwrap(button.cell).titleRect(forBounds: button.bounds)
        XCTAssertLessThanOrEqual(words.midX + button.attributedTitle.size().width / 2, part.frame.minX)

        button.performClick(nil)
        XCTAssertEqual(heard.values, ["save"], "the click its own")
    }

    /// A split button's arrow, an action of the button's to assistive technology, says what the library's words say
    /// of the menu behind it, in the system's language.
    @MainActor
    func testASplitButtonsArrowIsNamedInTheSystemsLanguage() throws {
        let locale = StandardEnvironment.locale
        let before = HostUserLocale(
            language: locale.language, timeZone: locale.timeZone,
            uses24HourClock: locale.uses24HourClock, firstDayOfWeek: locale.firstDayOfWeek,
            isMetric: locale.isMetric, writingDirection: locale.writingDirection, languages: locale.languages)
        defer { HostBoundary.setUserLocale(before) }
        HostBoundary.setUserLocale(HostUserLocale(
            language: "pl-PL", timeZone: before.timeZone, uses24HourClock: true,
            firstDayOfWeek: before.firstDayOfWeek, isMetric: true, writingDirection: .leftToRight))
        let host = AppKitRuntime.running {
            HStack { Button("Save") {}.menu { Button("Save as") } }
        }
        defer { host.finish() }

        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        XCTAssertEqual(button.cell?.accessibilityCustomActions()?.map(\.name), ["Więcej"])
    }

    /// A split button draws its words in the middle of the room before its arrow part, styled or AppKit's own.
    @MainActor
    func testASplitButtonsWordsStandInTheMiddleBeforeItsArrow() throws {
        let host = AppKitRuntime.running {
            VStack {
                Button("Save") {}.menu { Button("Save as") }
                    .background(Color(hex: 0x8E6BF0)).textColor(Color(hex: 0xFF0000)).shape(.capsule)
                    .padding(horizontal: 16, vertical: 8)
                Button("Save") {}.menu { Button("Save as") }.textColor(Color(hex: 0xFF0000))
            }
        }
        defer { host.finish() }
        for button in host.nativeViews(AppKitButtonView.self) {
            button.frame = NSRect(origin: .zero, size: button.fittingSize)
            button.layoutSubtreeIfNeeded()
            let room = button.bounds.width - AppKitButtonArrow.partWidth

            // The columns before the arrow part where the red words are drawn.
            let drawn = try XCTUnwrap(button.bitmapImageRepForCachingDisplay(in: button.bounds))
            button.cacheDisplay(in: button.bounds, to: drawn)
            let scale = CGFloat(drawn.pixelsWide) / button.bounds.width
            let columns = (0..<Int(room * scale)).filter { x in
                (0..<drawn.pixelsHigh).contains { y in
                    guard let color = drawn.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
                    return color.alphaComponent > 0.5 && color.redComponent > 0.7 && color.greenComponent < 0.3
                        && color.blueComponent < 0.3
                }
            }
            let first = CGFloat(try XCTUnwrap(columns.first)) / scale
            let last = CGFloat(try XCTUnwrap(columns.last)) / scale
            XCTAssertEqual(
                first, room - last, accuracy: 2,
                "\(button.isBordered ? "bordered" : "styled"): the words from \(first) to \(last) in \(room)")
        }
    }

    /// A button holding a context menu shows no arrow and its click is its own; its context menu is AppKit's own - the
    /// other mouse button and assistive technology open it - and a held press opens it too, the press let go at once
    /// its click; emptied, its context menu takes no press.
    @MainActor
    func testAButtonsClickIsItsOwnItsContextMenuOpensHeld() throws {
        var shown: [[String]] = []
        let showing = AppKitButtonView.showsMenu
        AppKitButtonView.showsMenu = { menu, _, _ in shown.append(menu.items.map(\.title)) }
        defer { AppKitButtonView.showsMenu = showing }
        var ends: [AppKitMenuPress.End] = [.click, .longPressed]
        let following = AppKitMenuPress.follow
        AppKitMenuPress.follow = { _ in ends.removeFirst() }
        defer { AppKitMenuPress.follow = following }
        let offered = State(wrappedValue: true)
        let heard = Received<String>()
        let host = AppKitRuntime.running {
            HStack {
                Button("Open") { heard.values.append("open") }
                    .contextMenu { if offered.wrappedValue { Button("Report.txt") {} } }
            }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)

        XCTAssertTrue(button.subviews.isEmpty, "no arrow")
        button.performClick(nil)
        XCTAssertEqual(heard.values, ["open"])
        XCTAssertEqual(button.menu?.items.map(\.title), ["Report.txt"], "AppKit's own context menu")

        // Without the host's word AppKit would track the press until it is let go, so the word is read first.
        guard button.opensContextMenuHeld() else { return XCTFail("a held press opens its context menu") }
        let down = try XCTUnwrap(NSEvent.mouseEvent(
            with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: button.window?.windowNumber ?? 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        button.mouseDown(with: down)
        XCTAssertEqual(heard.values, ["open", "open"], "let go at once, its click")
        XCTAssertEqual(shown, [], "no menu on a click")
        button.mouseDown(with: down)
        XCTAssertEqual(shown, [["Report.txt"]], "held, its context menu")
        XCTAssertEqual(heard.values, ["open", "open"], "held, no click")

        offered.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertFalse(button.opensContextMenuHeld(), "emptied, its context menu takes no press")
    }

    /// A SCREEN READER REACHES A SPLIT'S MENU BY ITS ARROW: VoiceOver meets a split button by its words, offering its
    /// arrow as an action of its own named by the platform's word for more, which opens the split's menu - none while
    /// the button is disabled - and which the application hears nothing of, an action of its own of the same word
    /// heard as before; a plain button offers none, and a split left out is met by none. The reader's ask for a menu
    /// opens the button's context menu where it holds one, else the split's - AppKit's own answer never asked, which
    /// pops a view's menu up late.
    /// Design: docs/design/platforms/appkit/views.md#a-buttons-menu
    @MainActor
    func testAScreenReaderReachesASplitsMenuByItsArrow() throws {
        var shown: [[String]] = []
        let showing = AppKitButtonView.showsMenu
        AppKitButtonView.showsMenu = { menu, _, _ in shown.append(menu.items.map(\.title)) }
        defer { AppKitButtonView.showsMenu = showing }
        let heard = Received<String>()
        let more = CoreLink().chromeWords.more
        let host = AppKitRuntime.running {
            VStack {
                Button("Save") {}.menu { Button("As PDF") {} }.contextMenu { Button("Copy") {} }
                Button("Share") {}.menu { Button("Mail") {} }.accessibilityAction(more) { heard.values.append("author") }
                Button("Plain") {}
                Button("Plain hidden") {}.accessibilityPresence(.hidden)
                Button("Hidden") {}.menu { Button("Gone") {} }.accessibilityPresence(.hidden)
                Button("Out") {}.menu { Button("Gone") {} }.accessibilityPresence(.hiddenWithContents)
            }
        }
        defer { host.finish() }
        let buttons = host.nativeViews(AppKitButtonView.self)
        let content = try XCTUnwrap(buttons.first?.window?.contentView)
        // What VoiceOver walks from the window's content: each element met, its words, and what it holds.
        func met(_ node: Any) -> [(words: String, element: NSAccessibilityProtocol)] {
            guard let element = node as? NSAccessibilityProtocol else { return [] }
            let own = element.isAccessibilityElement()
                ? [(element.accessibilityLabel() ?? element.accessibilityTitle() ?? "", element)] : []
            return own + (element.accessibilityChildren() ?? []).flatMap(met)
        }
        let walked = met(content).filter { ["Save", "Share", "Plain", "Plain hidden", "Hidden", "Out"].contains($0.words) }
        XCTAssertEqual(walked.map(\.words), ["Save", "Share", "Plain"], "each button met by its words, none left out")
        let actions = { (words: String) in
            walked.first { $0.words == words }?.element.accessibilityCustomActions() ?? []
        }
        XCTAssertEqual(actions("Save").map(\.name), [more], "a split's arrow")
        XCTAssertEqual(actions("Share").map(\.name), [more, more], "the author's, then the arrow")
        XCTAssertEqual(actions("Plain").map(\.name), [], "no split, no arrow")

        XCTAssertTrue(actions("Save").first?.handler?() ?? false)
        XCTAssertEqual(shown.last.map { $0.contains("As PDF") }, true, "the arrow opens the split's menu: \(shown)")
        _ = actions("Share").first?.handler?()
        host.runtime.pump.turn()
        XCTAssertEqual(heard.values, ["author"], "the author's action heard")
        let opened = shown.count
        XCTAssertTrue(actions("Share").last?.handler?() ?? false)
        XCTAssertEqual(shown.count, opened + 1, "the arrow's opens its menu")
        host.runtime.pump.turn()
        XCTAssertEqual(heard.values, ["author"], "of which the application hears nothing")

        buttons[0].isEnabled = false
        XCTAssertFalse(actions("Save").first?.handler?() ?? true, "a disabled split's arrow opens nothing")
        XCTAssertEqual(shown.count, opened + 1)
        buttons[0].isEnabled = true

        let cells = buttons.compactMap { $0.cell }
        XCTAssertTrue(cells[0].accessibilityPerformShowMenu())
        XCTAssertEqual(shown.last, ["Copy"], "the reader's ask, beside a context menu: the context menu")
        XCTAssertTrue(cells[1].accessibilityPerformShowMenu())
        XCTAssertEqual(shown.last.map { $0.contains("Mail") }, true, "no context menu: the split's")
    }

    /// A button whose click opens its menu holds its context menu apart, as AppKit's own `menu` for the other mouse
    /// button: its press stays its menu's.
    @MainActor
    func testAMenusButtonHoldsItsContextMenuApart() throws {
        let host = AppKitRuntime.running {
            HStack { Menu("Share") { Button("Mail") {} }.contextMenu { Button("Copy") {} } }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)

        XCTAssertEqual(button.opening, .click)
        XCTAssertEqual(button.menu?.items.map(\.title), ["Copy"], "the other mouse button's")
        XCTAssertFalse(button.opensContextMenuHeld(), "a press is its menu's")
    }

    /// An icon alone in a button stands at its own size, smaller where the button is: an icon is never stretched
    /// over the room a picture would fill.
    @MainActor
    func testAnIconAloneIsNeverDrawnLarger() throws {
        let host = AppKitRuntime.running {
            HStack { Button().icon(.settings).accessibilityLabel("Settings") }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        button.frame = NSRect(x: 0, y: 0, width: 60, height: 60)

        let image = try XCTUnwrap(button.image)
        let drawn = try XCTUnwrap(button.cell as? NSButtonCell).imageRect(forBounds: button.bounds)
        XCTAssertLessThanOrEqual(drawn.height, image.size.height + 0.5, "\(drawn) for \(image.size)")
    }

    /// A button's icon is drawn in its words' color: the platform's, a destructive role's red, the tree's own.
    @MainActor
    func testAButtonsIconIsDrawnInItsWordsColor() throws {
        let host = AppKitRuntime.running {
            VStack {
                Button("Share").icon(.share)
                Button("Delete").icon(.delete).role(.destructive)
                Button("Mail").icon(.mail).textColor(.blue)
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        defer { host.finish() }
        host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()

        for button in host.nativeViews(AppKitButtonView.self) {
            let cell = try XCTUnwrap(button.cell as? NSButtonCell)
            let (image, title) = (cell.imageRect(forBounds: button.bounds), cell.titleRect(forBounds: button.bounds))
            let icon = try inkColor(of: button, columns: image.minX...image.maxX)
            let words = try inkColor(of: button, columns: title.minX...title.maxX)

            XCTAssertTrue(sameInk(icon, words), "\(button.title): the icon's \(String(describing: icon)), the words' \(String(describing: words))")
        }
    }

    /// An icon beside its button's words stands at its own size, smaller where the button is: a tall button does
    /// not stretch it over the words.
    @MainActor
    func testAnIconBesideWordsIsNeverDrawnLarger() throws {
        let host = AppKitRuntime.running {
            HStack { Button("Share").icon(.share) }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        button.frame = NSRect(x: 0, y: 0, width: 160, height: 60)

        let image = try XCTUnwrap(button.image)
        let drawn = try XCTUnwrap(button.cell as? NSButtonCell).imageRect(forBounds: button.bounds)
        XCTAssertGreaterThan(button.bounds.height, image.size.height * 2, "\(button.bounds)")
        XCTAssertLessThanOrEqual(drawn.height, image.size.height + 0.5, "\(drawn) for \(image.size)")
    }
}

#endif
