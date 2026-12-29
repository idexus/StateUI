// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

/// One label, its words in spans until a button takes them away.
private struct SpannedPage: View {
    @State private var spanned = true

    var body: some View {
        VStack {
            if spanned {
                Text { TextSpan("runs") }.id("words")
            } else {
                Text("own").id("words")
            }
            Button("Plain") { spanned = false }
        }
    }
}

final class WinUITextViewTests: XCTestCase {
    func testPushingAPageShowsTheWholeListingInsideAHorizontalScroller() throws {
        try onUIThread {
            let path = State(wrappedValue: [Int]())
            let lines = Array(repeating: "// A heading followed by many lines and runs\n", count: 99)
            let host = WinUIRuntime.running(room: Size(width: 940, height: 690)) {
                SidebarView {
                    Text("Sidebar")
                } detail: {
                    NavigationStack(path.projectedValue) {
                        Text("Start")
                    } destination: { _ in
                        ScrollView {
                            VStack {
                                Text("Heading").height(320)
                                ScrollView {
                                    VStack {
                                        Text {
                                            lines.map { TextSpan($0).font(.size(13)).textColor(.red) }
                                        }
                                        .padding(14).id("listing")
                                    }
                                }
                                .orientations(.horizontal)
                                .scrollIndicator(vertical: .never)
                                .shape(.roundedRectangle(12))
                            }.padding(24)
                        }
                        .pageTitle("Listing")
                        .menuBar { Menu("File") { Button("Save") {} } }
                    }
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            host.layOut()
            path.wrappedValue = [1]
            host.settle { (host.view(id: .named("listing"))?.frame.width ?? 0) > 160 }
            let text = try XCTUnwrap(host.view(id: .named("listing")) as? WinUITextView)
            let sample = (16..<48).flatMap { y in (40..<148).map { x in (Double(x), Double(y)) } }
            let ink = text.pixels(at: sample).filter { $0 >> 24 > 30 && ($0 >> 16 & 255) > 160 && ($0 & 255) < 80 }
            XCTAssertGreaterThan(ink.count, 20, "only the first character was drawn in \(text.frame)")
        }
    }

    /// Words in the platform's words color (`Color.text`) stand in the foreground words no color is given for take,
    /// and the words color of both themes is stated.
    func testWordsInTheWordsColorDrawAsWordsGivenNone() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Text("Plain")
                    Text("Worded").textColor(.text)
                }
            }
            let texts = host.views(WinUITextView.self)
            XCTAssertEqual(texts.count, 2)
            let colors = texts.map { text in WinUIStrings.read { stateui_winui_read(text.handle, "foreground", $0, $1) } }
            XCTAssertEqual(colors.last, colors.first)
            XCTAssertNotNil(HostBoundary.statedTextColor(for: .light), "the light theme's words")
            XCTAssertNotNil(HostBoundary.statedTextColor(for: .dark), "the dark theme's words")
        }
    }

    /// A LINE TOLD TO END IN AN ELLIPSIS ENDS IN ONE in a room narrower than its words, and stands whole as the room
    /// holds it again; a line told only not to wrap is cut with none.
    /// Design: docs/design/platforms/winui/layout.md#a-line-cut-short
    func testALineCutShortEndsInAnEllipsis() {
        onUIThread {
            let room = State(wrappedValue: 80.0)
            let host = WinUIRuntime.running {
                VStack {
                    Text("Words a good deal longer than their room").lineBreak(.tailTruncation)
                    Text("Words a good deal longer than their room").lineBreak(.noWrap)
                }
                .width(room.wrappedValue)
                .alignment(horizontal: .start, vertical: .top)
            }
            defer { host.finish() }
            let ends = {
                host.layOut()
                return host.views(WinUITextView.self).map { text in
                    WinUIStrings.read { stateui_winui_read(text.handle, "trimmed", $0, $1) }
                }
            }
            @MainActor func check(_ expected: [String], _ reason: String) {
                host.settle { ends() == expected }
                XCTAssertEqual(ends(), expected, reason)
            }
            check(["1", "0"], "a room narrower than the words")
            room.wrappedValue = 480
            check(["0", "0"], "a room holding them")
            room.wrappedValue = 120
            check(["1", "0"], "narrow again")
        }
    }

    /// Words offered their own width keep their lines at every scale: WinUI lays a TextBlock out on whole pixels,
    /// and its width read back through a 32-bit float can stand a pixel short of the words - at 125% a sentence of
    /// the Gallery broke in two there, and its layout measured it again at every pass until WinUI ended the process.
    /// Design: docs/design/host/layout.md#words-in-a-wider-room
    func testWordsOfferedTheirOwnWidthKeepTheirLines() {
        onUIThread {
            let sentences = [
                "Scroll to the end, tap a row to choose it, and rotate the rows one place either way.",
                "Swipe both strips: the cards share one width, and every tag is as wide as its word.",
                "Only the items on screen are built - down, across, in columns or in groups.",
                "That is all of them.", "N and N², a thousand times", "Tap a row.",
            ]
            let sizes = [11.0, 12, 13, 14, 15, 17]
            let words = Array(sizes.flatMap { size in sentences.map { ($0, size) } }.enumerated())
            let host = WinUIRuntime.running {
                VStack {
                    ForEach(words, id: \.offset) { Text($0.element.0).font(.size($0.element.1)) }
                }
            }
            host.layOut()

            let texts = host.views(WinUITextView.self)
            XCTAssertEqual(texts.count, sentences.count * sizes.count)
            for text in texts {
                let natural = text.measure(width: nil, height: nil)
                let again = text.measure(width: natural.width, height: nil)
                XCTAssertEqual(again.height, natural.height, accuracy: 0.01, "\(text.text) offered \(natural.width)")
            }
        }
    }

    /// A label with nothing said stands as WinUI's own body text, in the theme's color.
    func testATextWithNothingSaidIsWinUIsOwnText() throws {
        try onUIThread {
            let host = WinUIRuntime.running { VStack { Text("plain") } }
            let style = try XCTUnwrap(host.views(WinUITextView.self).first).wordsStyle

            XCTAssertEqual(style.size, WinUITextualView.platformFontSize)
            XCTAssertEqual(style.weight, 400)
        }
    }

    /// Numbers past what WinUI counts - its thousandths of an em between letters, a text's lines, the floats its
    /// layout places by - stop nothing: the words stand with no room between their letters and no bound on their
    /// lines, and a stack a padding past a pixel's reach widens places its stepper as none.
    func testNumbersPastWhatWinUICountsStopNothing() throws {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Text("Spaced").letterSpacing(1e300)
                    Text { TextSpan("spaced").letterSpacing(-1e300) }
                    Text("Lines").maximumLines(3_000_000_000)
                    Text("Padded").padding(Insets(1e300))
                    Button("Pressed").letterSpacing(1e300)
                    Stepper(1)
                }
            }
            host.settle { false }

            XCTAssertEqual(host.views(WinUITextView.self).count, 4)
            XCTAssertEqual(host.views(WinUIButtonView.self).count, 1)
        }
    }

    /// A label whose spans are taken away shows its own words again.
    func testATextWithoutItsSpansShowsItsOwnWords() throws {
        try onUIThread {
            let host = WinUIRuntime.running { SpannedPage() }
            let label = try XCTUnwrap(host.views(WinUITextView.self).first)
            XCTAssertEqual(label.text, "runs")

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()

            XCTAssertTrue(host.views(WinUITextView.self).first === label, "the same label, its spans gone")
            XCTAssertEqual(label.text, "own")
        }
    }
}
