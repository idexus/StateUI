// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A toggle's words stand beside it in its `<label>`, so they name it and a click on them turns it. The browser lays
/// out, so the suite runs it in a browser (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebToggleTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A switch's words stand at its start and the switch at its end; a check box's after its box; and a click on
    /// a switch's words turns it.
    func testATogglesWordsStandBesideIt() throws {
        let on = State(wrappedValue: false)
        let host = WebRuntime.running {
            VStack {
                Toggle("Wi-Fi", isOn: on.projectedValue).kind(.switch).width(300)
                Toggle("agree", isOn: true).kind(.checkbox).textCase(.uppercase).width(300)
            }
            .alignment(horizontal: .start)
        }
        let toggles = host.views(WebToggleView.self)
        XCTAssertEqual(toggles.count, 2)
        guard toggles.count == 2 else { return }
        let (toggle, box) = (toggles[0], toggles[1])
        host.settle { (try? Self.place(of: "input", in: toggle)) ?? 0 > 0.5 }

        XCTAssertEqual(try WebBrowser.evaluate("e.textContent", on: toggle.node), "Wi-Fi")
        XCTAssertEqual(try WebBrowser.evaluate("e.textContent", on: box.node), "AGREE")
        XCTAssertGreaterThan(try Self.place(of: "input", in: toggle), 0.8, "the switch at the end")
        XCTAssertLessThan(try Self.place(of: "span", in: toggle), 0.5, "the words from the start")
        XCTAssertLessThan(try Self.place(of: "input", in: box), 0.2, "the box at the start")
        XCTAssertEqual(
            try WebBrowser.evaluate("e.querySelector('input').labels[0].textContent", on: toggle.node), "Wi-Fi",
            "the words label the switch")

        _ = try WebBrowser.evaluate("(e.querySelector('span').click(), null)", on: toggle.node)
        host.settle { on.wrappedValue }
        XCTAssertTrue(on.wrappedValue, "a click on the words turns it")
    }

    /// A toggle's button given a background stands in it alone, on as off - no tint filling it while on, its words in
    /// their own color: what the tree paints is its face; one given none wears its tint while on.
    func testAToggleButtonGivenABackgroundStandsInItAloneWhileOn() throws {
        let (red, blue) = (Color(hex: 0xFF0000), Color(hex: 0x0000FF))
        let host = WebRuntime.running {
            VStack {
                Toggle("On", isOn: true).kind(.button).tint(blue).background(red)
                Toggle("On", isOn: false).kind(.button).tint(blue).background(red)
                Toggle("On", isOn: true).kind(.button).tint(blue)
            }
            .alignment(horizontal: .start)
        }
        let buttons = host.views(WebToggleButtonView.self)
        XCTAssertEqual(buttons.count, 3)
        guard buttons.count == 3 else { return }
        let look = "((s) => s.backgroundColor + ' ' + s.color)(getComputedStyle(e))"
        let ground = "getComputedStyle(e).backgroundColor"
        host.settle { (try? WebBrowser.evaluate(ground, on: buttons[0].node)) == "rgb(255, 0, 0)" }

        XCTAssertEqual(try WebBrowser.evaluate(ground, on: buttons[0].node), "rgb(255, 0, 0)", "on, its box alone")
        XCTAssertEqual(
            try WebBrowser.evaluate(look, on: buttons[0].node), try WebBrowser.evaluate(look, on: buttons[1].node),
            "on as off: its words in their own color")
        XCTAssertEqual(try WebBrowser.evaluate(ground, on: buttons[2].node), "rgb(0, 0, 255)", "the tint while on")
    }

    /// A toggle's button draws its picture in its words' color, as a button does.
    func testAToggleButtonsPictureStandsInItsWordsColor() throws {
        let host = WebRuntime.running {
            VStack {
                Toggle(isOn: false) { Label("Settings", icon: .settings) }.kind(.button).shows(.iconOnly)
                    .textColor(Color(hex: 0xFF0000)).background(.transparent)
            }
            .alignment(horizontal: .start)
        }
        let button = try XCTUnwrap(host.views(WebToggleButtonView.self).first)
        let picture = "getComputedStyle(e.querySelector('img')).backgroundColor"
        host.settle { (try? WebBrowser.evaluate(picture, on: button.node)) == "rgb(255, 0, 0)" }

        XCTAssertEqual(try WebBrowser.evaluate(picture, on: button.node), "rgb(255, 0, 0)", "the picture in the words' red")
    }

    /// A toggle is the Web's own for a setting - a check box - where it says no form, and a switch where it says so;
    /// another form makes it anew on its state, its words kept.
    func testAToggleIsACheckBoxWhereUnsaidAndAnotherFormIsMadeAnew() throws {
        XCTAssertEqual(WebRealization.platformToggle, .checkbox)
        let on = State(wrappedValue: true)
        let form = State<ToggleKind?>(wrappedValue: nil)
        let host = WebRuntime.running {
            VStack {
                if let kind = form.wrappedValue {
                    Toggle("Wi-Fi", isOn: on.projectedValue).kind(kind).id("t")
                } else {
                    Toggle("Wi-Fi", isOn: on.projectedValue).id("t")
                }
            }
        }
        let role = "e.querySelector('input').getAttribute('role') ?? 'none'"
        let unsaid = try XCTUnwrap(host.views(WebToggleView.self).first)
        XCTAssertEqual(try WebBrowser.evaluate(role, on: unsaid.node), "none", "unsaid, a check box")

        form.wrappedValue = .switch
        host.settle { host.views(WebToggleView.self).first !== unsaid }
        let made = try XCTUnwrap(host.views(WebToggleView.self).first)
        XCTAssertFalse(made === unsaid, "made anew")
        XCTAssertEqual(try WebBrowser.evaluate(role, on: made.node), "switch")
        XCTAssertEqual(try WebBrowser.evaluate("e.textContent", on: made.node), "Wi-Fi", "its words kept")
        XCTAssertTrue(try WebBrowser.truth("e.querySelector('input').checked", on: made.node), "on its state")
    }

    /// Right to left, a switch's words stand at its start on the right and the switch at its end on the left.
    func testASwitchsWordsMirrorRightToLeft() throws {
        let host = WebRuntime.running {
            VStack { Toggle("Wi-Fi", isOn: false).kind(.switch).width(300) }
                .layoutDirection(.rightToLeft)
                .alignment(horizontal: .start)
        }
        let toggle = try XCTUnwrap(host.views(WebToggleView.self).first)
        host.settle { (try? Self.place(of: "input", in: toggle)) ?? 1 < 0.5 }

        XCTAssertLessThan(try Self.place(of: "input", in: toggle), 0.2, "the switch at the end, on the left")
        XCTAssertGreaterThan(try Self.place(of: "span", in: toggle), 0.5, "the words from the start, on the right")
    }

    /// Where `part` stands across the toggle's label, as a part of its width: its middle.
    private static func place(of part: String, in view: WebToggleView) throws -> Double {
        try WebBrowser.number("""
            ((r, p) => (p.left - r.left + p.width / 2) / r.width)(\
            e.getBoundingClientRect(), e.querySelector('\(part)').getBoundingClientRect())
            """, on: view.node) ?? -1
    }

    /// A toggle's own name for a screen reader is the author's: turning it, which shows its other picture, names it no other.
    func testTurningKeepsTheNameItsAuthorGave() throws {
        let on = State(wrappedValue: false)
        let host = WebRuntime.running {
            VStack {
                Toggle(isOn: on.projectedValue) { Label("Lock", icon: on.wrappedValue ? .lock : .unlock) }
                    .kind(.button).shows(.iconOnly).accessibilityLabel("Lock this document")
                Toggle(isOn: true) { Label("Mute", icon: .heart) }.kind(.button).shows(.iconOnly)
                Toggle(isOn: true) { Label("Bold", icon: nil) }.kind(.button)
            }
        }
        defer { host.finish() }
        let buttons = host.views(WebToggleButtonView.self)
        let names = { try buttons.map { try WebBrowser.evaluate("e.getAttribute('aria-label')", on: $0.node) } }
        let named = try names()
        XCTAssertEqual(Array(named.prefix(2)), ["Lock this document", "Mute"])
        try WebBrowser.run("e.click()", on: buttons[0].node)
        host.settle { on.wrappedValue }
        XCTAssertTrue(on.wrappedValue)
        XCTAssertEqual(try names(), named, "turned")
    }
}
