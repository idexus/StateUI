// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A spacer's lengths along its stack: what it asks, how it grows and how it gives way - the numbers a browser's
/// flexbox gives the same row.
@MainActor
final class SpacerArithmeticTests: XCTestCase {
    /// A stack measured by its children counts a spacer at its preferred length, held within its bounds.
    func testAStackMeasuredByItsChildrenCountsASpacersPreferredLength() {
        let row = [Box(120, 10), spacer(preferred: 16), Box(40, 10)]
        XCTAssertEqual(measured(row, .horizontal), 176)
        XCTAssertEqual(measured([Box(10, 20), spacer(preferred: 40), Box(10, 20)], .vertical), 80)
        XCTAssertEqual(measured([spacer(preferred: 5, minimum: 20)], .horizontal), 20, "its minimum wins")
        XCTAssertEqual(measured([spacer(preferred: 80, maximum: 40)], .horizontal), 40, "its maximum wins")
        XCTAssertEqual(measured([Box(120, 10), spacer(), Box(40, 10)], .horizontal), 160, "a bare spacer asks none")
    }

    /// In room, every spacer grows from its own preferred length by one increment, each within its bounds.
    func testSpacersGrowFromTheirPreferredLengthsByOneIncrement() {
        XCTAssertEqual(lengths([spacer(preferred: 40), spacer(preferred: 10)], in: 150), [90, 60])
        XCTAssertEqual(lengths([spacer(preferred: 40), spacer(preferred: 10)], in: 100), [65, 35])
        XCTAssertEqual(lengths(mixed, in: 400), [78.75, 78.75, 10, 108.75, 83.75, 40])
        XCTAssertEqual(lengths(mixed, in: 140), [0, 50, 0, 30, 20, 40], "its own preferred length, bounded")
    }

    /// Short of room, spacers give it back in proportion to their preferred lengths, each down to its minimum.
    func testSpacersGiveBackInProportionToTheirPreferredLengths() {
        XCTAssertEqual(lengths([spacer(preferred: 40), spacer(preferred: 10)], in: 30), [24, 6])
        XCTAssertEqual(lengths([spacer(preferred: 40, minimum: 20), spacer(preferred: 10)], in: 40), [32, 8])
        XCTAssertEqual(lengths([spacer(preferred: 40, minimum: 20), spacer(preferred: 10)], in: 10), [20, 0])
        let short = lengths(mixed, in: 120)
        XCTAssertEqual(short[0], 0)
        XCTAssertEqual(short[1], 50)
        XCTAssertEqual(short[2], 0)
        XCTAssertEqual(short[3], 30 * 5 / 11, accuracy: 1e-9)
        XCTAssertEqual(short[4], 20)
        XCTAssertEqual(short[5], 80 * 5 / 11, accuracy: 1e-9)
    }

    /// A row short of room takes it from its spacers first, down to their minimums, and only then from its words.
    func testARowShortOfRoomTakesItFromItsSpacersBeforeItsWords() {
        var words = Box(120, 10)
        words.values.words = .bare
        words.wraps = true
        let row = [words, spacer(preferred: 16), Box(40, 10)]
        for (room, expected) in [(200.0, [120.0, 40, 40]), (176, [120, 16, 40]), (170, [120, 10, 40]),
                                 (150, [110, 0, 40]), (130, [90, 0, 40])] {
            let places = placed(row, .horizontal, in: room)
            XCTAssertEqual(places.map { $0?.width }, expected, "in \(room)")
        }
    }

    /// As its room grows, no spacer gets shorter and none jumps; placed in the size it measured, each stands at its
    /// own preferred length within its bounds.
    func testASpacersLengthFollowsItsRoomWithoutAJump() {
        var previous: [Double]?
        for room in stride(from: 0.0, through: 400, by: 1) {
            let now = lengths(mixed, in: room)
            if let previous {
                for (before, after) in zip(previous, now) {
                    XCTAssertGreaterThanOrEqual(after, before - 1e-9, "shorter at \(room)")
                    XCTAssertLessThanOrEqual(after - before, 1 + 1e-9, "a jump at \(room)")
                }
            }
            previous = now
        }
        XCTAssertEqual(lengths(mixed, in: measured(mixed, .horizontal)), [0, 50, 0, 30, 20, 40])
    }

