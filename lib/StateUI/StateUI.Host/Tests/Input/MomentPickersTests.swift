// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import Observation
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// ONE `Date` IN TWO PICKERS: the day and the time of day the device's clock shows, each edited into the moment that
/// stands, by the rules of a real zone.
@MainActor
final class MomentPickersTests: XCTestCase {
    private var zone = "Europe/Warsaw"
    private var asked = 0
    private var runtime: HostRuntime!
    private let model = Model()
    private let clock = WoundClock()
    private var said: [String] = []

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        shown = model
    }

    override func tearDown() async throws {
        DeviceMoment.clock = nil
        runtime = nil
    }

    /// Starts the page, the device in `zone`, its time field setting seconds or not.
    private func start(at moment: String, setsSeconds: Bool = false) throws {
        model.visit.startsAt = try instant(moment)
        report(setsSeconds: setsSeconds)
        Renderer.shared.setApplication(VisitApplication())
        runtime = HostRuntime(
            clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { [weak self] in self?.said.append($0) })
        runtime.connectWindow()
        turn()
    }

    /// A turn of the UI thread, and the display's frame that shows what it changed.
    private func turn() {
        runtime.pump.turn()
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
    }

    private func report(setsSeconds: Bool = false) {
        let core = CoreLink()
        let rules = TimeZone(identifier: zone)!
        core.setLocalClock(HostLocalClock(setsSeconds: setsSeconds) { [weak self] second in
            self?.asked += 1
            return rules.secondsFromGMT(for: Date(timeIntervalSince1970: Double(second)))
        })
        core.setUserLocale(HostUserLocale(
            language: "en-PL", timeZone: TimeZoneName(zone), uses24HourClock: true, firstDayOfWeek: .monday, isMetric: true,
            writingDirection: .leftToRight, languages: ["en-PL"]))
    }

    private func instant(_ text: String) throws -> Date {
        try Date(text, strategy: text.contains(".") ? .iso8601.year().month().day().time(includingFractionalSeconds: true)
            : .iso8601)
    }

    private func element(_ type: NodeType) throws -> MountedElement { try XCTUnwrap(runtime.tree.root?.first(type: type)) }

    /// What the state behind `property` hands the host for its picker.
    private func given(_ type: NodeType, _ property: PropertyKey) throws -> CarriedForm? {
        try runtime.core.value(for: XCTUnwrap(element(type).driven[property]))
    }

    private func day() throws -> LocalDate? {
        try given(.datePicker, DatePickerContract.date.token).flatMap(LocalDate.init(carried:))
    }

    private func time() throws -> LocalTime? {
        try given(.timePicker, TimePickerContract.time.token).flatMap(LocalTime.init(carried:))
    }

    private func pick(_ day: LocalDate, thenTurn: Bool = true) throws {
        try element(.datePicker).reportUserChange(
            DatePickerContract.date.token, DatePickerContract.dateChanged.token, day.memberValue, in: runtime)
        if thenTurn { turn() }
    }

    private func pick(_ time: LocalTime, thenTurn: Bool = true) throws {
        try element(.timePicker).reportUserChange(
            TimePickerContract.time.token, TimePickerContract.timeChanged.token, time.memberValue, in: runtime)
        if thenTurn { turn() }
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> LocalDate { LocalDate(year: year, month: month, day: day) }

    // MARK: - An ordinary edit

    /// Each picker keeps the part it does not show: the seconds a minute's field never set, and the milliseconds.
    func testADayAndAnHourPickedKeepWhatTheFieldsDoNotShow() throws {
        try start(at: "2026-06-01T07:15:42.237Z")
        XCTAssertEqual(try day(), day(2026, 6, 1))
        XCTAssertEqual(try time(), LocalTime(hour: 9, minute: 15, second: 42))

        try pick(day(2026, 6, 2))
        try pick(LocalTime(hour: 10, minute: 30))

        XCTAssertEqual(model.visit.startsAt.timeIntervalSince1970, try instant("2026-06-02T08:30:42.237Z").timeIntervalSince1970, accuracy: 1e-6)
        XCTAssertEqual(try day(), day(2026, 6, 2))
        XCTAssertEqual(try time(), LocalTime(hour: 10, minute: 30, second: 42))
        XCTAssertEqual(model.days, ["2026-06-02"], "the day's event once, and none of the program's")
        XCTAssertEqual(model.times, ["10:30:00"])
        XCTAssertEqual(model.heardAt.count, 2)
        XCTAssertEqual(model.heardAt.last, model.visit.startsAt, "a handler finds the moment already moved")
        XCTAssertEqual(model.visit.room, "3", "the field beside it stands")
        XCTAssertEqual(model.builds, 1, "a picker handed a binding makes no body its reader")
    }

    /// Two picks before anything is drawn again: the second is laid into the moment the first made.
    func testTwoPicksInOneTurnBothLand() throws {
        try start(at: "2026-06-01T07:15:42Z")
        try pick(day(2026, 12, 24), thenTurn: false)
        try pick(LocalTime(hour: 14, minute: 30), thenTurn: false)
        turn()
        XCTAssertEqual(model.visit.startsAt, try instant("2026-12-24T13:30:42Z"), "winter's offset on the day picked")
    }

    /// The same in one transaction of the user's, no turn and no render between the two, whichever comes first.
    func testTwoPicksInOneTransactionBothLand() throws {
        for dayFirst in [true, false] {
            try start(at: "2026-06-01T07:15:42Z")
            runtime.performUserTransaction {
                if dayFirst { try? pick(day(2026, 12, 24), thenTurn: false) }
                try? pick(LocalTime(hour: 14, minute: 30), thenTurn: false)
                if !dayFirst { try? pick(day(2026, 12, 24), thenTurn: false) }
            }
            turn()
            XCTAssertEqual(model.visit.startsAt, try instant("2026-12-24T13:30:42Z"), "the day first: \(dayFirst)")
            XCTAssertEqual([model.days.count, model.times.count], [1, 1])
            (model.days, model.times) = ([], [])
        }
    }

    /// A field that sets seconds says what the user picked of them, zero included.
    func testAFieldSettingSecondsSetsThemToZero() throws {
        try start(at: "2026-06-01T07:15:42.250Z", setsSeconds: true)
        try pick(LocalTime(hour: 9, minute: 15, second: 0))
        XCTAssertEqual(model.visit.startsAt, try instant("2026-06-01T07:15:00.250Z"))
    }

    /// The part picked as it stood moves nothing, to the last bit of the moment.
    func testTheSamePartPickedMovesNothing() throws {
        try start(at: "2026-10-25T01:30:00.123Z")
        let before = model.visit.startsAt
        XCTAssertEqual(try time(), LocalTime(hour: 2, minute: 30), "the second half past two that night")
        try pick(LocalTime(hour: 2, minute: 30))
        try pick(day(2026, 10, 25))
        XCTAssertEqual(model.visit.startsAt, before)
    }

    /// A moment in a class: a pick goes through its property's setter, once, and the picker stands where that put it.
    func testAMomentInAnObservableModelIsEdited() throws {
        zone = "UTC"
        report()
        let owner = State(wrappedValue: ExternalAppointment())
        let bench = LayoutBench()
        bench.mounted {
            VStack {
                DatePicker(owner.projectedValue.startsAt)
                TimePicker(owner.projectedValue.startsAt)
            }.node
        }
        let host = try XCTUnwrap(bench.runtime)
        report()
        let writes = owner.wrappedValue.writes
        try XCTUnwrap(bench.element(.timePicker)).reportUserChange(
            TimePickerContract.time.token, TimePickerContract.timeChanged.token, LocalTime(hour: 1, minute: 0).memberValue, in: host)
        XCTAssertEqual(owner.wrappedValue.startsAt.timeIntervalSince1970, 3_600)
        XCTAssertEqual(owner.wrappedValue.writes, writes + 1, "one pick, one write")
        try XCTUnwrap(bench.element(.datePicker)).reportUserChange(
            DatePickerContract.date.token, DatePickerContract.dateChanged.token, day(1970, 1, 2).memberValue, in: host)
        XCTAssertEqual(owner.wrappedValue.startsAt.timeIntervalSince1970, 90_000, "the hour picked before stands")
        XCTAssertEqual(owner.wrappedValue.writes, writes + 2)
    }

    /// A pick for a moment its model's list no longer has is refused, as every control's report of such a place is.
    func testAPickForAMomentItsListNoLongerHasIsNoChoice() throws {
        zone = "UTC"
        report()
        let owner = State(wrappedValue: ExternalDiary())
        var heard: [LocalDate] = []
        let bench = LayoutBench()
        bench.mounted {
            VStack { DatePicker(owner.projectedValue.visits[0]).onDateChanged { heard.append($0) } }.node
        }
        let host = try XCTUnwrap(bench.runtime)
        report()
        let picker = try XCTUnwrap(bench.element(.datePicker))

        owner.wrappedValue.visits = []
        picker.reportUserChange(
            DatePickerContract.date.token, DatePickerContract.dateChanged.token, day(2026, 6, 3).memberValue, in: host)

        XCTAssertEqual(heard.count, 0, "a day written nowhere")
        XCTAssertEqual(owner.wrappedValue.visits, [])
    }

    /// A pick through a state its picker is no longer tied to writes nothing and is nobody's choice.
    func testAPickThroughAStateLeftBehindIsNoChoice() throws {
        try start(at: "2026-06-01T07:15:42Z")
        let before = model.visit.startsAt
        let attachment = try XCTUnwrap(element(.datePicker).driven[DatePickerContract.date.token])
        try XCTUnwrap(Renderer.shared.storage(of: attachment.state)).renew()
        try pick(day(2026, 6, 3))
        XCTAssertEqual(model.visit.startsAt, before)
        XCTAssertEqual(model.days, [])
    }

    // MARK: - Clocks turned

    /// A time the clock skips is refused whole: the moment stands, the picker goes back, nobody hears a choice, and the log
    /// says why.
    func testATimeTheClockSkipsIsRefused() throws {
        try start(at: "2026-03-28T01:30:00Z")
        let before = model.visit.startsAt
        try pick(day(2026, 3, 29))
        XCTAssertEqual(model.visit.startsAt, before)
        XCTAssertEqual(try day(), day(2026, 3, 28), "back at the day it showed")
        XCTAssertEqual(model.days, [], "no choice was made")

        try pick(LocalTime(hour: 4, minute: 0))
        try pick(day(2026, 3, 29))
        XCTAssertEqual(model.visit.startsAt, try instant("2026-03-29T02:00:00Z"), "a time the clock shows is taken")
        XCTAssertEqual(model.days, ["2026-03-29"])
    }

    /// A time the clock shows twice is the one at the distance from UTC the moment stood at, from either side of the turn.
    func testATimeTheClockRepeatsKeepsItsDistanceFromUTC() throws {
        try start(at: "2026-10-24T00:30:00Z")
        try pick(day(2026, 10, 25))
        XCTAssertEqual(model.visit.startsAt, try instant("2026-10-25T00:30:00Z"), "from summer, the first")
        model.visit.startsAt = try instant("2026-10-26T01:30:00Z")
        turn()
        try pick(day(2026, 10, 25))
        XCTAssertEqual(model.visit.startsAt, try instant("2026-10-25T01:30:00Z"), "from winter, the second")
    }

    // MARK: - The zone

    /// The device in another zone: the same moment, another day and hour, and nobody's choice.
    func testTheDevicesZoneChangedMovesThePickersAndNotTheMoment() throws {
        zone = "UTC"
        try start(at: "2026-06-01T22:30:00Z")
        let before = model.visit.startsAt
        XCTAssertEqual(try day(), day(2026, 6, 1))
        XCTAssertEqual(try time(), LocalTime(hour: 22, minute: 30))

        zone = "Europe/Warsaw"
        report()
        turn()
        XCTAssertEqual(try day(), day(2026, 6, 2))
        XCTAssertEqual(try time(), LocalTime(hour: 0, minute: 30))
        XCTAssertEqual(model.visit.startsAt, before)
        XCTAssertEqual(model.days + model.times, [])
    }

    // MARK: - Who writes

    /// The program's moment shows in both and is heard by nobody; a picker of a value alone shows it, and its choice goes to
    /// its handler and nowhere else.
    func testTheProgramsMomentIsHeardByNobody() throws {
        try start(at: "2026-06-01T07:15:00Z")
        model.visit = Visit(startsAt: try instant("2027-01-05T17:45:00Z"), room: "7")
        turn()
        XCTAssertEqual(try day(), day(2027, 1, 5))
        XCTAssertEqual(try time(), LocalTime(hour: 18, minute: 45))
        XCTAssertEqual(model.days + model.times, [])
    }

    /// A moment no calendar holds moves no picker and traps nothing.
    func testAMomentPastEveryCalendarLeavesThePickers() throws {
        try start(at: "2026-06-01T07:15:00Z")
        for far in [1e13, -1e13, Double.infinity, .nan, 3e11] {
            model.visit.startsAt = Date(timeIntervalSinceReferenceDate: far)
            turn()
        }
        XCTAssertEqual(try day(), day(2026, 6, 1))
        model.visit.startsAt = try instant("2026-07-01T07:15:00Z")
        turn()
        XCTAssertEqual(try day(), day(2026, 7, 1), "and a moment one holds shows again")
    }

    /// A pick with no moment to lay it in is refused, and the picker goes back to what it showed.
    func testAPickOnAMomentPastEveryCalendarGoesBack() throws {
        try start(at: "2026-06-01T07:15:42Z")
        let (oldDay, oldTime) = (try day(), try time())
        model.visit.startsAt = Date(timeIntervalSinceReferenceDate: .infinity)
        turn()
        try pick(day(2027, 1, 8))
        try pick(LocalTime(hour: 11, minute: 20))
        XCTAssertEqual(try day(), oldDay)
        XCTAssertEqual(try time(), oldTime)
        XCTAssertEqual(model.days + model.times, [])
        XCTAssertEqual(model.visit.startsAt.timeIntervalSinceReferenceDate, .infinity)
    }

    /// The moment laid out as a value: its day and its time, in the device's zone.
    func testAPickerOfAValueShowsIt() throws {
        report()
        let moment = try instant("2026-06-01T22:30:00Z")
        XCTAssertEqual(
            DatePicker(moment).node.properties[DatePickerContract.date.token], day(2026, 6, 2).memberValue)
        XCTAssertEqual(
            TimePicker(moment).node.properties[TimePickerContract.time.token], LocalTime(hour: 0, minute: 30).memberValue)
    }

    /// A day chosen after the state came to hold another appointment, before the picker shows it, is of the one before and lands
    /// on neither, a moment worked out from the model's as the model's own; the next one lands.
    func testAChoiceBeforeTheNewAppointmentIsShownIsRefused() throws {
        zone = "UTC"
        report()
        let owner = State(wrappedValue: ExternalAppointment())
        let bench = LayoutBench()
        var heard: [LocalDate] = []
        bench.mounted {
            VStack {
                DatePicker(owner.projectedValue.startsAt)
                    .onDateChanged { heard.append($0) }
            }.node
        }
        let host = try XCTUnwrap(bench.runtime)
        let picker = try XCTUnwrap(bench.element(.datePicker))
        let next = ExternalAppointment()
        let before = next.startsAt
        let writes = next.writes

        owner.wrappedValue = next
        picker.reportUserChange(
            DatePickerContract.date.token,
            DatePickerContract.dateChanged.token,
            day(1970, 1, 3).memberValue, in: host)

        XCTAssertEqual(next.startsAt, before,
                       "the previous appointment changed its replacement")
        XCTAssertEqual(next.writes, writes)
        XCTAssertEqual(heard, [])

        host.pump.turn()
        picker.reportUserChange(
            DatePickerContract.date.token,
            DatePickerContract.dateChanged.token,
            day(1970, 1, 4).memberValue, in: host)
        XCTAssertEqual(next.startsAt.timeIntervalSince1970, 259_200)
        XCTAssertEqual(heard, [day(1970, 1, 4)])
    }

    /// A moment the calendar cannot show takes no choice, not even of the day the picker showed before it.
    func testConfirmingTheOldDayOfAnUnavailableMomentIsNoEdit() throws {
        try start(at: "2026-06-01T07:15:42Z")
        let previous = try XCTUnwrap(day())

        model.visit.startsAt = Date(timeIntervalSinceReferenceDate: .infinity)
        turn()
        try pick(previous)

        XCTAssertTrue(model.visit.startsAt.timeIntervalSinceReferenceDate.isInfinite)
        XCTAssertEqual(model.days, [],
                       "a moment with no day accepted a confirmation")
    }
}

