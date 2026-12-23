// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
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
                XCTAssertTrue(UIScreen.main.bounds.contains(frame), "on the page: \(frame), wraps \(wraps)")
            }
            XCTAssertEqual(frames[0].midY, frames[1].midY, accuracy: 2, "in one row, wraps \(wraps)")
            XCTAssertGreaterThanOrEqual(frames[1].minX, frames[0].maxX, "one after the other, wraps \(wraps)")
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
