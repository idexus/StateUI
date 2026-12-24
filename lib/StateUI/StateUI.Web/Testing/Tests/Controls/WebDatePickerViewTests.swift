// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@testable import StateUIWeb
import XCTest

/// A date field holds its day within the range, and writes itself only as the user leaves it.
@MainActor
final class WebDatePickerViewTests: XCTestCase {
    private let due = LocalDate(year: 2026, month: 8, day: 2)
    private let last = LocalDate(year: 2030, month: 12, day: 31)

    private func picker(telling told: @escaping (LocalDate) -> Void) -> WebDatePickerView {
        let picker = WebDatePickerView()
        picker.onSelectionChanged = told
        picker.setRange(earliest: LocalDate(year: 2020, month: 1, day: 1), latest: last)
        picker.setDate(due)
        return picker
    }

    /// A day typed past the range is told at its end, and the field shows that day once the user leaves it - not
    /// before, so a year typed digit by digit is not taken from under the user's keys.
    func testADayTypedPastTheRangeStandsAtItsEndOnceTheUserLeaves() {
        var told: [LocalDate] = []
        let picker = picker { told.append($0) }
        defer { picker.release() }

        WebPage.enter("2035-03-03", into: picker.node)
        XCTAssertEqual(told, [last])
        XCTAssertEqual(WebPage.value(of: picker.node), "2035-03-03")

        WebPage.leave(picker.node)
        XCTAssertEqual(WebPage.value(of: picker.node), last.text)
    }

    /// A field the user empties tells nothing and shows the day the picker holds once left.
    func testAFieldLeftEmptyShowsTheDayHeld() {
        var told: [LocalDate] = []
        let picker = picker { told.append($0) }
        defer { picker.release() }

        WebPage.enter("", into: picker.node)
        WebPage.leave(picker.node)

        XCTAssertEqual(told, [])
        XCTAssertEqual(WebPage.value(of: picker.node), due.text)
    }

    /// A day typed past the limit the field already stands at chooses nothing: the day its state asks for is still the one it
    /// goes back to as the limit lifts.
    func testADayTypedPastTheLimitItStandsAtKeepsTheDayAskedFor() {
        var told: [LocalDate] = []
        let picker = picker { told.append($0) }
        defer { picker.release() }
        picker.setRange(earliest: nil, latest: LocalDate(year: 2026, month: 6, day: 10))
        XCTAssertEqual(WebPage.value(of: picker.node), "2026-06-10")

        WebPage.enter("2026-06-25", into: picker.node)
        WebPage.leave(picker.node)
        XCTAssertEqual(told, [])
        picker.setRange(earliest: nil, latest: nil)
        XCTAssertEqual(WebPage.value(of: picker.node), due.text)
    }

    /// The day the tree writes back after the user's pick is the one shown already: the field is left alone.
    func testTheDayToldIsNotWrittenBack() {
        var told: [LocalDate] = []
        let picker = picker { told.append($0) }
        defer { picker.release() }

        WebPage.enter("2035-03-03", into: picker.node)
        picker.setDate(last)

        XCTAssertEqual(WebPage.value(of: picker.node), "2035-03-03")
    }
}