/// A model of somebody else's: it knows no interface, and its `Date` is a field like any other.
private struct Visit: Codable, Equatable {
    var startsAt: Date
    var room: String
}

/// A model of a class: its moment is a property written through its setter.
@MainActor @Observable
private final class ExternalAppointment {
    var startsAt = Date(timeIntervalSince1970: 0) { didSet { writes += 1 } }
    @ObservationIgnored var writes = 0
}

/// A model of a class holding several moments.
@MainActor @Observable
private final class ExternalDiary {
    var visits = [Date(timeIntervalSince1970: 0)]
}

@MainActor
private final class Model {
    @State var visit = Visit(startsAt: Date(timeIntervalSince1970: 0), room: "3")
    var days: [String] = []
    var times: [String] = []
    var heardAt: [Date] = []
    var builds = 0
}

@MainActor private var shown = Model()

private struct VisitApplication: Application {
    var body: some Scene { WindowGroup { VisitPage() } }
}

private struct VisitPage: View {
    var body: some View {
        let model = shown
        model.builds += 1
        return VStack {
            DatePicker(model.$visit.startsAt).onDateChanged { model.days.append($0.text); model.heardAt.append(model.visit.startsAt) }
            TimePicker(model.$visit.startsAt).onTimeChanged { model.times.append($0.text); model.heardAt.append(model.visit.startsAt) }
        }
    }
}
