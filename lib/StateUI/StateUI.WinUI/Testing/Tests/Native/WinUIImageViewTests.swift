// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
import Foundation
import WinSDK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUIImageViewTests: XCTestCase {
    /// SVGs a second window shows cost it little: the pictures of the first window, shown again in another, add
    /// megabytes, not the gigabytes of shared surfaces an SVG read from memory took.
    func testASecondWindowShowingSVGsCostsLittle() throws {
        try onUIThread {
            let host = WinUIRuntime.running(application: { PicturesApplication() })
            let open = try XCTUnwrap(host.views(WinUIButtonView.self).first { $0.text == "Open" })
            WinUITestHost.pump(2)
            let before = Self.privateBytes()

            open.invoke()
            host.settle(until: { host.windows.count == 2 })
            WinUITestHost.pump(4)
            let grown = Self.privateBytes() - before

            XCTAssertLessThan(grown, 200 << 20, "the second window took \(grown >> 20) MB")
        }
    }

    /// Every SVG a window shows - a picture, one stretched, a button's - is read by its file's address: one read from
    /// memory costs a surface the window's size, gigabytes for a page of pictures.
    func testEverySVGIsReadByItsFilesAddress() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Image("test_wide.svg").width(80).height(40)
                    Image("test_halves.svg").contentMode(.stretch).width(60).height(60)
                    Button(label: { Label("Go", icon: "test_wide.svg") })
                }
            }
            let content = try XCTUnwrap(host.window?.content)
            var counts = [Int32](repeating: 0, count: 2)
            host.settle {
                stateui_winui_svgs_read(content.handle, &counts)
                return counts[0] + counts[1] >= 3
            }

            XCTAssertEqual(counts[1], 0, "an SVG read from memory")
            XCTAssertEqual(counts[0], 3, "every picture read by its address")
        }
    }

    /// A stretched SVG's copy among the system's temporary files is named by what it holds, not by the process: every
    /// run showing the picture shares one copy, and no run leaves a file of its own behind.
    func testAStretchedSVGsCopyIsNamedByWhatItHolds() throws {
        try onUIThread {
            let host = WinUIRuntime.running { Image("test_halves.svg").contentMode(.stretch).width(60).height(60) }
            let content = try XCTUnwrap(host.window?.content)
            var counts = [Int32](repeating: 0, count: 2)
            host.settle {
                stateui_winui_svgs_read(content.handle, &counts)
                return counts[0] >= 1
            }
            let folder = NSTemporaryDirectory() + "StateUI"
            let names = try FileManager.default.contentsOfDirectory(atPath: folder).filter { $0.hasSuffix(".svg") }

            XCTAssertFalse(names.isEmpty, "the stretched copy stands in \(folder)")
            XCTAssertEqual(names.filter { $0.hasPrefix("\(GetCurrentProcessId())-") }, [], "named by the process")
        }
    }

    /// The bytes this process holds of its own.
    private static func privateBytes() -> Int {
        let size = DWORD(MemoryLayout<PROCESS_MEMORY_COUNTERS_EX>.size)
        var counters = PROCESS_MEMORY_COUNTERS_EX()
        counters.cb = size
        _ = withUnsafeMutablePointer(to: &counters) {
            $0.withMemoryRebound(to: PROCESS_MEMORY_COUNTERS.self, capacity: 1) {
                K32GetProcessMemoryInfo(GetCurrentProcess(), $0, size)
            }
        }
        return Int(counters.PrivateUsage)
    }

    /// A picture read after its layouts were measured tells every layout above it, which grows around it.
    func testAPictureReadLateResizesTheLayoutsAboveIt() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack { HStack { Image("test_dot.png") } }
                    .alignment(horizontal: .start, vertical: .top)
            }
            let row = try XCTUnwrap(host.views(WinUIStackView.self).last)
            host.settle { row.frame.width == 6 }

            XCTAssertTrue(row.frame == (0, 0, 6, 4), "\(row.frame)")
        }
    }

    /// A picture opened is drawn once, at the size it shows at - not at its own size first and again: each drawing of
    /// an SVG is a rasterization the picture stands blank through.
    func testAPictureOpenedIsDrawnOnceAtItsSize() throws {
        try onUIThread {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("stateui-winui-drawn-once")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let name = "card-\(UUID().uuidString).svg"
            try "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"30\" height=\"20\"><rect width=\"30\" height=\"20\"/></svg>"
                .write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
            stateui_winui_set_pictures(folder.path)
            defer { stateui_winui_set_pictures("") }

            let before = stateui_winui_svgs_made()
            let host = WinUIRuntime.running { Image("\(name)").width(90).height(60) }
            host.settle { stateui_winui_svgs_made() > before }
            WinUITestHost.pump(4)

            XCTAssertEqual(stateui_winui_svgs_made() - before, 1, "drawn at its own size, then again at the one it shows at")
        }
    }

    /// A PAGE'S FIRST LAYOUT TAKES A FEW PASSES, HOWEVER MANY PICTURES IT SHOWS: a drawing given to WinUI as its picture is
    /// placed ended the pass there, so the page took one for each - and WinUI gives up after some hundred steps, the windows
    /// of the thread together: an application brought back with two windows ended at its start.
    /// Design: docs/design/platforms/winui/layout.md#what-ends-a-pass
    func testAPagesFirstLayoutTakesAFewPassesHoweverManyPicturesItShows() {
        onUIThread {
            var passes: [Int] = []
            for count in [3, 40] {
                let before = WinUILayoutView.passes
                let host = WinUIRuntime.running(room: Size(width: 600, height: 1200)) {
                    VStack {
                        ForEach(Array(0..<count)) { row in
                            HStack {
                                Image("test_wide.svg").width(20).height(16)
                                Text("Row \(row)")
                            }
                        }
                    }
                }
                XCTAssertEqual(host.layOut(), 0, "\(count) pictures")
                passes.append(WinUILayoutView.passes - before)

                let pictures = host.views(WinUIImageView.self)
                XCTAssertEqual(pictures.count, count)
                host.settle { pictures.allSatisfy { Self.pixelsAcross($0) > 0 } }
                XCTAssertTrue(pictures.allSatisfy { Self.pixelsAcross($0) > 0 }, "each of the \(count) is drawn")
            }
            XCTAssertLessThanOrEqual(passes[1], passes[0] + 2, "\(passes) passes for 3 pictures and for 40")
        }
    }

    /// A PICTURE DRAWN AGAIN for more pixels keeps the drawing it shows until the new one is drawn: WinUI stands an
    /// image blank through the rasterization of each source it is given - a ring of cards growing under two
    /// fingers blinked out. Read by the drawing the image shows: a render to a bitmap draws a source whole that the
    /// screen still shows blank.
    func testAPictureDrawnAgainKeepsItsDrawingUntilTheNewOneIsDrawn() throws {
        try onUIThread {
            try Self.withCard { name in
                let host = WinUIRuntime.running {
                    VStack { Image("\(name)").width(30).height(20) }
                        .alignment(horizontal: .start, vertical: .top)
                }
                let image = try XCTUnwrap(host.views(WinUIImageView.self).first)
                host.settle { Self.pixelsAcross(image) > 0 }
                let first = Self.pixelsAcross(image)
                XCTAssertGreaterThan(first, 0, "drawn at first")

                // Placed ten times larger, nothing pumped: WinUI has drawn nothing new yet.
                image.layout(Rect(x: 0, y: 0, width: 300, height: 200))
                XCTAssertEqual(Self.pixelsAcross(image), first, "the drawing shown stays while the new one is drawn")

                host.settle { Self.pixelsAcross(image) > first }
                XCTAssertGreaterThan(Self.pixelsAcross(image), first, "the new drawing shown once drawn")
            }
        }
    }

    /// A PICTURE DRAWN AGAIN IS MET ONCE, AS IT IS NAMED: assistive technology meets the image a picture shows - not
    /// the border it stands in, nor the image drawing it again under the one shown. An identifier alone, as a name
    /// read through the border all the same.
    func testAPictureDrawnAgainIsMetOnceAsItIsNamed() throws {
        try onUIThread {
            try Self.withCard { name in
                let host = WinUIRuntime.running {
                    VStack { Image("\(name)").accessibilityIdentifier("card").width(30).height(20) }
                        .alignment(horizontal: .start, vertical: .top)
                }
                let image = try XCTUnwrap(host.views(WinUIImageView.self).first)
                host.settle { Self.pixelsAcross(image) > 0 }
                let first = Self.pixelsAcross(image)
                XCTAssertEqual(image.automationWords.identifier, "card", "met as it is named")

                image.layout(Rect(x: 0, y: 0, width: 300, height: 200))
                XCTAssertEqual(Self.held(image, "imagesMet"), "1", "the image drawing it again is met by nobody")
                XCTAssertEqual(image.automationWords.identifier, "card", "the one shown, as it is named")

                host.settle { Self.pixelsAcross(image) > first }
                XCTAssertEqual(Self.held(image, "imagesMet"), "1", "the new drawing shown is met alone")
                XCTAssertEqual(image.automationWords.identifier, "card", "named the same")
            }
        }
    }

    /// Lays a 30 by 20 SVG card, named its own, among the pictures for `body`, and takes the pictures away after.
    @MainActor private static func withCard(_ body: (String) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("stateui-winui-drawn-again")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = "card-\(UUID().uuidString).svg"
        try "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"30\" height=\"20\"><rect width=\"30\" height=\"20\"/></svg>"
            .write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
        stateui_winui_set_pictures(folder.path)
        defer { stateui_winui_set_pictures("") }
        try body(name)
    }

    /// How many pixels across the drawing of the SVG `view` shows holds; nought for none.
    @MainActor private static func pixelsAcross(_ view: WinUIView) -> Double {
        Double(held(view, "pixelsAcross")) ?? 0
    }

    /// An SVG stands at the size it declares: its width and height, the one it leaves out taken from its viewBox's
    /// proportions, or its viewBox alone.
    func testAnSVGStandsAtTheSizeItDeclares() throws {
        try onUIThread {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("stateui-winui-svg")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let figure = "<rect width=\"10\" height=\"10\" fill=\"red\"/></svg>"
            let pictures: [(name: String, tag: String, width: Double, height: Double)] = [
                ("sized.svg", "width=\"30\" height=\"20\" viewBox=\"0 0 3 2\"", 30, 20),
                ("boxed.svg", "viewBox=\"0 0 40 10\"", 40, 10),
                ("wide.svg", "width=\"60\" viewBox=\"0,0,40,10\"", 60, 15),
                ("tall.svg", "height=\"30pt\" viewBox=\"0 0 10 20\"", 20, 40),
            ]
            for picture in pictures {
                try "<svg xmlns=\"http://www.w3.org/2000/svg\" \(picture.tag)>\(figure)".write(
                    to: folder.appendingPathComponent(picture.name), atomically: true, encoding: .utf8)
            }
            stateui_winui_set_pictures(folder.path)
            defer { stateui_winui_set_pictures("") }

            for picture in pictures {
                let host = WinUIRuntime.running {
                    VStack { HStack { Image("\(picture.name)") } }
                        .alignment(horizontal: .start, vertical: .top)
                }
                let row = try XCTUnwrap(host.views(WinUIStackView.self).last)
                host.settle { row.frame.width == picture.width }

                XCTAssertTrue(row.frame == (0, 0, picture.width, picture.height), "\(picture.name): \(row.frame)")
            }
        }
    }
}

