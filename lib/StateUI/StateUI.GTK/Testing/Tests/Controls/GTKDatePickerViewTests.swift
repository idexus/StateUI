// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

@MainActor
final class GTKDatePickerViewTests: XCTestCase {
    /// GTK's calendar offers every day: one the user picks past the range lands at its end, on the calendar, the
    /// button and the state alike.
    func testADayPickedPastTheRangeStandsAtItsEnd() throws {
        try onUIThread {
            let due = State(wrappedValue: LocalDate(year: 2026, month: 9, day: 25))
            let host = GTKRuntime.running {
                VStack {
                    DatePicker(due.projectedValue)
                        .minimum(LocalDate(year: 2026, month: 9, day: 1))
                        .maximum(LocalDate(year: 2026, month: 10, day: 31))
                }
            }
            let picker = try XCTUnwrap(host.views(GTKDatePickerView.self).first)
            let past = try XCTUnwrap(g_date_time_new_local(2026, 12, 24, 12, 0, 0))
            defer { g_date_time_unref(past) }

            gtk_calendar_set_date(picker.calendar.opaque, past)
            host.step()

            let end = LocalDate(year: 2026, month: 10, day: 31)
            XCTAssertEqual(picker.date, end, "the calendar")
            XCTAssertEqual(due.wrappedValue, end, "the state")
            let words = String(cString: gtk_label_get_text(picker.label.opaque))
            XCTAssertTrue(words.contains("31"), "the button: \(words)")
        }
    }

    /// A day not in the calendar leaves the day shown.
    func testADayNotInTheCalendarLeavesTheDayShown() throws {
        try onUIThread {
            let due = State(wrappedValue: LocalDate(year: 2026, month: 2, day: 27))
            let host = GTKRuntime.running { VStack { DatePicker(due.projectedValue) } }
            let picker = try XCTUnwrap(host.views(GTKDatePickerView.self).first)

            due.wrappedValue = LocalDate(year: 2026, month: 2, day: 31)
            host.step()

            XCTAssertEqual(picker.date, LocalDate(year: 2026, month: 2, day: 27))
        }
    }

    /// An arrow takes the calendar's day to the month beside it, and the picker with it: that day, clicked there, is the
    /// calendar's already and says nothing.
    func testAnArrowTakesTheDayToTheMonthBeside() throws {
        try onUIThread {
            let due = State(wrappedValue: LocalDate(year: 2026, month: 7, day: 15))
            var heard: [LocalDate] = []
            let host = GTKRuntime.running { VStack { DatePicker(due.projectedValue).onDateChanged { heard.append($0) } } }
            let picker = try XCTUnwrap(host.views(GTKDatePickerView.self).first)
            let arrows = Self.buttons(under: picker.calendar)
            XCTAssertGreaterThanOrEqual(arrows.count, 4, "a month's two arrows and a year's")

            GTKTestHost.emit(arrows[0].opaque, "clicked")
            host.step()

            XCTAssertEqual(picker.date, LocalDate(year: 2026, month: 6, day: 15), "the calendar's own day")
            XCTAssertEqual(due.wrappedValue, picker.date, "and the state's")
            XCTAssertEqual(heard, [picker.date], "heard once")
            let words = String(cString: gtk_label_get_text(picker.label.opaque))
            XCTAssertTrue(words.contains("6"), "the button writes it: \(words)")
        }
    }

    /// The buttons under `widget`, in order.
    private static func buttons(under widget: GTKWidget) -> [GTKWidget] {
        var found: [GTKWidget] = [], child = gtk_widget_get_first_child(widget)
        while let each = child {
            if g_type_check_instance_is_a(each.of(GTypeInstance.self), gtk_button_get_type()) != 0 { found.append(each) }
            found += buttons(under: each)
            child = gtk_widget_get_next_sibling(each)
        }
        return found
    }
}
