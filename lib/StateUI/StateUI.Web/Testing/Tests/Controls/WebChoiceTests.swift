// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// What the user selects in the browser's own choice controls reaches the tree, and what follows it runs with no
/// other event to carry it. The browser raises the events, so the suite runs it in a browser (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebChoiceTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A page built as a reader's summary - a Grid of a list and its count, filters over it - shows what an
    /// awaiting handler following the selected filter loaded, with no other event after the selection.
    func testAChoiceLoadsWhatAPageShowsWithNoOtherEvent() throws {
        let host = WebRuntime.running {
            SidebarView {
                Text("Menu").pageTitle("Parcels")
            } detail: {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    SummaryPage()
                } destination: { _ in Text("Parcel") }
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        let picker = try XCTUnwrap(host.views(WebPickerView.self).first)
        let count = "[...document.querySelectorAll('.stateui-window *')].find((e) => e.children.length === 0 "
            + "&& e.textContent.startsWith('Parcels: '))?.textContent ?? ''"
        host.settle { (try? WebBrowser.evaluate(count, on: 0)) == "Parcels: 1" }

        try WebBrowser.run("e.selectedIndex = 3; e.dispatchEvent(new Event('input', { bubbles: true })); "
            + "e.dispatchEvent(new Event('change', { bubbles: true }))", on: picker.node)
        for _ in 0..<200 {
            guard (try? WebBrowser.evaluate(count, on: 0)) != "Parcels: 3" else { break }
            WebBrowser.pause()
        }

        XCTAssertEqual(try WebBrowser.evaluate(count, on: 0), "Parcels: 3")
    }

    /// A PICKER'S PADDING YIELDS TO A NARROWER ROOM ALONE: standing free it is as wide as its words and its padding, asked
    /// for its width anew too; in a room narrower than its padding, as wide as its room.
    /// Design: docs/design/platforms/web/look.md#a-fields-padding
    func testAPickersPaddingYieldsToANarrowerRoomAlone() throws {
        let picked = State(wrappedValue: "Ease out")
        let host = WebRuntime.running {
            VStack {
                Picker(["Ease out"], selection: picked.projectedValue).alignment(horizontal: .center)
                Picker(["Ease out"], selection: picked.projectedValue).width(30)
                Picker(["Ease out"], selection: picked.projectedValue).width(0)
            }
        }
        host.settle { host.views(WebPickerView.self).count == 3 }
        let nodes = host.views(WebPickerView.self).map(\.node)
        let read = "(() => { e.style.display = 'none'; e.offsetWidth; e.style.display = ''; const s = getComputedStyle(e); "
            + "return [s.paddingLeft, s.paddingRight, e.getBoundingClientRect().width].map(parseFloat).join(' ') })()"
        let sizes = try nodes.map { (try WebBrowser.evaluate(read, on: $0) ?? "").split(separator: " ").compactMap { Double($0) } }

        XCTAssertEqual(Array(sizes[0].prefix(2)), [12, 34], "its padding whole")
        XCTAssertGreaterThan(sizes[0][2], 46 + 30, "room for its words beside it")
        XCTAssertEqual(sizes[1][2], 30, accuracy: 0.5, "a room narrower than its padding")
        XCTAssertLessThanOrEqual(sizes[2][2], 2, "no room: its border alone")
    }

    /// A picker the tree disables, offered as segments or radio buttons, takes no selection on any value - values it
    /// offers once disabled too.
    func testADisabledPickersValuesStayDisabledAsTheyChange() throws {
        WebRuntime.shared?.finish()
        let more = State(wrappedValue: false)
        let size = State(wrappedValue: "M")
        let host = WebRuntime.running {
            let sizes = more.wrappedValue ? ["S", "M", "L", "XL"] : ["S", "M", "L"]
            VStack {
                Picker(sizes, selection: size.projectedValue).kind(.segmented).isEnabled(false)
                Picker(sizes, selection: size.projectedValue).kind(.radio).isEnabled(false)
            }
        }
        host.step()
        let enabled = "[...document.querySelectorAll('.stateui-segment, .stateui-radio input')].filter((e) => !e.disabled).length"

        more.wrappedValue = true
        host.settle { (try? WebBrowser.number("document.querySelectorAll('.stateui-segment').length", on: 0)) == 4 }

        XCTAssertEqual(try WebBrowser.number("document.querySelectorAll('.stateui-radio input').length", on: 0), 4)
        XCTAssertEqual(try WebBrowser.number(enabled, on: 0), 0, "a value the user can select")
        host.finish()
    }

    /// A caption that changes is written into the choice that stands: the keyboard stays on it.
    func testChangingACaptionKeepsTheFocusedChoice() throws {
        let title = State(wrappedValue: "Inbox (3)")
        let selected = State(wrappedValue: 0)
        let host = WebRuntime.running {
            VStack {
                Picker([0, 1], selection: selected.projectedValue) {
                    $0 == 0
                        ? Label(title.projectedValue, icon: nil)
                        : Label("Sent", icon: .mail)
                }
                .kind(.segmented)
            }
        }
        defer { host.finish() }
        let group = try XCTUnwrap(host.views(WebChoiceGroupView.self).first)
        let focused = "document.activeElement === e.querySelector('button')"
        try WebBrowser.run("e.querySelector('button').focus()", on: group.node)
        XCTAssertTrue(try WebBrowser.truth(focused, on: group.node))

        title.wrappedValue = "Inbox (4)"
        host.settle {
            (try? WebBrowser.truth("e.textContent.includes('Inbox (4)')",
                                   on: group.node)) == true
        }
        XCTAssertTrue(try WebBrowser.truth(focused, on: group.node),
                      "renaming a value removed its keyboard owner")
        XCTAssertEqual(selected.wrappedValue, 0)
    }

    /// Another value replaced leaves the keyboard on the one that stands where it stood.
    func testReplacingAnotherValueKeepsTheFocusedChoice() throws {
        let choices = State(wrappedValue: ["A", "B"])
        let selected = State(wrappedValue: "B")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Picker(choices.wrappedValue, selection: selected.projectedValue).kind(.segmented)
            }
        }
        defer { host.finish() }
        let group = try XCTUnwrap(host.views(WebChoiceGroupView.self).first)
        let focused = "document.activeElement === e.querySelectorAll('button')[1]"
        try WebBrowser.run("e.querySelectorAll('button')[1].focus()", on: group.node)
        XCTAssertTrue(try WebBrowser.truth(focused, on: group.node))

        choices.wrappedValue = ["C", "B"]
        host.settle { (try? WebBrowser.truth("e.textContent.includes('C')", on: group.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(focused, on: group.node), "replacing A took the keyboard from B")
    }

    /// A press begun on one value never chooses the one put in its place meanwhile.
    func testAPressDoesNotChooseAValueReplacedUnderIt() throws {
        let choices = State(wrappedValue: ["A", "B"])
        let selected = State(wrappedValue: "B")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Picker(choices.wrappedValue, selection: selected.projectedValue)
                    .kind(.segmented)
                    .width(320)
            }
        }
        defer { host.finish() }

        let group = try XCTUnwrap(host.views(WebChoiceGroupView.self).first)
        let first = "e.querySelector('.stateui-segment')"
        let x = try XCTUnwrap(WebBrowser.number(
            "\(first).getBoundingClientRect().left + 12", on: group.node))
        let y = try XCTUnwrap(WebBrowser.number(
            "\(first).getBoundingClientRect().top + 12", on: group.node))

        func mouse(_ event: String) {
            WebBrowser.ask([
                ("mouse", .words(event)), ("x", .number(x)), ("y", .number(y))
            ])
        }

        mouse("mousePressed")
        choices.wrappedValue = ["C", "B"]
        let caption = "\(first).textContent.trim()"
        host.settle {
            (try? WebBrowser.evaluate(caption, on: group.node)) == "C"
        }
        XCTAssertEqual(try WebBrowser.evaluate(caption, on: group.node), "C")
        mouse("mouseReleased")
        for _ in 0..<3 { host.step() }

        XCTAssertEqual(selected.wrappedValue, "B",
                       "a press on A chose its replacement C")
    }

    /// THE KEYBOARD STAYS IN THE GROUP as the value holding it is replaced: it comes to the value selected.
    func testReplacingTheFocusedChoiceLeavesTheKeyboardInTheGroup() throws {
        for kind in [PickerKind.segmented, .radio] {
            let choices = State(wrappedValue: ["A", "B", "C"])
            let selected = State(wrappedValue: "C")
            let host = WebRuntime.running(reducesMotion: true) {
                VStack { Picker(choices.wrappedValue, selection: selected.projectedValue).kind(kind) }
            }
            defer { host.finish() }
            let group = try XCTUnwrap(host.views(WebChoiceGroupView.self).first)
            let own = kind == .segmented ? "button" : "input"
            try WebBrowser.run("e.querySelectorAll('\(own)')[0].focus()", on: group.node)

            choices.wrappedValue = ["D", "B", "C"]
            host.settle { (try? WebBrowser.truth("e.textContent.includes('D')", on: group.node)) == true }
            XCTAssertTrue(try WebBrowser.truth("document.activeElement === e.querySelectorAll('\(own)')[2]", on: group.node),
                          "the keyboard left the group with the value, \(kind)")
        }
    }
}

/// A filter a summary chooses.
private enum Range: String, CaseIterable, Hashable {
    case one, two, three
}

/// A summary: a filter, a list of what it loaded and their count, loaded as the page appears and as the filter
/// changes.
private struct SummaryPage: View {
    @State private var range = Range.one
    @State private var parcels: [Int] = []

    @Environment(\.application) private var application

    var body: some View {
        Grid {
            HStack { Picker(Range.allCases, selection: $range) { $0.rawValue }.width(200) }
            ItemsView(parcels) { Text("Parcel \($0)") }.gridRow(1)
            Text("Parcels: \(parcels.count)").gridRow(2)
        }
        .rows(.automatic, .fill, .automatic)
        .toolbar { Button("Report").shows(.textAndIcon) }
        .pageTitle("Summary")
        .onAppearing(policy: .cancelPrevious) { await load() }
        .onChanged(range, policy: .cancelPrevious) { await load() }
    }

    private func load() async {
        _ = try? await application.send(HTTPRequest("stateui-web.css"))
        parcels = Array(0..<(Range.allCases.firstIndex(of: range)! + 1))
    }
}