extension WinUIImageViewTests {
    func testTheOpenShackleExtendsBeyondTheLockBody() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack { Image(.unlock).width(40).height(40).accessibilityLabel("Open") }
                    .alignment(horizontal: .start, vertical: .top)
            }
            let image = try XCTUnwrap(host.views(WinUIImageView.self).first)
            host.layOut()
            XCTAssertEqual(image.automationWords.name, "Open")
            let side = 40
            let points = [side / 4, side * 3 / 4].flatMap { y in
                (0..<side).map { x in (Double(x), Double(y)) }
            }
            let alpha = image.pixels(at: points).map { $0 >> 24 }
            let ink = alpha.map { $0 > 0x80 }
            let tip = try XCTUnwrap(ink.prefix(side).lastIndex(of: true))
            let body = try XCTUnwrap(ink.suffix(side).lastIndex(of: true)) - side
            XCTAssertGreaterThan(tip - body, side / 6)
            let walls = Double(alpha.suffix(side).reduce(0, +)) / 255
            XCTAssertEqual(walls, 5, accuracy: 1, "Two one-DIP strokes at 40/16 scale")
        }
    }

    /// An icon is its Segoe Fluent Icons glyph, in a FontIcon; the words assistive technology meets of the picture
    /// stay as it turns from an icon to a file and back.
    func testAnIconIsAGlyphAndKeepsThePicturesWords() throws {
        try onUIThread {
            let icon = State(wrappedValue: true)
            let host = WinUIRuntime.running {
                VStack {
                    Image(icon.wrappedValue ? .add : "test_dot.png").accessibilityLabel("Add")
                    Button("Flip") { icon.wrappedValue.toggle() }
                }
            }
            let image = try XCTUnwrap(host.views(WinUIImageView.self).first)
            let flip = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            XCTAssertEqual(Self.held(image, "source"), "glyph:E710")
            XCTAssertEqual(image.automationWords.name, "Add")

            flip.invoke()
            host.settle { Self.held(image, "source") == "test_dot.png" }
            XCTAssertEqual(Self.held(image, "source"), "test_dot.png")
            XCTAssertEqual(image.automationWords.name, "Add")

            flip.invoke()
            host.settle { Self.held(image, "source") == "glyph:E710" }
            XCTAssertEqual(Self.held(image, "source"), "glyph:E710")
            XCTAssertEqual(image.automationWords.name, "Add")
        }
    }

    /// The words assistive technology meets of an icon stay as it turns into another icon, and as its fit alone
    /// changes - each a new glyph in a new box.
    func testAnIconKeepsThePicturesWordsAsItChanges() throws {
        try onUIThread {
            let (other, filled) = (State(wrappedValue: false), State(wrappedValue: false))
            let host = WinUIRuntime.running {
                VStack {
                    Image(other.wrappedValue ? .share : .add)
                        .contentMode(filled.wrappedValue ? .fill : .fit)
                        .accessibilityLabel("Add")
                    Button("Other") { other.wrappedValue.toggle() }
                    Button("Fill") { filled.wrappedValue.toggle() }
                }
            }
            let image = try XCTUnwrap(host.views(WinUIImageView.self).first)
            let buttons = host.views(WinUIButtonView.self)
            XCTAssertEqual(image.automationWords.name, "Add")

            buttons[0].invoke()
            host.settle { Self.held(image, "source") != "glyph:E710" }
            XCTAssertNotEqual(Self.held(image, "source"), "glyph:E710", "another icon")
            XCTAssertEqual(image.automationWords.name, "Add", "the words stay with another icon")

            buttons[1].invoke()
            host.step()
            XCTAssertEqual(image.automationWords.name, "Add", "and as its fit changes")
        }
    }

    /// Everything assistive technology meets of an icon - its name, help, automation id, heading level and whether it
    /// is met at all - stays as it turns into another icon and as its fit alone changes.
    func testAnIconKeepsAllItsAccessibilityAsItChanges() throws {
        try onUIThread {
            let (other, filled) = (State(wrappedValue: false), State(wrappedValue: false))
            let host = WinUIRuntime.running {
                VStack {
                    Image(other.wrappedValue ? .share : .add)
                        .contentMode(filled.wrappedValue ? .fill : .fit)
                        .accessibilityLabel("Add")
                        .accessibilityHint("Adds a row")
                        .accessibilityIdentifier("add")
                        .accessibilityHeading(.h2)
                        .accessibilityPresence(.hidden)
                    Button("Other") { other.wrappedValue.toggle() }
                    Button("Fill") { filled.wrappedValue.toggle() }
                }
            }
            let image = try XCTUnwrap(host.views(WinUIImageView.self).first)
            let buttons = host.views(WinUIButtonView.self)
            @MainActor func said(_ when: String) {
                let words = image.automationWords
                let facts = image.automationFacts
                XCTAssertEqual([words.name, words.help, words.identifier], ["Add", "Adds a row", "add"], when)
                XCTAssertEqual(facts.heading, 2, when)
                XCTAssertFalse(facts.isControl || facts.isContent, "met by nobody \(when)")
            }
            said("at first")

            buttons[0].invoke()
            host.settle { Self.held(image, "source") != "glyph:E710" }
            XCTAssertNotEqual(Self.held(image, "source"), "glyph:E710", "another icon")
            said("with another icon")

            buttons[1].invoke()
            host.step()
            said("as its fit changes")
        }
    }

    /// An icon given a tint is drawn in it and, the tint taken away, as it was drawn before it: in the words' color,
    /// which it inherits once its own is cleared - in the light theme and the dark one, whose words' colors differ
    /// (the light theme's is not opaque).
    func testAnIconsTintTakenAwayLeavesTheWordsColor() throws {
        for theme in [Theme.light, .dark] {
            try onUIThread {
                let tinted = State(wrappedValue: false)
                let host = WinUIRuntime.running {
                    VStack {
                        let icon = Image(.add)
                        (tinted.wrappedValue ? icon.tint(Color(hex: 0xFF0000)) : icon).width(32).height(32)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let image = try XCTUnwrap(host.views(WinUIImageView.self).first)
                // Asked once the application stands: a new application starts in the platform's own theme.
                HostBoundary.application.theme = theme
                defer { HostBoundary.application.theme = nil }
                host.settle { HostTheme.current == theme }
                XCTAssertEqual(HostTheme.current, theme, "the window stands in the theme the application asked for")
                host.layOut()
                // The icon's lines are thin: its most opaque pixel among a grid's, a pixel apart.
                let drawn = { () -> UInt32 in
                    var points: [(Double, Double)] = []
                    for y in 0..<32 { for x in 0..<32 { points.append((Double(x), Double(y))) } }
                    return image.pixels(at: points).max { $0 >> 24 < $1 >> 24 } ?? 0
                }
                let untinted = drawn()
                // The theme's words' color, the light one's not opaque (#E4000000).
                let words = try XCTUnwrap(HostBoundary.statedTextColor(for: theme)?.memberValue.fractions)
                let byte = { (fraction: Double) in UInt32((fraction * 255).rounded()) }
                let inWords = byte(words.3) << 24 | byte(words.0) << 16 | byte(words.1) << 8 | byte(words.2)
                XCTAssertEqual(untinted, inWords, "\(theme): drawn in the words' color: \(String(untinted, radix: 16))")
                XCTAssertNotEqual(untinted, Self.red)

                tinted.wrappedValue = true
                host.settle { drawn() == Self.red }
                XCTAssertEqual(drawn(), Self.red, "\(theme): in its tint: \(String(drawn(), radix: 16))")

                tinted.wrappedValue = false
                host.settle { drawn() == untinted }
                XCTAssertEqual(drawn(), untinted, "\(theme): the words' color again: \(String(drawn(), radix: 16))")
            }
        }
    }

    private static let red: UInt32 = 0xFFFF_0000

    /// What WinUI holds of `view`'s property named `what`, by the relay's reader.
    @MainActor private static func held(_ view: WinUIView, _ what: String) -> String {
        let length = stateui_winui_read(view.handle, what, nil, 0)
        guard length >= 0 else { return "" }
        var bytes = [CChar](repeating: 0, count: Int(length) + 1)
        _ = stateui_winui_read(view.handle, what, &bytes, Int32(bytes.count))
        return String(decoding: bytes.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}

/// An application whose first window shows a run of SVGs and opens a second window showing them again.
private struct PicturesApplication: Application {
    var body: some Scene { PicturesScene() }
}

private struct PicturesScene: Scene {
    var body: some Scene {
        WindowGroup { PicturesPage(opens: true) }
        Window(WindowKind("pictures.again")) { PicturesPage(opens: false) }
    }
}

private struct PicturesPage: View {
    let opens: Bool

    @Environment(\.application) private var application

    var body: some View {
        let application = self.application
        return VStack {
            if opens {
                Button("Open", policy: .ignoreWhileRunning) { try await application.openWindow(WindowKind("pictures.again")) }
            }
            ForEach(0..<17) { index in
                Image(index.isMultiple(of: 2) ? "test_wide.svg" : "test_halves.svg").width(177).height(248)
            }
        }
    }
}
