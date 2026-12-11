// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

final class WinUIButtonViewTests: XCTestCase {
    /// A button styled by the application wears its fill, its words' color and its rounded corners; the corner
    /// outside the rounding shows nothing of it.
    func testAButtonWearsItsFillWordsAndCorners() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("Go")
                        .background(Color(hex: 0x512BD4))
                        .textColor(Color(hex: 0xFFFFFF))
                        .shape(.roundedRectangle(10))
                        .padding(horizontal: 16, vertical: 11)
                        .width(120)
                        .height(40)
                        .horizontalAlignment(.start)
                }
            }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)

            XCTAssertEqual(button.pixels(at: [(60, 3), (0.5, 0.5)]), [0xFF51_2BD4, 0], "the fill, a corner cut")
        }
    }

    /// A toggle's button given a background stands in it alone, on as off - no tint filling it while on, its words
    /// the theme's as off: what the tree paints is its face; one given none wears its tint while on (WinUITintTests).
    func testAToggleButtonGivenABackgroundStandsInItAloneWhileOn() {
        onUIThread {
            let (red, blue) = (Color(hex: 0xFF0000), Color(hex: 0x0000FF))
            let host = WinUIRuntime.running {
                VStack {
                    Toggle("On", isOn: true).kind(.button).tint(blue).background(red)
                    Toggle("On", isOn: false).kind(.button).tint(blue).background(red)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let buttons = host.views(WinUIToggleButtonView.self)
            XCTAssertEqual(buttons.count, 2)
            host.settle { buttons.allSatisfy { $0.pixels(at: [(4, 16)]) == [0xFFFF_0000] } }

            XCTAssertEqual(buttons[0].pixels(at: [(4, 16)]), [0xFFFF_0000], "on, its box alone - no tint over it")
            XCTAssertEqual(Self.grid(of: buttons[0]), Self.grid(of: buttons[1]), "on as off: its words the theme's")
        }
    }

    /// A toggle's button draws its picture in its words' color, as a button does.
    func testAToggleButtonsPictureStandsInItsWordsColor() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Toggle("Settings", isOn: false).kind(.button).icon(.settings).shows(.iconOnly)
                        .textColor(Color(hex: 0xFF0000)).background(.transparent)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let toggle = host.views(WinUIToggleButtonView.self)
            XCTAssertEqual(toggle.count, 1)
            guard let button = toggle.first else { return }
            host.settle { Self.grid(of: button).contains { Self.reddish($0) } }
            XCTAssertTrue(Self.grid(of: button).contains { Self.reddish($0) }, "the picture in the words' red")
        }
    }

    /// Whether `argb` is red, its edges' blending allowed.
    private static func reddish(_ argb: UInt32) -> Bool {
        (argb >> 16) & 0xFF > 0xC0 && (argb >> 8) & 0xFF < 0x40 && argb & 0xFF < 0x40
    }

    /// The colors of `view` at seven by seven points spread over it.
    @MainActor
    private static func grid(of view: WinUIView) -> [UInt32] {
        let (_, _, width, height) = view.frame
        return view.pixels(at: (1..<8).flatMap { across in
            (1..<8).map { down in (width * Double(across) / 8, height * Double(down) / 8) }
        })
    }

    /// A fill and words' color the tree changes after the button is drawn stand under the pointer too, the fill a
    /// little fainter: the template takes those states' brushes from the button's own resources as they are now.
    func testAColorChangedLaterStandsUnderThePointer() throws {
        try onUIThread {
            let blue = State(wrappedValue: false)
            let host = WinUIRuntime.running {
                VStack {
                    Button("Go")
                        .background(Color(hex: blue.wrappedValue ? 0x0000FF : 0xFF0000))
                        .textColor(Color(hex: blue.wrappedValue ? 0x00FF00 : 0xFFFF00))
                        .lineWidth(0)
                        .width(120)
                        .height(40)
                        .horizontalAlignment(.start)
                }
            }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            host.settle { button.pixels(at: [(60, 3)]) == [0xFFFF_0000] }

            blue.wrappedValue = true
            host.settle { button.pixels(at: [(60, 3)]) == [0xFF00_00FF] }
            XCTAssertTrue(stateui_winui_go_to_state(button.handle, "PointerOver"))
            host.layOut()
            let fill = button.pixels(at: [(60, 3)])[0]
            XCTAssertNotEqual(fill, 0xFF00_00FF, "drawn fainter under the pointer")
            XCTAssertTrue(fill & 0xFF > 0 && (fill >> 16) & 0xFF == 0, "blue under the pointer: \(String(fill, radix: 16))")
        }
    }

    /// A destructive action's words stand in the theme's critical color where the tree colors them not; a color
    /// the tree states wins.
    func testADestructiveButtonsWordsStandInTheCriticalColor() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("Delete").role(.destructive).width(120).height(40).horizontalAlignment(.start)
                    Button("Delete").role(.destructive).textColor(Color(hex: 0x0000FF))
                        .width(120).height(40).horizontalAlignment(.start)
                }
            }
            let buttons = host.views(WinUIButtonView.self)
            XCTAssertEqual(buttons.count, 2)
            let reddish = { (button: WinUIButtonView) in
                button.pixels(at: (0..<120).map { (Double($0), 20) }).contains { pixel in
                    let (red, green, blue) = ((pixel >> 16) & 0xFF, (pixel >> 8) & 0xFF, pixel & 0xFF)
                    return pixel >> 24 > 0x80 && red > green + 60 && red > blue + 40
                }
            }
            host.settle { reddish(buttons[0]) }
            XCTAssertTrue(reddish(buttons[0]), "its words in the critical color")
            XCTAssertTrue(buttons[0].isCritical)
            XCTAssertFalse(reddish(buttons[1]), "the tree's color wins")
        }
    }

    /// A destructive action drawn as a link stands in the theme's critical color too, not a link's own: the mark
    /// stands in the keys a link's style reads.
    func testADestructiveLinksWordsStandInTheCriticalColor() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("Delete").kind(.link).role(.destructive).horizontalAlignment(.start)
                    Button("Open").kind(.link).horizontalAlignment(.start)
                }
            }
            let links = host.views(WinUIButtonView.self)
            XCTAssertEqual(links.map(\.kind), [.link, .link])
            guard links.count == 2 else { return }
            host.settle { links[0].isCritical && !Self.words(of: links[1]).isEmpty }
            for _ in 0..<30 { host.step() }
            let (critical, plain) = (Self.words(of: links[0]), Self.words(of: links[1]))
            XCTAssertTrue(links[0].isCritical, "marked destructive")
            XCTAssertFalse(plain.isEmpty, "a link's own color read")
            XCTAssertNotEqual(critical, plain, "not a link's own color")
            let argb = UInt32(critical.dropFirst(), radix: 16) ?? 0
            let (red, green, blue) = ((argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF)
            XCTAssertTrue(red > green + 60 && red > blue + 40, "in the critical color: \(critical)")
        }
    }

    /// A button is named by its words, alone or beside a picture: its content is a text block, not the words.
    func testAButtonIsNamedByItsWords() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("Go")
                    Button("Send").icon("test_wide.png").iconSide(.end)
                }
            }
            let buttons = host.views(WinUIButtonView.self)
            XCTAssertEqual(buttons.map(\.automationWords.name), ["Go", "Send"])
        }
    }

    /// A picture beside a button's words stands at its own size - an SVG at the size it declares, which WinUI takes
    /// for thousands of pixels - so the button stays a button's size.
    func testAPictureBesideTheWordsStandsAtItsOwnSize() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack { Button("Go").icon("test_wide.png").horizontalAlignment(.start) }
            }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            host.settle { button.frame.width > 0 }
            XCTAssertLessThan(button.frame.width, 150, "\(button.frame)")
            XCTAssertLessThan(button.frame.height, 60, "\(button.frame)")
        }
    }

    /// A picture standing alone stands at its own size where the tree states none: the button stays a button's size,
    /// however much room its layout offers.
    func testAPictureAloneStandsAtItsOwnSize() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack { Button("Go").icon("test_wide.png").shows(.iconOnly).horizontalAlignment(.start) }
            }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            host.settle { button.frame.width > 0 }
            XCTAssertLessThan(button.frame.width, 150, "\(button.frame)")
            XCTAssertLessThan(button.frame.height, 60, "\(button.frame)")
        }
    }

    /// A button placed lower than the picture beside its words shows its words whole: the picture stands no taller
    /// than the room the place leaves it. WinUI arranges a button at no less than it measured, and StateUI measures
    /// it with no bound on its height.
    func testAButtonLowerThanItsPictureShowsItsWordsWhole() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("Go").icon("test_wide.png").font(.size(6)).padding(horizontal: 4, vertical: 0).height(12).horizontalAlignment(.start)
                }
            }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            host.settle { (Double(Self.read(button, "captionBottom")) ?? 99) <= 12 }
            XCTAssertLessThanOrEqual(Double(Self.read(button, "captionBottom")) ?? 99, 12, "the words' bottom")
        }
    }

    /// A button's words spaced wider stand wider: the room between its letters reaches the words its template draws.
    func testAButtonsLettersSpacedWiderMakeItWider() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("Spaced").horizontalAlignment(.start)
                    Button("Spaced").letterSpacing(6).horizontalAlignment(.start)
                }
            }
            let buttons = host.views(WinUIButtonView.self)
            XCTAssertEqual(buttons.count, 2)
            let (plain, spaced) = (buttons[0].measure(width: nil, height: nil), buttons[1].measure(width: nil, height: nil))
            XCTAssertGreaterThanOrEqual(spaced.width - plain.width, 30, "six letters, each six wider")
        }
    }

    /// An oval button's own border and corners stand none: the oval its background draws is its only outline, no
    /// capsule over it.
    func testAnOvalButtonWearsNoBorderOrCornersOfItsOwn() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button().shape(.ellipse).stroke(.red).lineWidth(2).width(60).height(40).horizontalAlignment(.start)
                }
            }
            let button = host.views(WinUIButtonView.self)[0]
            host.settle { Self.read(button, "borderThickness").hasPrefix("0") }
            XCTAssertTrue(Self.read(button, "borderThickness").hasPrefix("0"), Self.read(button, "borderThickness"))
            XCTAssertTrue(Self.read(button, "cornerRadius").hasPrefix("0"), Self.read(button, "cornerRadius"))
        }
    }

    /// An outline nought wide is none at all, WinUI's own frame neither; a button nothing outlines keeps WinUI's.
    func testAnOutlineNoughtWideTakesWinUIsOwnFrameAway() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("Own").background(.transparent).width(120).height(40).horizontalAlignment(.start)
                    Button("Plain").background(.transparent).lineWidth(0).width(120).height(40).horizontalAlignment(.start)
                }
            }
            let buttons = host.views(WinUIButtonView.self)
            let (own, plain) = (buttons[0], buttons[1])
            host.settle { Self.read(plain, "borderThickness").hasPrefix("0") }
            XCTAssertTrue(Self.read(plain, "borderThickness").hasPrefix("0"), Self.read(plain, "borderThickness"))
            XCTAssertFalse(Self.read(own, "borderThickness").hasPrefix("0"), "WinUI's own: \(Self.read(own, "borderThickness"))")
        }
    }

    @MainActor private static func read(_ view: WinUIView, _ what: String) -> String {
        WinUIStrings.read { stateui_winui_read(view.handle, what, $0, $1) }
    }

    /// A picture alone fills its button as its aspect says - fitted whole, or covering it - and is cut at the
    /// button's edge: nothing of it stands beside the button.
    func testAPictureAloneFillsItsButtonAsItsAspectSays() throws {
        try onUIThread {
            for (aspect, drawn, empty) in [
                (ContentMode.fit, [(20.0, 20.0)], [(20.0, 5.0), (60.0, 20.0)]),
                (ContentMode.fill, [(20.0, 5.0), (20.0, 35.0), (2.0, 20.0)], [(60.0, 20.0)]),
            ] {
                let host = WinUIRuntime.running {
                    HStack {
                        Button().icon("test_wide.png")
                            .contentMode(aspect)
                            .background(.transparent)
                            .lineWidth(0)
                            .padding(horizontal: 0, vertical: 0)
                            .width(40)
                            .height(40)
                        Text("").width(40).height(40)
                    }
                    .spacing(0)
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                let row = try XCTUnwrap(host.views(WinUIStackView.self).first)
                host.settle { row.pixels(at: drawn).allSatisfy { $0 == 0xFF33_6699 } }
                XCTAssertEqual(row.pixels(at: drawn), drawn.map { _ in 0xFF33_6699 }, "\(aspect): the picture")
                XCTAssertEqual(row.pixels(at: empty), empty.map { _ in 0 }, "\(aspect): nothing of it")
            }
        }
    }

    /// A button nothing styles is WinUI's own: the platform's fill, not the application's.
    func testAButtonNothingStylesIsWinUIsOwn() throws {
        try onUIThread {
            let host = WinUIRuntime.running { VStack { Button("Plain").width(120).height(40).horizontalAlignment(.start) } }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)

            XCTAssertNotEqual(button.pixels(at: [(60, 3)]), [0xFF51_2BD4])
            XCTAssertNotEqual(button.pixels(at: [(60, 3)]), [0], "WinUI fills its own button")
        }
    }

    /// A button wearing a words color fades as the platform's buttons do once it cannot be chosen - made so by a
    /// state too, its color written again or taken away while it cannot be - and shows its color when it can again:
    /// a panel's tools wear the platform's words color, which a theme writes anew.
    func testAColoredButtonFadesWhileItCannotBeChosen() {
        onUIThread {
            let color = State(wrappedValue: Color(hex: 0xFF0000))
            let colored = State(wrappedValue: true)
            let enabled = State(wrappedValue: false)
            let host = WinUIRuntime.running {
                VStack {
                    Button("Plain").isEnabled(false)
                    Button("Keep").textColor(color.wrappedValue)
                    if colored.wrappedValue {
                        Button("Restore").textColor(color.wrappedValue).isEnabled(enabled.wrappedValue).id("restore")
                    } else {
                        Button("Restore").isEnabled(enabled.wrappedValue).id("restore")
                    }
                }
            }
            let buttons = host.views(WinUIButtonView.self)
            XCTAssertEqual(buttons.count, 3)
            guard buttons.count == 3 else { return }
            let shown = { (faded: Self.words(of: buttons[0]), chosen: Self.words(of: buttons[1]), restore: Self.words(of: buttons[2])) }
            @MainActor func turn(_ edit: () -> Void, until done: @escaping () -> Bool) {
                edit()
                host.settle(until: done)
                for _ in 0..<30 { host.step() }
            }
            host.settle { !shown().restore.isEmpty }
            XCTAssertEqual(shown().chosen, "#FFFF0000", "the color written")
            XCTAssertEqual(shown().restore, shown().faded, "created faded: \(shown())")

            turn({ color.wrappedValue = Color(hex: 0x00FF00) }, until: { shown().chosen == "#FF00FF00" })
            XCTAssertEqual(shown().restore, shown().faded, "faded, its color written again: \(shown())")

            turn({ enabled.wrappedValue = true }, until: { shown().restore != shown().faded })
            XCTAssertEqual(shown().restore, "#FF00FF00", "its color again once it can be chosen")

            turn({ enabled.wrappedValue = false }, until: { shown().restore == shown().faded })
            XCTAssertEqual(shown().restore, shown().faded, "faded by a state: \(shown())")

            turn({ colored.wrappedValue = false }, until: { true })
            XCTAssertEqual(shown().restore, shown().faded, "faded, its color taken away: \(shown())")

            turn({ colored.wrappedValue = true; color.wrappedValue = Color(hex: 0x0000FF) }, until: { shown().chosen == "#FF0000FF" })
            XCTAssertEqual(shown().restore, shown().faded, "faded, its color given again: \(shown())")
            turn({ enabled.wrappedValue = true }, until: { shown().restore != shown().faded })
            XCTAssertEqual(shown().restore, "#FF0000FF", "its color given while it could not be chosen")
        }
    }

    /// A link wearing a words color fades as the platform's links do while it cannot be chosen - its color written
    /// again meanwhile - shows its color once it can, and keeps it under the pointer: its style and its template read
    /// keys of its own, which the color stands in.
    func testAColoredLinkFadesWhileItCannotBeChosen() {
        onUIThread {
            let color = State(wrappedValue: Color(hex: 0xFF0000))
            let enabled = State(wrappedValue: false)
            let host = WinUIRuntime.running {
                VStack {
                    Link("Plain", address: "https://example.com").isEnabled(false)
                    Link("Keep", address: "https://example.com").textColor(color.wrappedValue)
                    Link("Restore", address: "https://example.com").textColor(color.wrappedValue)
                        .isEnabled(enabled.wrappedValue)
                }
            }
            let links = host.views(WinUIButtonView.self)
            XCTAssertEqual(links.map(\.kind), [.link, .link, .link])
            guard links.count == 3 else { return }
            let shown = { (faded: Self.words(of: links[0]), chosen: Self.words(of: links[1]), restore: Self.words(of: links[2])) }
            host.settle { !shown().restore.isEmpty }
            for _ in 0..<30 { host.step() }
            XCTAssertEqual(shown().chosen, "#FFFF0000", "the color written")
            XCTAssertEqual(shown().restore, shown().faded, "created faded: \(shown())")

            color.wrappedValue = Color(hex: 0x00FF00)
            host.settle { shown().chosen == "#FF00FF00" }
            for _ in 0..<30 { host.step() }
            XCTAssertEqual(shown().restore, shown().faded, "faded, its color written again: \(shown())")

            enabled.wrappedValue = true
            host.settle { shown().restore != shown().faded }
            XCTAssertEqual(shown().restore, "#FF00FF00", "its color once it can be chosen")

            XCTAssertTrue(stateui_winui_go_to_state(links[1].handle, "PointerOver"))
            host.layOut()
            XCTAssertEqual(shown().chosen, "#FF00FF00", "its color under the pointer, not the theme's")
        }
    }

    /// A colored button opening a menu - on its click, or on its arrow beside its own click - fades as the platform's
    /// of its kind do, its color written again while it cannot be chosen.
    func testAColoredMenuButtonFadesWhileItCannotBeChosen() {
        onUIThread {
            let color = State(wrappedValue: Color(hex: 0xFF0000))
            let host = WinUIRuntime.running {
                VStack {
                    Menu("More") { Button("One") }.isEnabled(false)
                    Menu("More") { Button("One") }.textColor(color.wrappedValue).isEnabled(false)
                    Button("Save") {}.isEnabled(false).menu { Button("Save as") }
                    Button("Save") {}.textColor(color.wrappedValue).isEnabled(false).menu { Button("Save as") }
                }
            }
            let buttons = host.views(WinUIButtonView.self)
            XCTAssertEqual(buttons.count, 4)
            guard buttons.count == 4 else { return }
            let shown = { buttons.map { Self.words(of: $0) } }
            host.settle { !shown().contains("") }
            XCTAssertEqual(shown()[1], shown()[0], "a menu's button created faded: \(shown())")
            XCTAssertEqual(shown()[3], shown()[2], "a split button created faded: \(shown())")

            color.wrappedValue = Color(hex: 0x00FF00)
            for _ in 0..<30 { host.step() }
            XCTAssertEqual(shown()[1], shown()[0], "a menu's button faded, its color written again: \(shown())")
            XCTAssertEqual(shown()[3], shown()[2], "a split button faded, its color written again: \(shown())")
        }
    }

    /// The window's main action wears a color written for it at rest and fades as the platform's main action does
    /// once it cannot be chosen - its role given before its color or after.
    func testAColoredMainActionWearsItsColorAndFades() {
        onUIThread {
            let main = State(wrappedValue: false)
            let color = State(wrappedValue: Color(hex: 0xFF0000))
            let enabled = State(wrappedValue: true)
            let host = WinUIRuntime.running {
                VStack {
                    Button("Plain").role(.primary).isEnabled(false)
                    Button("Save").textColor(color.wrappedValue).role(main.wrappedValue ? .primary : .normal)
                        .isEnabled(enabled.wrappedValue)
                }
            }
            let buttons = host.views(WinUIButtonView.self)
            XCTAssertEqual(buttons.count, 2)
            guard buttons.count == 2 else { return }
            let shown = { (faded: Self.words(of: buttons[0]), save: Self.words(of: buttons[1])) }
            host.settle { !shown().save.isEmpty }
            XCTAssertEqual(shown().save, "#FFFF0000", "colored before its role")

            main.wrappedValue = true
            for _ in 0..<30 { host.step() }
            XCTAssertEqual(shown().save, "#FFFF0000", "its color kept as it becomes the main action")
            enabled.wrappedValue = false
            host.settle { shown().save == shown().faded }
            XCTAssertEqual(shown().save, shown().faded, "faded as the main action: \(shown())")

            color.wrappedValue = Color(hex: 0x00FF00)
            for _ in 0..<30 { host.step() }
            XCTAssertEqual(shown().save, shown().faded, "faded, its color written again: \(shown())")
            enabled.wrappedValue = true
            host.settle { shown().save != shown().faded }
            XCTAssertEqual(shown().save, "#FF00FF00", "its color written after its role")
        }
    }

    /// A button drawn in the application's fill and outline fades as the platform's buttons do once it cannot be
    /// chosen - its look written again while it cannot be, too - as its twin whose look was never written again.
    func testAFilledButtonFadesWhileItCannotBeChosen() {
        onUIThread {
            let fill = State(wrappedValue: Color(hex: 0xFF0000))
            let host = WinUIRuntime.running {
                VStack {
                    Self.everyKind(in: Color(hex: 0xFF0000))
                    Self.everyKind(in: fill.wrappedValue)
                }
            }
            let buttons = host.views(WinUIButtonView.self)
            XCTAssertEqual(buttons.count, 8)
            guard buttons.count == 8 else { return }
            let look = { (button: WinUIButtonView) in button.pixels(at: [(8, 20), (1, 20)]).map { String($0, radix: 16) } }
            for _ in 0..<30 { host.step() }
            fill.wrappedValue = Color(hex: 0x00FF00)
            for _ in 0..<30 { host.step() }
            for (at, kind) in ["a button", "the main action", "a split button", "a menu's button"].enumerated() {
                let (twin, written) = (look(buttons[at]), look(buttons[at + 4]))
                XCTAssertEqual(written, twin, "\(kind) faded, its look written again: ground, outline")
            }
        }
    }

    /// A button of each kind - plain, the main action, a split one, one opening a menu - in `fill` and a blue outline,
    /// none of them able to be chosen.
    @MainActor
    private static func everyKind(in fill: Color) -> some View {
        VStack {
            Button("Plain").background(fill).stroke(.blue).lineWidth(2).isEnabled(false)
                .width(120).height(40).horizontalAlignment(.start)
            Button("Main").role(.primary).background(fill).stroke(.blue).lineWidth(2).isEnabled(false)
                .width(120).height(40).horizontalAlignment(.start)
            Button("Split") {}.background(fill).stroke(.blue).lineWidth(2).isEnabled(false).menu { Button("One") }.width(120).height(40).horizontalAlignment(.start)
            Menu("Menu") { Button("One") }.background(fill).stroke(.blue).lineWidth(2).isEnabled(false)
                .width(120).height(40).horizontalAlignment(.start)
        }
    }

    /// A platform icon in a square of a written size shows as large in a button as in an image of that size.
    func testAnIconInASquareIsAsLargeInAButtonAsInAnImage() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Button("Info").icon(.info).shows(.iconOnly).iconSize(14).textColor(Color(hex: 0xFF0000))
                        .horizontalAlignment(.start)
                    Image(.info).width(14).height(14).horizontalAlignment(.start)
                }
            }
            for _ in 0..<10 { host.step() }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            let image = try XCTUnwrap(host.views(WinUIImageView.self).first)
            let red = { (pixel: UInt32) in pixel >> 16 & 0xFF > 0xC0 && pixel >> 8 & 0xFF < 0x60 }
            let (inButton, inImage) = (Self.inkWidth(of: button, red), Self.inkWidth(of: image) { _ in true })

            XCTAssertGreaterThan(inImage, 10, "the probe reads the glyph")
            XCTAssertEqual(inButton, inImage, accuracy: 1, "button \(inButton), image \(inImage)")
        }
    }

    /// The width of the columns `view` draws opaque `ink` in, across its own 48 points.
    @MainActor
    private static func inkWidth(of view: WinUIView, _ ink: (UInt32) -> Bool) -> Int {
        var points: [(Double, Double)] = []
        for y in 0..<48 { for x in 0..<48 { points.append((Double(x), Double(y))) } }
        let columns = zip(points, view.pixels(at: points)).filter { $1 >> 24 > 0x80 && ink($1) }.map { Int($0.0.0) }
        return (columns.max() ?? 0) - (columns.min() ?? 0) + (columns.isEmpty ? 0 : 1)
    }

    /// The color a button's words draw in, as its template's state leaves them.
    @MainActor
    private static func words(of button: WinUIButtonView) -> String {
        WinUIStrings.read { stateui_winui_read(button.handle, "wordsColor", $0, $1) }
    }
}
