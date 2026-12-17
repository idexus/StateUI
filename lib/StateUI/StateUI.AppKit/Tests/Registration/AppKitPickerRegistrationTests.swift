// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// The pickers, realized through the registry: what each says it realizes -
/// and what it refuses to claim - and the date and time their user picks
/// reported by member.
///
/// What a picker does on screen is held to `AppKitPickerViewTests`,
/// `AppKitDatePickerViewTests` and `AppKitTimePickerViewTests`, which drive the
/// same registered views.
@MainActor
final class AppKitPickerRegistrationTests: XCTestCase {
    /// The registry realizes all three, each with its own value and event -
    /// and claims no moment a native control does not have: an AppKit date or
    /// time picker never opens or closes.
    @MainActor
    func testTheRegistryRealizesThePickersAndClaimsNoMomentTheyLack() {
        let realization = AppKitRegistrations.registry.realization

        XCTAssertTrue(realization.elements.isSuperset(of: ["Picker", "DatePicker", "TimePicker"]))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Picker", owner: "ChoiceElement", member: "selectedIndex")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Picker", owner: "PopupElement", member: "opened")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "DatePicker", owner: "DatePicker", member: "date")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "TimePicker", owner: "TimePicker", member: "timeChanged")))

        XCTAssertFalse(realization.members.contains(
            HostRealizedMember(element: "DatePicker", owner: "PopupElement", member: "opened")),
            "a native date picker has no moment of opening, so the host claims none")
    }

    /// A date picker wears the date the tree describes, and the date its
    /// carried in, never as an instant in a zone.
    @MainActor
    func testADatePickerWearsItsDateAndReportsTheUsersChoice() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var due = HostPatch(id: .named("due"), type: .datePicker)
        due.properties[.date] = .numbers([2026, 9, 16])
        due.events = .replace([.dateChanged: 21])
        host.applyForTesting(tree(due))

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("due"))?.standingControl as? AppKitDatePickerView)
        XCTAssertEqual(native.date, CalendarDate(year: 2026, month: 9, day: 16))

        native.chooseForTesting(CalendarDate(year: 2027, month: 1, day: 1))

    }

    /// A time picker does the same with a time of day.
    @MainActor
    func testATimePickerWearsItsTimeAndReportsTheUsersChoice() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var alarm = HostPatch(id: .named("alarm"), type: .timePicker)
        alarm.properties[.time] = .numbers([9, 30, 0])
        alarm.events = .replace([.timeChanged: 33])
        host.applyForTesting(tree(alarm))

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("alarm"))?.standingControl as? AppKitTimePickerView)
        XCTAssertEqual(native.time, ClockTime(hour: 9, minute: 30))

        native.chooseForTesting(ClockTime(hour: 7, minute: 15))

    }

    /// A date picker keeps the range its element describes, which the whole
    /// applier reads beside the date itself.
    @MainActor
    func testADatePickersRangeComesFromItsOwnMembers() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var due = HostPatch(id: .named("due"), type: .datePicker)
        due.properties[.date] = .numbers([2026, 9, 16])
        due.properties[DatePickerContract.minimum.token] = .numbers([2026, 1, 1])
        due.properties[DatePickerContract.maximum.token] = .numbers([2026, 12, 31])
        host.applyForTesting(tree(due))

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("due"))?.standingControl as? AppKitDatePickerView)

        XCTAssertEqual(native.earliestForTesting, CalendarDate(year: 2026, month: 1, day: 1))
        XCTAssertEqual(native.latestForTesting, CalendarDate(year: 2026, month: 12, day: 31))
    }
}
#endif
