// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import UIKit
import XCTest

/// UIKit's compact pickers in the rows an application stands them in.
@MainActor
final class UIKitDatePickerViewTests: XCTestCase {
    /// A PICKER ASKS FOR ITS OWN WIDTH: UIKit's answers the width it is offered, and a row offers no bound, so a day and a
    /// time beside each other stood endless, past the screen. Whether the row wraps or not, both stand whole on the page.
    func testADayAndATimeStandBesideEachOther() throws {
        let day = State(wrappedValue: LocalDate(year: 2026, month: 6, day: 1))
        let time = State(wrappedValue: LocalTime(hour: 9, minute: 15))
        for wraps in [false, true] {
            let host = UIKitRuntime.running(reducesMotion: true) {
                VStack {
                    HStack {
                        DatePicker(day.projectedValue)
                        TimePicker(time.projectedValue)
                    }
                    .spacing(12).wraps(wraps).width(350)
                }
            }
            defer { host.finish() }
            let pickers = host.views(UIDatePicker.self)
            XCTAssertEqual(pickers.count, 2)
            let frames = pickers.map { $0.convert($0.bounds, to: nil) }
            for frame in frames {
                XCTAssertTrue((40...250).contains(frame.width), "its own width: \(frame), wraps \(wraps)")
                XCTAssertTrue(try XCTUnwrap(pickers[0].window).bounds.contains(frame), "on the page: \(frame), wraps \(wraps)")
            }
            XCTAssertEqual(frames[0].midY, frames[1].midY, accuracy: 2, "in one row, wraps \(wraps)")
            XCTAssertGreaterThanOrEqual(frames[1].minX, frames[0].maxX, "one after the other, wraps \(wraps)")
        }
    }

    /// A PICKER IS AS WIDE AS THE VALUE IT SHOWS NOW: UIKit writes the new words as the picker lays itself out, and until then
    /// answers the size of the ones before, so a row held each day in the width of the day before it - the day written
    /// short, or the time under it. Whoever changes the value, each is written as it is with room to spare, both in one row.
    func testAPickerStandsAsWideAsTheValueItShows() throws {
        let day = State(wrappedValue: LocalDate(year: 2026, month: 5, day: 1))
        let time = State(wrappedValue: LocalTime(hour: 11, minute: 11))
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                HStack {
                    DatePicker(day.projectedValue)
                    TimePicker(time.projectedValue)
                }
                .spacing(12).wraps(true).alignment(horizontal: .center)
                Text("under")
            }
            .width(350)
        }
        defer { host.finish() }
        let days = try XCTUnwrap(host.views(UIKitDatePickerView.self).first)
        let times = try XCTUnwrap(host.views(UIKitTimePickerView.self).first)
        func words(_ view: UIView) -> [String] { (view as? UILabel).map { [$0.text ?? ""] } ?? view.subviews.flatMap(words) }
        /// What a picker of its own, with room to spare, writes for `date` in `mode`.
        func roomy(_ mode: UIDatePicker.Mode, _ date: Date) -> [String] {
            let picker = UIDatePicker(frame: CGRect(x: 0, y: 0, width: 320, height: 60))
            picker.dressCivil(mode)
            picker.date = date
            days.window?.addSubview(picker)
            defer { picker.removeFromSuperview() }
            picker.layoutIfNeeded()
            return words(picker)
        }
        /// Shows what changed as the application does: the run loop's one commit lays it out, nothing asked again.
        func check(_ said: String) {
            host.runtime.pump.turn()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
            XCTAssertEqual(words(days), roomy(.date, days.date), said)
            XCTAssertEqual(words(times), roomy(.time, times.date), said)
            XCTAssertEqual(days.convert(days.bounds, to: nil).midY, times.convert(times.bounds, to: nil).midY, accuracy: 2, "one row, \(said)")
        }
        let values = [(LocalDate(year: 2027, month: 6, day: 1), 9), (LocalDate(year: 2027, month: 6, day: 8), 9),
                      (LocalDate(year: 2027, month: 6, day: 22), 9),
                      (LocalDate(year: 2027, month: 11, day: 10), 23), (LocalDate(year: 2027, month: 2, day: 2), 1),
                      (LocalDate(year: 2027, month: 9, day: 30), 20), (LocalDate(year: 2027, month: 1, day: 12), 11)]
        for (value, hour) in values {
            (day.wrappedValue, time.wrappedValue) = (value, LocalTime(hour: hour, minute: 48))
            check("the program's \(value.text)")
        }
        for (value, hour) in values {
            days.date = try XCTUnwrap(UIDatePicker.instant(of: value))
            days.sendActions(for: .valueChanged)
            times.date = try XCTUnwrap(UIDatePicker.instant(of: LocalTime(hour: hour, minute: 7)))
            times.sendActions(for: .valueChanged)
            check("the user's \(value.text)")
            XCTAssertEqual(day.wrappedValue, value)
        }
    }

    /// Offered less than its own width, it asks for no more than it is offered.
    func testAPickerAsksForNoMoreThanItIsOffered() {
        let picker = UIKitDatePickerView()
        picker.setDay(LocalDate(year: 2026, month: 6, day: 1))
        let own = picker.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
        XCTAssertTrue((40...250).contains(own.width), "\(own)")
        XCTAssertGreaterThan(own.height, 20)
        XCTAssertLessThanOrEqual(picker.sizeThatFits(CGSize(width: 60, height: 100)).width, 60)
    }
}
