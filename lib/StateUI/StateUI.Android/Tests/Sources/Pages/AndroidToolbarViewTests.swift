// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import CStateUIAndroid
import XCTest

/// A page of an editor: words, a toolbar whose items a state takes away, words under it.
private struct EditorPage: View {
    let holds: State<Bool>
    let heard: Received<String>

    var body: some View {
        VStack {
            Text("Above")
            Toolbar {
                if holds.wrappedValue {
                    Button("Bold") { heard.values.append("bold") }.id("bold")
                    Button("Clear") { heard.values.append("clear") }.id("clear").placement(at: .overflow)
                }
            }
            .barBackground(.color(.navy))
            Text("Below")
        }
        .spacing(10)
    }
}

/// A toolbar on a red background of its view's own, given a bar's navy ground on demand.
private struct GroundPage: View {
    let painted: State<Bool>

    var body: some View {
        VStack {
            if painted.wrappedValue {
                Toolbar { Button("Bold") {} }.id("bar").background(Color(hex: 0xFF0000)).barBackground(.color(.navy))
            } else {
                Toolbar { Button("Bold") {} }.id("bar").background(Color(hex: 0xFF0000))
            }
        }
    }
}

/// A toolbar standing in content is Android's toolbar - the bar a page's foot stands - as a view its layout
/// measures: as wide as its room and as tall as Android's bar, its own actions on it, no room while it holds none.
/// Design: docs/design/platforms/android/pages.md#a-toolbar-standing-in-content
final class AndroidToolbarViewTests: XCTestCase {
    static var allTests: [(String, (AndroidToolbarViewTests) -> () throws -> Void)] {
        [
            ("testTheToolbarAndItsContextMenuKeepTheirOwnActions", testTheToolbarAndItsContextMenuKeepTheirOwnActions),
            ("testItStandsInItsLayoutAsWideAsItsRoom", testItStandsInItsLayoutAsWideAsItsRoom),
            ("testHoldingNothingItTakesNoRoomAndItsItemsComeBack", testHoldingNothingItTakesNoRoomAndItsItemsComeBack),
            ("testABarsGroundStandsOverItsViewsBackground", testABarsGroundStandsOverItsViewsBackground),
        ]
    }

    @MainActor
    private static func running() -> (host: AndroidRuntime, holds: State<Bool>, heard: Received<String>) {
        let (holds, heard) = (State(wrappedValue: true), Received<String>())
        let host = AndroidRuntime.running(reducesMotion: true) { EditorPage(holds: holds, heard: heard) }
        host.layOut()
        return (host, holds, heard)
    }

    /// IT STANDS IN ITS LAYOUT AS WIDE AS ITS ROOM AND AS TALL AS ANDROID'S BAR, between the words above it and
    /// below; it holds its own actions - one on the bar, one behind its overflow - and is painted as it says.
    func testItStandsInItsLayoutAsWideAsItsRoom() throws {
        try onMainActor {
            let (host, _, _) = Self.running()
            let bar = try XCTUnwrap(host.views(AndroidBarView.self).first { $0.standsInContent })
            let texts = host.views(AndroidTextView.self)
            let room = try XCTUnwrap(host.views(AndroidStackView.self).first)

            XCTAssertEqual(bar.frame.width, room.frame.width, "as wide as its room")
            XCTAssertGreaterThan(bar.frame.height, 0)
            XCTAssertEqual(texts.count, 2)
            XCTAssertLessThanOrEqual(texts[0].frame.y + texts[0].frame.height, bar.frame.y, "under the words above it")
            XCTAssertGreaterThanOrEqual(texts[1].frame.y, bar.frame.y + bar.frame.height, "over the words below it")
            XCTAssertTrue(bar.isShown)
            XCTAssertEqual(bar.items.map(\.id), [.named("bold"), .named("clear")])
            XCTAssertEqual(bar.content.background, Color.navy.memberValue)
            XCTAssertNil(bar.content.title, "a toolbar holds no title")
        }
    }

    /// HOLDING NOTHING IT TAKES NO ROOM, and its items given back stand again.
    func testHoldingNothingItTakesNoRoomAndItsItemsComeBack() throws {
        try onMainActor {
            let (host, holds, _) = Self.running()
            let bar = try XCTUnwrap(host.views(AndroidBarView.self).first { $0.standsInContent })
            let tall = bar.frame.height
            let texts = host.views(AndroidTextView.self)
            let spacing = bar.frame.y - (texts[0].frame.y + texts[0].frame.height)

            holds.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertFalse(bar.isShown, "holding nothing, it stands not shown")
            // The words under it stand one spacing from the words above it, as beside any view hidden.
            let gap = { texts[1].frame.y - (texts[0].frame.y + texts[0].frame.height) }
            host.settle { gap() == spacing }
            XCTAssertGreaterThan(spacing, 0)
            XCTAssertEqual(gap(), spacing, "no room and no spacing of its own")

            holds.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertEqual(bar.frame.height, tall)
            XCTAssertEqual(bar.items.count, 2)
        }
    }

    /// A BAR'S GROUND STANDS WHILE IT IS GIVEN ONE, ITS VIEW'S OWN BACKGROUND WHERE IT IS NOT - both are the one
    /// view's background, whichever was written last.
    func testABarsGroundStandsOverItsViewsBackground() throws {
        try onMainActor {
            let painted = State(wrappedValue: false)
            let host = AndroidRuntime.running(reducesMotion: true) { GroundPage(painted: painted) }
            host.layOut()
            let bar = try XCTUnwrap(host.views(AndroidBarView.self).first { $0.standsInContent })
            // A point at the bar's start, where no action stands.
            let ground = { bar.pixels(at: [(x: 12, y: bar.frame.height / 2)]) }
            XCTAssertEqual(ground(), [0xFFFF_0000], "its view's background")

            painted.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertTrue(host.views(AndroidBarView.self).first { $0.standsInContent } === bar, "the same bar")
            XCTAssertEqual(ground(), [0xFF00_0080], "the bar's ground over it")

            painted.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertEqual(ground(), [0xFFFF_0000], "the background again")
        }
    }

    /// A toolbar in content and its context menu each run their own actions, whichever opened last.
    func testTheToolbarAndItsContextMenuKeepTheirOwnActions() throws {
        try onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running(reducesMotion: true) {
                Toolbar {
                    Button("Save") { heard.values.append("save") }
                }
                .contextMenu {
                    Button("Copy") { heard.values.append("copy") }
                    Button("Delete") { heard.values.append("delete") }
                }
            }
            defer { host.finish() }
            host.layOut()
            let bar = try XCTUnwrap(
                host.views(AndroidBarView.self).first { $0.standsInContent })
            let actions = JavaObject(try XCTUnwrap(
                Java.callObject(bar.reference, TestMenus.getMenu)))
            let context = TestMenus.empty()
            bar.opensMenu(context.reference)
            XCTAssertEqual(TestMenus.describe(context), "Copy, Delete")

            XCTAssertTrue(TestMenus.choose(actions, "Save"))
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, ["save"],
                           "the bar ran a context-menu command")
        }
    }
}
