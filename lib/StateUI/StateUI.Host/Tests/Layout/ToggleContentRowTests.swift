// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A toggle's content beside its switch or its box, where its words stand.
final class ToggleContentRowTests: XCTestCase {
    private let bounds = Rect(x: 10, y: 20, width: 200, height: 40)
    private let mark = Size(width: 50, height: 30)

    /// A SWITCH STANDS AT THE ROW'S END and its content in the rest from the start - mirrored right to left.
    func testASwitchStandsAtTheEndItsContentFromTheStart() {
        let ltr = ToggleContentRow.place(in: bounds, form: .switch, mark: mark, gap: 8, direction: .leftToRight)
        XCTAssertEqual(ltr.mark, Rect(x: 160, y: 25, width: 50, height: 30))
        XCTAssertEqual(ltr.content, Rect(x: 10, y: 20, width: 142, height: 40))

        let rtl = ToggleContentRow.place(in: bounds, form: .switch, mark: mark, gap: 8, direction: .rightToLeft)
        XCTAssertEqual(rtl.mark, Rect(x: 10, y: 25, width: 50, height: 30))
        XCTAssertEqual(rtl.content, Rect(x: 68, y: 20, width: 142, height: 40))
    }

    /// A BOX STANDS AT THE ROW'S START and its content after it - mirrored right to left.
    func testABoxStandsAtTheStartItsContentAfterIt() {
        let ltr = ToggleContentRow.place(in: bounds, form: .checkbox, mark: mark, gap: 8, direction: .leftToRight)
        XCTAssertEqual(ltr.mark, Rect(x: 10, y: 25, width: 50, height: 30))
        XCTAssertEqual(ltr.content, Rect(x: 68, y: 20, width: 142, height: 40))

        let rtl = ToggleContentRow.place(in: bounds, form: .checkbox, mark: mark, gap: 8, direction: .rightToLeft)
        XCTAssertEqual(rtl.mark, Rect(x: 160, y: 25, width: 50, height: 30))
        XCTAssertEqual(rtl.content, Rect(x: 10, y: 20, width: 142, height: 40))
    }

    /// THE ROW IS AS WIDE AS ITS PARTS AND AS TALL AS THE TALLER; the content is offered what the mark leaves, and
    /// no room the row has not.
    func testTheRowMeasuresItsPartsAndOffersTheContentTheRest() {
        XCTAssertEqual(ToggleContentRow.size(content: Size(width: 100, height: 44), mark: mark, gap: 8),
                       Size(width: 158, height: 44))
        XCTAssertEqual(ToggleContentRow.size(content: Size(width: 100, height: 10), mark: mark, gap: 8).height, 30)
        XCTAssertEqual(ToggleContentRow.contentWidth(offered: 200, mark: mark, gap: 8), 142)
        XCTAssertEqual(ToggleContentRow.contentWidth(offered: 40, mark: mark, gap: 8), 0)
        XCTAssertNil(ToggleContentRow.contentWidth(offered: nil, mark: mark, gap: 8))
        let narrow = ToggleContentRow.place(
            in: Rect(x: 0, y: 0, width: 30, height: 30), form: .switch, mark: mark, gap: 8, direction: .leftToRight)
        XCTAssertEqual(narrow.content.width, 0)
    }
}