    /// A wrapping row packs a spacer at its preferred length: a child after it that no longer fits breaks the line.
    func testAWrappingRowPacksASpacerAtItsPreferredLength() {
        let row = [Box(120, 10), spacer(preferred: 40), Box(40, 10)]
        let wide = placed(row, .horizontal, lines: .wrapped(), in: 200)
        XCTAssertEqual(wide[2], Rect(x: 160, y: 0, width: 40, height: 10), "one line")
        let narrow = placed(row, .horizontal, lines: .wrapped(), in: 170)
        XCTAssertEqual(narrow[2], Rect(x: 0, y: 10, width: 40, height: 10), "the button on the next line")
        XCTAssertEqual(narrow[1]?.width, 50, "the spacer takes what its line leaves")
        let column = [Box(10, 20), spacer(preferred: 40), Box(10, 20)]
        let tall = placed(column, .vertical, lines: .wrapped(), in: 70)
        XCTAssertEqual(tall[2], Rect(x: 10, y: 0, width: 10, height: 20), "the box in the next column")
    }

    /// A column gives its spacer its preferred length and more in room, less short of it.
    func testAColumnsSpacerGrowsAndGivesWayAlongIt() {
        let column = [Box(20, 20), spacer(preferred: 40), Box(20, 20)]
        for (room, expected) in [(100.0, 60.0), (80, 40), (60, 20), (40, 0)] {
            XCTAssertEqual(placed(column, .vertical, in: room)[1]?.height, expected, "in \(room)")
        }
    }

    /// A preferred length means nothing across its stack, nor where the spacer states its length along it.
    func testAPreferredLengthCountsAlongItsStackAlone() {
        var across = spacer()
        across.values.preferredHeight = 90
        let row = [Box(20, 10), across, Box(20, 10)]
        XCTAssertEqual(StackArithmetic.size(of: row, orientation: .horizontal, spacing: 0, padding: Insets(0),
            width: nil), Size(width: 40, height: 10))
        XCTAssertEqual(placed(row, .horizontal, in: 100)[1], Rect(x: 20, y: 0, width: 60, height: 20),
            "across, the row's breadth")

        var stated = spacer(preferred: 40)
        stated.values.width = 12
        XCTAssertEqual(measured([Box(20, 10), stated], .horizontal), 32)
        XCTAssertEqual(placed([Box(20, 10), stated], .horizontal, in: 200)[1]?.width, 12)
    }

    /// Bare, a minimum, a maximum, a preferred length, one below its minimum, one above its maximum.
    private var mixed: [Box] {
        [spacer(), spacer(minimum: 50), spacer(maximum: 10), spacer(preferred: 30), spacer(preferred: 5, minimum: 20),
         spacer(preferred: 80, maximum: 40)]
    }

    private func spacer(preferred: Double? = nil, minimum: Double? = nil, maximum: Double? = nil) -> Box {
        var box = Box(0, 0)
        box.values.grows = true
        box.values.preferredWidth = preferred
        box.values.preferredHeight = preferred
        box.values.minimumWidth = minimum
        box.values.minimumHeight = minimum
        box.values.maximumWidth = maximum
        box.values.maximumHeight = maximum
        return box
    }

    private func measured(_ items: [Box], _ axis: Orientation) -> Double {
        let size = StackArithmetic.size(of: items, orientation: axis, spacing: 0, padding: Insets(0), width: nil)
        return axis == .horizontal ? size.width : size.height
    }

    private func placed(
        _ items: [Box], _ axis: Orientation, lines: StackArithmetic.Lines = .one, in room: Double
    ) -> [Rect?] {
        let bounds = axis == .horizontal
            ? Rect(x: 0, y: 0, width: room, height: 20) : Rect(x: 0, y: 0, width: 20, height: room)
        return StackArithmetic.places(of: items, orientation: axis, spacing: 0, lines: lines, padding: Insets(0),
            in: bounds, direction: .leftToRight)
    }

    private func lengths(_ items: [Box], in room: Double) -> [Double] {
        placed(items, .horizontal, in: room).map { $0?.width ?? -1 }
    }
}

/// A child of a stated natural size; one that wraps is narrower when offered less, a line taller for each break.
private struct Box: LayoutChild {
    var values = LayoutValues()
    let natural: Size
    var wraps = false
    var isShown: Bool { true }

    init(_ width: Double, _ height: Double) {
        natural = Size(width: width, height: height)
    }

    func firstBaseline(offered width: Double?) -> Double? { nil }

    func size(offered width: Double?) -> Size {
        if wraps, let width, width > 0, width < natural.width {
            return Size(width: width, height: natural.height * (natural.width / width).rounded(.up))
        }
        return Size(
            width: values.boundedWidth(values.width ?? natural.width),
            height: values.boundedHeight(values.height ?? natural.height))
    }
}
