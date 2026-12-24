// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How every host carries what the user changes: the value a state takes.
@MainActor
final class UserChangeTests: XCTestCase {
    /// A USER'S REPORT ONE MODEL TOO LATE IS NO EVENT, of a value its host animates as of any: the state holds another
    /// model's value since, and the control goes back to it.
    func testAReportOfTheModelBeforeIsNoEvent() throws {
        let model = Model()
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(LevelApplication())
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
        let slider = try XCTUnwrap(runtime.tree.root?.first(type: .slider))
        let state = try XCTUnwrap(slider.driven[RangeElementContract.value.token]?.state)

        try XCTUnwrap(Renderer.shared.storage(of: state)).renew()
        runtime.performUserTransaction {
            slider.reportUserChange(
                RangeElementContract.value.token, RangeElementContract.valueChanged.token, .number(0.7), in: runtime)
        }
        runtime.pump.turn()

        XCTAssertEqual(model.level, 0.2)
        XCTAssertEqual(model.heard, [], "a value no state took")
    }

    /// A reported value becomes the value a state carries: words as text, flags, numbers, choices and colors as
    /// lanes - a color's four channels as fractions of full, as a color state lays them.
    func testAReportedValueIsTheValueAStateCarries() {
        XCTAssertEqual(CarriedForm(carrying: .string("Ada")), .string("Ada"))
        XCTAssertEqual(CarriedForm(carrying: .name("size")), .string("size"))
        XCTAssertEqual(CarriedForm(carrying: .bool(true)), .lanes([1]))
        XCTAssertEqual(CarriedForm(carrying: .number(0.5)), .lanes([0.5]))
        XCTAssertEqual(CarriedForm(carrying: .numbers([1, 2])), .lanes([1, 2]))
        XCTAssertEqual(CarriedForm(carrying: .enumeration(3)), .lanes([3]))
        XCTAssertEqual(CarriedForm(carrying: .color(red: 255, green: 0, blue: 51, alpha: 255)), .lanes([1, 0, 0.2, 1]))
        XCTAssertEqual(CarriedForm(carrying: Color(hex: 0x336699, opacity: 0.4).memberValue),
                       Color(hex: 0x336699, opacity: 0.4).carried)
        XCTAssertNil(CarriedForm(carrying: .nothing))
    }

    /// A USER'S REPORT LANDS THE STATE, THEN RAISES ITS EVENT: an animated value stands where the user
    /// left it, traveling nowhere, and the handler of the event finds it there - no handler writes it back.
    func testAUsersReportLandsTheStateBeforeItsEvent() throws {
        let model = Model()
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(LevelApplication())
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
        let slider = try XCTUnwrap(runtime.tree.root?.first(type: .slider))
        let state = try XCTUnwrap(slider.driven[RangeElementContract.value.token]?.state)

        runtime.performUserTransaction {
            slider.reportUserChange(
                RangeElementContract.value.token, RangeElementContract.valueChanged.token, .number(0.7), in: runtime)
        }
        runtime.pump.turn()

        XCTAssertEqual(model.heard, [0.7], "the event once, the state already where the user left it")
        XCTAssertEqual(model.level, 0.7)
        let standing = try XCTUnwrap(runtime.stateChannels.standing(state))
        XCTAssertEqual(standing.value, [0.7])
        XCTAssertEqual(standing.destination, [0.7], "standing, traveling nowhere")
        XCTAssertEqual(standing.velocity, [0])
    }

    /// A USER'S REPORT THROUGH A CONVERTED BINDING GOES BACK ONCE: the way back runs for the one value reported,
    /// and the source takes it.
    func testAUsersReportGoesBackOnce() throws {
        let model = Model()
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(PercentApplication())
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
        let slider = try XCTUnwrap(runtime.tree.root?.first(type: .slider))

        runtime.performUserTransaction {
            slider.reportUserChange(
                RangeElementContract.value.token, RangeElementContract.valueChanged.token, .number(70), in: runtime)
        }
        runtime.pump.turn()

        XCTAssertEqual(model.backs, 1, "the way back, once")
        XCTAssertEqual(model.level, 0.7, accuracy: 0.000_1)
        XCTAssertEqual(model.heard.count, 1, "and the event once")
    }

    /// A value worked out one way takes no turn of the user's: the toggle goes back, and nobody hears of one.
    func testAReadOnlyConversionRaisesNoSuccessfulChange() throws {
        let source = State(wrappedValue: false)
        let readOnly = source.projectedValue.convert { $0 }
        var heard: [Bool] = []
        let bench = LayoutBench()
        bench.mounted {
            VStack {
                Toggle(isOn: readOnly) { Label("Lock", icon: .lock) }
                    .kind(.button)
                    .onToggled { heard.append($0) }
            }.node
        }
        let runtime = try XCTUnwrap(bench.runtime)
        let toggle = try XCTUnwrap(bench.element(.toggle))
        toggle.reportUserChange(.isOn, .toggled, .bool(true), in: runtime)
        runtime.pump.turn()

        XCTAssertFalse(source.wrappedValue)
        XCTAssertFalse(readOnly.wrappedValue)
        XCTAssertEqual(heard, [], "the conversion accepted no write")
    }
}

/// A level a slider carries, and what its event's handler found.
@MainActor
private final class Model {
    @State var level = 0.2
    var heard: [Double] = []
    var backs = 0
}

@MainActor private var held = Model()

private struct LevelApplication: Application {
    var body: some Scene { WindowGroup { LevelPage() } }
}

private struct LevelPage: View {
    var body: some View {
        let model = held
        Slider(model.$level).onValueChanged { _ in model.heard.append(model.level) }
    }
}

private struct PercentApplication: Application {
    var body: some Scene { WindowGroup { PercentPage() } }
}

private struct PercentPage: View {
    var body: some View {
        let model = held
        let percent = model.$level.convert({ $0 * 100 }, back: { (percent: Double) -> Double in
            model.backs += 1
            return percent / 100
        })
        Slider(percent).maximum(100).onValueChanged { _ in model.heard.append(model.level) }
    }
}
