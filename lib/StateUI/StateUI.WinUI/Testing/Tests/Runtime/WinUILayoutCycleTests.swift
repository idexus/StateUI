// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import Synchronization
import XCTest

/// What the library said while a test ran.
private let said = Mutex<[String]>([])

final class WinUILayoutCycleTests: XCTestCase {
    func testHorizontalListsSettleWhenScrollOffsetsCrossCellEdges() {
        onUIThread {
            let complaints = Mutex<[String]>([])
            Complaints.route { problem in complaints.withLock { $0.append(problem.message) } }
            defer { Complaints.route(to: nil) }
            let words = ["One", "Tomorrow", "Card", "Outline", "Position", "Side", "Editor", "Change", "Environment",
                         "Application", "Page", "Handle", "Style", "Theme", "Gesture", "Frame", "Input", "State"]
            let width = State(wrappedValue: 699.0)
            let host = WinUIRuntime.running(room: Size(width: 720, height: 440)) {
                VStack {
                    ItemsView(1...200) { n in
                        Text("Card \(n)").font(.size(14)).textAlignment(horizontal: .center, vertical: .center)
                            .width(120).background(Color.lightGray)
                    }
                    .layout(.row(spacing: 8)).height(80)
                    ItemsView(words) { word in
                        Text(word).font(.size(13)).padding(horizontal: 14, vertical: 0)
                            .textAlignment(vertical: .center).background(Color.gray)
                    }
                    .layout(.row(spacing: 8)).height(40)
                }
                .spacing(12)
                .width(width.wrappedValue)
            }
            let lists = host.views(WinUIItemsView.self)
            XCTAssertEqual(lists.count, 2)
            for span in [699.0, 384.0] {
                width.wrappedValue = span
                for (index, list) in lists.enumerated() {
                    host.settle { list.standing.reach.x > 0 && abs(list.list.frame.width - span) < 1 }
                    XCTAssertEqual(list.list.frame.width, span, accuracy: 1)
                    let path = stride(from: 0.5, through: min(1050, list.standing.reach.x), by: 13.5)
                    var farthest = 0.0
                    for x in Array(path) + path.reversed() {
                        list.scrollForTesting(to: Point(x: x, y: 0))
                        let code = host.step()
                        let layout = host.layOut()
                        farthest = max(farthest, list.standing.offset.x)
                        let cycle = complaints.withLock { $0.contains(LayoutComplaint.didNotSettle(on: "Windows")) }
                        if cycle || layout != 0 || code != 0 {
                            XCTFail("List \(index) at \(x), \(list.standing), frame \(code), layout \(layout), cycle \(cycle)")
                            return
                        }
                    }
                    XCTAssertGreaterThan(farthest, 100)
                }
            }
        }
    }

    /// A failed frame reaches both the placement and keyboard reads even after a later pass succeeds.
    func testAFailedLayoutEndsTheWaitWithItsHRESULT() throws {
        try onUIThread {
            let driver = WinUIDriver()
            let name = State(wrappedValue: "")
            let tree = driver.start(clock: nil, reducesMotion: true) { TextField(name.projectedValue).id("field") }
            defer { if driver.runtime != nil { driver.close() } }
            let field = try XCTUnwrap(tree.root?.first(id: .named("field")))
            driver.didLayOut(Int32(bitPattern: 0x88000fa8))
            driver.didLayOut(0)
            XCTAssertThrowsError(try driver.place(of: field)) {
                XCTAssertTrue(String(describing: $0).contains("0x88000fa8"))
            }
            XCTAssertThrowsError(try driver.focused(field)) {
                XCTAssertTrue(String(describing: $0).contains("XAML layout cycle"))
            }
            driver.close()
            XCTAssertNoThrow(try driver.checkLayout())
        }
    }

    /// A window whose layout never settles is complained of, and the application goes on: WinUI gives up on it with
    /// a layout cycle, which would end the process.
    /// Design: docs/design/platforms/winui/layout.md#a-layout-that-does-not-settle
    func testALayoutThatNeverSettlesIsComplainedOf() throws {
        try onUIThread {
            Complaints.route { complaint in said.withLock { $0.append(complaint.message) } }
            defer { Complaints.route(to: nil) }
            let host = WinUIRuntime.running { VStack { Text("Settled") } }
            host.layOut()

            let stack = try XCTUnwrap(host.views(WinUIStackView.self).first)
            stateui_winui_unsettle(stack.handle)
            let complaint = LayoutComplaint.didNotSettle(on: "Windows")
            host.settle { said.withLock { $0.contains(complaint) } }
            XCTAssertTrue(said.withLock { $0.contains(complaint) }, "complained of")

            host.layOut()
            XCTAssertEqual(host.views(WinUITextView.self).first?.text, "Settled", "the application goes on")
        }
    }

    /// Words come to an editor in a room of no whole pixels - a share of two or three columns, in the grid itself or in
    /// a stack in it - settle: XAML rounds the stack's place, and the editor keeps the width it was measured at.
    func testAnEditorInARoomOfNoWholePixelsSettlesAsWordsCome() throws {
        for (columns, grows, stacked) in [(2, true, true), (2, false, true), (3, true, true), (3, false, false), (2, true, false)] {
            for width in [755.0, 756, 757] {
                try onUIThread {
                    let words = State(wrappedValue: "")
                    let host = WinUIRuntime.running(room: Size(width: width, height: 440)) {
                        Grid {
                            if stacked {
                                VStack { Self.editor(words.projectedValue, grows: grows) }
                            } else {
                                Self.editor(words.projectedValue, grows: grows)
                            }
                        }
                        .columns(columns == 2 ? [.fill, .fill] : [.fill, .fill, .fill])
                    }
                    let place = "\(width) wide, \(columns) columns, \(grows ? "growing" : "stated"), \(stacked ? "in a stack" : "bare")"
                    XCTAssertEqual(host.layOut(), 0, "empty: \(place)")

                    let editor = try XCTUnwrap(host.views(WinUITextEditorView.self).first)
                    editor.type("Words")
                    for _ in 0..<3 {
                        host.step()
                        XCTAssertEqual(host.layOut(), 0, "XAML gave up on the pass: \(place)")
                    }
                }
            }
        }
    }

    /// An editor growing with its words, or of a stated height.
    @ViewBuilder @MainActor
    private static func editor(_ words: Binding<String>, grows: Bool) -> some View {
        if grows { TextEditor(words).growsWithText(true) } else { TextEditor(words).height(90) }
    }
}
