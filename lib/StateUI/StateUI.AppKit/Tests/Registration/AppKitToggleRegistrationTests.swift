// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

/// The toggles, realized through the registry: a switch and a check box made
/// by their registrations, their members reaching the native controls, and
/// what their user does reported by member - onto the state the value is
/// carried in, and to the handler that listens for it.
@MainActor
final class AppKitToggleRegistrationTests: XCTestCase {
    /// The registry realizes both toggles: the value each carries, the event
    /// each raises, and the enabled state they take from the tier they wear.
    @MainActor
    func testTheRegistryRealizesTheToggles() {
        let realization = AppKitRegistrations.registry.realization

        XCTAssertTrue(realization.elements.contains("Toggle"))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Toggle", owner: "ToggleElement", member: "isOn")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Toggle", owner: "ToggleElement", member: "toggled")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Toggle", owner: "EnabledElement", member: "isEnabled")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Toggle", owner: "ToggleElement", member: "isOn")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Toggle", owner: "TintElement", member: "tint")))
    }

    /// A switch shows what the tree says and takes the enabled state with it,
    /// and follows the tree when it says otherwise.
    @MainActor
    func testASwitchShowsWhatTheTreeSays() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var on = HostPatch(id: .named("toggle"), type: .toggle, kind: .switch)
        on.properties[.isOn] = .bool(true)
        on.properties[.isEnabled] = .bool(false)
        host.applyForTesting(tree(on))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("toggle")) as? AppKitSwitchView)
        XCTAssertEqual(native.state, .on)
        XCTAssertFalse(native.control.isEnabled)

        var off = HostPatch(id: .named("toggle"), type: .toggle, kind: .switch)
        off.properties[.isOn] = .bool(false)
        off.properties[.isEnabled] = .bool(true)
        host.applyForTesting(changedTree(off))

        XCTAssertEqual(native.state, .off)
        XCTAssertTrue(native.control.isEnabled)
    }

    /// A toggle's button wears its tint on its face while it is on and its own face while it is off; a click turning
    /// it changes its face at once.
    @MainActor
    func testAToggleButtonWearsItsTintWhileItIsOn() throws {
        let on = State(wrappedValue: false)
        let host = AppKitRuntime.running {
            VStack { Toggle("Lock", isOn: on.projectedValue).kind(.button).tint(Color(hex: 0xFF0000)) }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitToggleButtonView.self).first)
        let red = { button.bezelColor?.usingColorSpace(.sRGB).map { [$0.redComponent, $0.greenComponent] } }
        XCTAssertNil(button.bezelColor, "off: its own face")

        button.performClick(nil)
        XCTAssertEqual(red(), [1, 0], "on at the click")
        host.runtime.pump.turn()
        XCTAssertTrue(on.wrappedValue)
        XCTAssertEqual(red(), [1, 0], "on as its state holds")

        on.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertNil(button.bezelColor, "off again as its state says")
    }

    /// A toggle's button wearing a panel tool's look stands as large as a button wearing it, the same picture alone in
    /// it: the header's tools beside it, each as wide.
    @MainActor
    func testAToggleButtonIsAsLargeAsAButtonOfTheSameFace() throws {
        let host = AppKitRuntime.running {
            VStack {
                Button(label: { Label("Lock", icon: .lock).iconSize(15) }).shows(.iconOnly).background(.transparent)
                    .lineWidth(0).shape(.roundedRectangle(5))
                Toggle(isOn: false) { Label("Lock", icon: .lock).iconSize(15) }.kind(.button).shows(.iconOnly)
                    .background(.transparent).lineWidth(0).shape(.roundedRectangle(5))
            }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        let toggle = try XCTUnwrap(host.nativeViews(AppKitToggleButtonView.self).first)
        XCTAssertEqual(toggle.fittingSize, button.fittingSize, "the toggle's \(toggle.fittingSize), the button's \(button.fittingSize)")
    }

    /// A toggle's button given a background stands in it - the box the tree paints, no bezel - and wears no accent
    /// while on: what the tree paints is its face, on or off; its picture stands in the square its size says.
    @MainActor
    func testAToggleButtonGivenABackgroundStandsInItAloneWhileOn() throws {
        let host = AppKitRuntime.running {
            VStack {
                Toggle(isOn: true) { Label("Lock", icon: .lock).iconSize(24) }.kind(.button).tint(Color(hex: 0x0000FF)).background(Color(hex: 0xFF0000)).shows(.iconOnly)
            }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitToggleButtonView.self).first)
        XCTAssertFalse(button.isBordered, "no bezel: the box the tree paints")
        XCTAssertNil(button.bezelColor, "no accent while on")
        let fill = button.layer?.backgroundColor.flatMap { NSColor(cgColor: $0)?.usingColorSpace(.sRGB) }
        XCTAssertEqual(fill.map { [$0.redComponent, $0.blueComponent] }, [1, 0], "its fill the tree's")
        XCTAssertEqual(button.image.map { max($0.size.width, $0.size.height) }, 24, "its picture in the square written")
    }

    /// A toggle's button shows the picture its label says of its state - alone where it says so, its words naming it -
    /// and a click turning it shows the other at once.
    @MainActor
    func testAToggleButtonShowsThePictureOfItsState() throws {
        let on = State(wrappedValue: false)
        let host = AppKitRuntime.running {
            VStack {
                Toggle(isOn: on.projectedValue) { Label("Play", icon: on.wrappedValue ? .pause : .play) }
                    .kind(.button).shows(.iconOnly)
            }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitToggleButtonView.self).first)
        let off = try XCTUnwrap(button.image, "off: its label's picture")
        XCTAssertEqual(button.imagePosition, .imageOnly)
        XCTAssertEqual(button.title, "", "its words out of sight")
        XCTAssertEqual(button.accessibilityLabel(), "Play", "its words name it")

        button.performClick(nil)
        let turned = try XCTUnwrap(button.image, "on at the click: the one its label says now")
        XCTAssertFalse(turned === off)
        XCTAssertEqual(button.title, "")
        host.runtime.pump.turn()
        XCTAssertTrue(on.wrappedValue)
        XCTAssertTrue(button.image === turned, "on as its state holds")

        on.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertTrue(button.image === off, "off again as its state says")
    }

    /// A switch and a check box say the words the tree gives them, in their case: the check box as its own title;
    /// the switch's beside it at its start, the switch at its end, naming it for assistive technology and flipping
    /// it at a click.
    @MainActor
    func testATogglesWordsStandBesideIt() throws {
        let on = State(wrappedValue: false)
        let host = AppKitRuntime.running {
            VStack {
                Toggle("Wi-Fi", isOn: on.projectedValue).kind(.switch)
                Toggle("agree", isOn: true).kind(.checkbox).textCase(.uppercase)
            }
        }
        defer { host.finish() }
        let toggle = try XCTUnwrap(host.nativeViews(AppKitSwitchView.self).first)
        let box = try XCTUnwrap(host.nativeViews(AppKitCheckBoxView.self).first)

        XCTAssertEqual(box.title, "AGREE")
        XCTAssertEqual(toggle.caption.stringValue, "Wi-Fi")
        XCTAssertEqual(toggle.control.accessibilityLabel(), "Wi-Fi", "the switch named by its words")
        toggle.frame = NSRect(x: 0, y: 0, width: 300, height: 30)
        toggle.layoutSubtreeIfNeeded()
        XCTAssertEqual(toggle.control.frame.maxX, 300, "the switch at the end")
        XCTAssertEqual(toggle.caption.frame.minX, 0, "the words from the start")

        toggle.clickWordsForTesting()
        XCTAssertTrue(on.wrappedValue, "a click on the words flips it")
    }

    /// A switch stands as wide as its words and itself need, its words whole - and again as they grow longer.
    @MainActor
    func testASwitchStandsWideEnoughForItsWords() throws {
        let words = State(wrappedValue: "Wi-Fi")
        let host = AppKitRuntime.running {
            VStack {
                Toggle(words.wrappedValue, isOn: true).kind(.switch).alignment(horizontal: .start)
            }
            .motionLaw(.none)
        }
        defer { host.finish() }
        let toggle = try XCTUnwrap(host.nativeViews(AppKitSwitchView.self).first)
        let layOut = { toggle.window?.contentView?.layoutSubtreeIfNeeded() }
        layOut()
        XCTAssertGreaterThanOrEqual(toggle.caption.frame.width, try XCTUnwrap(toggle.caption.cell).cellSize.width - 0.01)

        words.wrappedValue = "Platform look and every word after it"
        host.runtime.pump.turn()
        layOut()

        XCTAssertGreaterThanOrEqual(
            toggle.caption.frame.width, try XCTUnwrap(toggle.caption.cell).cellSize.width - 0.01, "the longer words whole")
    }

    /// A switch whose width travels as its words grow stands its words whole once it lands: its parts stand again
    /// at every size its place passes through, the last one included.
    @MainActor
    func testASwitchsWordsStandWholeOnceItsWidthLands() throws {
        var now = 0.0
        let words = State(wrappedValue: "Wi-Fi")
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Toggle(words.wrappedValue, isOn: true).kind(.switch).alignment(horizontal: .start)
            }
            .motionLaw(.eased(.milliseconds(1000), curve: .linear))
        })
        let host = testRuntime(clock: { now })
        host.startForTesting()
        defer { host.finish() }
        let toggle = try XCTUnwrap(host.nativeViews(AppKitSwitchView.self).first)
        let layOut = { toggle.window?.contentView?.layoutSubtreeIfNeeded() }
        layOut()

        words.wrappedValue = "Platform look and every word after it"
        host.runtime.pump.turn()
        layOut()
        for step in 1...6 {
            now = Double(step) * 250
            host.displayFrameForTesting()
            layOut()
        }

        XCTAssertGreaterThanOrEqual(
            toggle.caption.frame.width, try XCTUnwrap(toggle.caption.cell).cellSize.width - 0.01, "the longer words whole")
    }

    /// A check box's tint is its box's: its words keep the platform's color, which AppKit's content tint would
    /// otherwise draw them in.
    @MainActor
    func testATintedCheckBoxsWordsKeepThePlatformsColor() throws {
        let host = AppKitRuntime.running {
            VStack { Toggle("WWWWWW", isOn: false).kind(.checkbox).tint(Color(hex: 0xFF0000)) }
        }
        defer { host.finish() }
        let box = try XCTUnwrap(host.nativeViews(AppKitCheckBoxView.self).first)
        box.frame = NSRect(origin: .zero, size: box.fittingSize)

        let drawn = try XCTUnwrap(box.bitmapImageRepForCachingDisplay(in: box.bounds))
        box.cacheDisplay(in: box.bounds, to: drawn)
        let red = (0..<drawn.pixelsWide).flatMap { x in (0..<drawn.pixelsHigh).map { (x, $0) } }.filter { x, y in
            guard let color = drawn.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
            return color.alphaComponent > 0.5 && color.redComponent > 0.7 && color.greenComponent < 0.3
        }
        XCTAssertEqual(red.count, 0, "the unticked box's words drawn in its tint")
    }

    /// A check box takes its value and the tint its tier declares - the color
    /// converted where the registration reads it, as a color and not a
    /// number.
    @MainActor
    func testACheckBoxTakesItsValueAndItsTint() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var checked = HostPatch(id: .named("box"), type: .toggle, kind: .checkbox)
        checked.properties[.isOn] = .bool(true)
        checked.properties[.tint] = .color(red: 51, green: 102, blue: 153, alpha: 255)
        host.applyForTesting(tree(checked))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("box")) as? AppKitCheckBoxView)
        let tint = try XCTUnwrap(native.contentTintColor?.usingColorSpace(.sRGB))

        XCTAssertEqual(native.state, .on)
        XCTAssertEqual(Double(tint.redComponent), 0.2, accuracy: 0.01)
        XCTAssertEqual(Double(tint.greenComponent), 0.4, accuracy: 0.01)
        XCTAssertEqual(Double(tint.blueComponent), 0.6, accuracy: 0.01)
    }

    /// What the user does reaches both halves at once: the state the value is
    /// carried in takes it, and the handler listening for the event hears it.
    @MainActor
    func testAUsersToggleReachesTheStateAndTheHandler() throws {
        let on = State(wrappedValue: false)
        let heard = Received<Bool>()
        let host = AppKitRuntime.running {
            VStack {
                Toggle(on.projectedValue).kind(.switch)
                    .onToggled { heard.values.append($0) }
            }
        }
        defer { host.finish() }

        let native = try XCTUnwrap(host.nativeViews(AppKitSwitchView.self).first)
        native.toggleForTesting()

        XCTAssertTrue(on.wrappedValue, "the state the switch is tied to takes the user's value")
        XCTAssertEqual(heard.values, [true], "and the handler hears it once")
    }

    /// A toggle nobody takes keeps what the user made it until the tree
    /// describes another value: a registration applies what changed, where the
    /// arms it replaces put the described value back at the element's next
    /// pass, whatever had changed.
    @MainActor
    func testAToggleNobodyTakesKeepsTheUsersValueUntilTheTreeSaysOtherwise() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var off = HostPatch(id: .named("toggle"), type: .toggle, kind: .switch)
        off.properties[.isOn] = .bool(false)
        host.applyForTesting(tree(off))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("toggle")) as? AppKitSwitchView)
        native.toggleForTesting()

        XCTAssertEqual(native.state, .on, "nothing carries the value, so nothing answers the user")

        var moved = HostPatch(id: .named("toggle"), type: .toggle, kind: .switch)
        moved.properties[.margin] = .numbers([4, 4, 4, 4])
        host.applyForTesting(changedTree(moved))

        XCTAssertEqual(native.state, .on, "another member changing does not put the old value back")

        var described = HostPatch(id: .named("toggle"), type: .toggle, kind: .switch)
        described.properties[.isOn] = .bool(false)
        host.applyForTesting(changedTree(described))

        XCTAssertEqual(native.state, .off, "the tree describing it again does")
    }

    /// A toggle is made as the form its kind says, and as the Mac's own for a setting - a check box - where it says
    /// the automatic one or none.
    @MainActor
    func testAToggleIsMadeAsItsFormAndAsACheckBoxWhereUnsaid() throws {
        XCTAssertEqual(AppKitRealization.platformToggle, .checkbox)
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        for (kind, made) in [(ToggleKind?.none, AppKitCheckBoxView.self as NSView.Type), (.automatic, AppKitCheckBoxView.self),
                             (.switch, AppKitSwitchView.self), (.checkbox, AppKitCheckBoxView.self),
                             (.button, AppKitToggleButtonView.self)] {
            let id = ElementID.named("toggle \(String(describing: kind))")
            var toggle = HostPatch(id: id, type: .toggle)
            toggle.properties[ToggleContract.kind.token] = kind?.memberValue
            toggle.properties[.isOn] = .bool(true)
            host.applyForTesting(tree(toggle))
            let native = try XCTUnwrap(host.viewForTesting(id: id))
            XCTAssertTrue(type(of: native) == made, "\(String(describing: kind)) made \(type(of: native))")
            XCTAssertEqual((native as? AppKitSwitchView)?.state ?? (native as? NSButton)?.state, .on)
        }
    }

    /// Another form makes the toggle anew on the state it holds: a flip of the new control lands on that state once,
    /// and the old control says nothing.
    @MainActor
    func testAnotherFormMakesTheToggleAnewOnItsState() throws {
        let on = State(wrappedValue: false)
        let form = State(wrappedValue: ToggleKind.switch)
        let heard = Received<Bool>()
        let host = AppKitRuntime.running {
            VStack {
                Toggle("Wi-Fi", isOn: on.projectedValue)
                    .kind(form.wrappedValue)
                    .onToggled { heard.values.append($0) }
            }
        }
        defer { host.finish() }

        let switched = try XCTUnwrap(host.nativeViews(AppKitSwitchView.self).first)
        form.wrappedValue = .checkbox
        for _ in 0..<150 {
            guard !host.nativeViews(AppKitSwitchView.self).isEmpty else { break }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
        }
        XCTAssertTrue(host.nativeViews(AppKitSwitchView.self).isEmpty, "the switch is gone")
        let box = try XCTUnwrap(host.nativeViews(AppKitCheckBoxView.self).first)
        XCTAssertEqual(box.title, "Wi-Fi", "its words kept")

        switched.toggleForTesting()
        XCTAssertEqual(heard.values, [], "the old control says nothing")
        box.performClick(nil)
        XCTAssertTrue(on.wrappedValue, "the state takes the new control's flip")
        XCTAssertEqual(heard.values, [true], "once")
    }

    /// A handle pinned on a toggle stays the toggle's as its form changes: its focus reaches the control made anew.
    /// The keyboard focus the old control held does not pass to the new one - a control made anew starts unfocused,
    /// as one of another type does.
    @MainActor
    func testAHandleReachesAToggleMadeAnewInAnotherForm() throws {
        let host = AppKitRuntime.running { HandledToggle() }
        defer { host.finish() }
        let settle = { (done: () -> Bool) in
            for _ in 0..<200 {
                guard !done() else { break }
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
                host.runtime.pump.turn()
            }
        }
        let press = { (title: String) in host.nativeViews(AppKitButtonView.self).first { $0.title == title }?.clickForTesting() }
        let said = { host.nativeViews(AppKitTextView.self).last?.textForTesting.string ?? "" }
        let holds = { (view: NSView) in AppKitFocus.holds(view, view.window?.firstResponder) }

        let box = try XCTUnwrap(host.nativeViews(AppKitCheckBoxView.self).first)
        press("Focus")
        settle { said() == "took 1" }
        XCTAssertTrue(holds(box), "the check box focused through its handle")

        press("Switch")
        settle { !host.nativeViews(AppKitSwitchView.self).isEmpty }
        let toggle = try XCTUnwrap(host.nativeViews(AppKitSwitchView.self).first, "made anew as a switch")
        XCTAssertFalse(holds(toggle), "a control made anew starts unfocused")

        press("Focus")
        settle { said() == "took 2" }
        XCTAssertEqual(said(), "took 2", "the same handle's act answered")
        XCTAssertTrue(holds(toggle), "and focused the switch")
    }
}

/// A toggle wearing a handle, with buttons that focus it through the handle and make it a switch.
private struct HandledToggle: View {
    @State private var handle = Control<Toggle>()
    @State private var form = ToggleKind.checkbox
    @State private var answer = "-"
    @State private var acts = 0

    var body: some View {
        VStack {
            Toggle("Wi-Fi", isOn: true).kind(form).control(handle)
            Button("Focus", policy: .ignoreWhileRunning) {
                acts += 1
                let act = acts
                do { answer = try await handle.focus() ? "took \(act)" : "refused \(act)" } catch { answer = "\(error) \(act)" }
            }
            Text(answer)
            Button("Switch") { form = .switch }
        }
    }
}
#endif
