// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost

final class SplitSizingTests: XCTestCase {
    func testEmptyAndSinglePaneHaveNoDividers() {
        var sizing = SplitSizing()
        let empty = sizing.allocation([], orientation: .horizontal, available: 80, divider: 8)
        XCTAssertEqual(empty.lengths, [])
        XCTAssertEqual(empty.dividerOrigins, [])
        XCTAssertEqual(empty.extent, 0)
        let single = sizing.allocation([slot(1), slot(2, shown: false)], orientation: .horizontal, available: 80, divider: 8)
        XCTAssertEqual(single.ids, [.numbered(1)])
        XCTAssertEqual(single.lengths, [80])
        XCTAssertEqual(single.dividerOrigins, [])
    }

    func testOpposingLimitsClampOnlyTheSharesThatActuallyReachThem() {
        var sizing = SplitSizing()
        let slots = [slot(1, min: 20), slot(2, .proportional(10), max: 20), slot(3)]
        let placed = sizing.allocation(slots, orientation: .horizontal, available: 116, divider: 8)
        XCTAssertEqual(placed.lengths, [40, 20, 40])
        XCTAssertEqual(placed.dividerOrigins, [40, 68])
        XCTAssertEqual(placed.origins, [0, 48, 76])
    }

    func testGrowingPastTheMinimumDoesNotAddItToTheShare() {
        var sizing = SplitSizing()
        XCTAssertEqual(sizing.allocation([slot(1, min: 300), slot(2, min: 100)], orientation: .horizontal,
            available: 808, divider: 8).lengths, [400, 400])
        XCTAssertEqual(sizing.allocation([slot(1, .proportional(2)), slot(2, min: 380)], orientation: .horizontal,
            available: 1000, divider: 8).lengths, [612, 380])
    }

    func testOnlyTwoNeighborsChangeAndTheirSharesScaleWithTheWindow() {
        var sizing = SplitSizing()
        let slots = [slot(1), slot(2), slot(3)]
        let original = sizing.allocation(slots, orientation: .horizontal, available: 916, divider: 8)
        XCTAssertEqual(original.lengths, [300, 300, 300])
        XCTAssertTrue(sizing.resize(original, at: 0, by: 40))
        assertLengths(sizing.allocation(slots, orientation: .horizontal, available: 916, divider: 8), [340, 260, 300])
        assertLengths(sizing.allocation(slots, orientation: .horizontal, available: 1816, divider: 8), [680, 520, 600])
    }

    func testNewSlotUsesOneDeclaredShareAfterAUserResize() {
        var sizing = SplitSizing()
        var slots = [slot(1), slot(2)]
        let start = sizing.allocation(slots, orientation: .horizontal, available: 1000, divider: 0)
        XCTAssertTrue(sizing.resize(start, at: 0, by: 200))
        slots.append(slot(3))
        assertLengths(sizing.allocation(slots, orientation: .horizontal, available: 900, divider: 0), [420, 180, 300])
        slots[0] = slot(1, .fixed(100))
        assertLengths(sizing.allocation(slots, orientation: .horizontal, available: 900, divider: 0), [100, 300, 500])
    }

    func testAnAutomaticPaneKeepsItsNewAbsoluteLength() {
        var sizing = SplitSizing()
        let slots = [slot(1, .automatic, ideal: 260), slot(2)]
        let first = sizing.allocation(slots, orientation: .horizontal, available: 1000, divider: 8)
        XCTAssertEqual(first.lengths, [260, 732])
        XCTAssertTrue(sizing.resize(first, at: 0, by: 40))
        XCTAssertEqual(sizing.allocation(slots, orientation: .horizontal, available: 1200, divider: 8).lengths, [300, 892])
    }

    func testAfterCompressionAllAutomaticPanesKeepTheirStandingOnRelease() {
        var sizing = SplitSizing()
        let slots = (1...3).map { slot($0, .automatic, ideal: 100) }
        let start = sizing.allocation(slots, orientation: .vertical, available: 180, divider: 0)
        XCTAssertEqual(start.lengths, [60, 60, 60])
        XCTAssertTrue(sizing.resize(start, at: 0, by: 10))
        XCTAssertEqual(sizing.allocation(slots, orientation: .vertical, available: 180, divider: 0).lengths, [70, 50, 60])
    }

    func testMovingBesideASaturatedSharePreservesTheUnusedEnd() {
        var sizing = SplitSizing()
        let slots = [slot(1, .automatic, ideal: 200), slot(2, max: 300)]
        let first = sizing.allocation(slots, orientation: .horizontal, available: 800, divider: 0)
        XCTAssertEqual(first.slack, 300)
        XCTAssertTrue(sizing.resize(first, at: 0, by: 40))
        let next = sizing.allocation(slots, orientation: .horizontal, available: 800, divider: 0)
        XCTAssertEqual(next.lengths, [240, 260])
        XCTAssertEqual(next.slack, 300)
    }

    func testFixedAndOverflowingPanesStayWithinTheirOwnIntervals() {
        var sizing = SplitSizing()
        let slots = [slot(1, .fixed(100), min: 140), slot(2, min: 550)]
        let small = sizing.allocation(slots, orientation: .horizontal, available: 607, divider: 8)
        XCTAssertEqual(small.lengths, [100, 550])
        XCTAssertEqual(small.extent, 658)
        XCTAssertEqual(small.deltaRange(at: 0), 0...0)
        XCTAssertFalse(sizing.resize(small, at: 0, by: 20))
        XCTAssertNil(small.deltaRange(at: 1))
    }

    func testUnboundedRoomUsesTheNaturalSizeOfEachShare() {
        var sizing = SplitSizing()
        let slots = [slot(1, .fill, min: 30, ideal: 20), slot(2, .proportional(2), ideal: 150)]
        let natural = sizing.allocation(slots, orientation: .vertical, available: nil, divider: 8)
        XCTAssertEqual(natural.lengths, [30, 150])
        XCTAssertEqual(natural.extent, 188)
    }

    func testLargeFiniteNaturalSizesShareWhatFitsWithoutOverflowingTheirSum() {
        var sizing = SplitSizing()
        let slots = [slot(1, .automatic, ideal: .greatestFiniteMagnitude),
                     slot(2, .automatic, ideal: .greatestFiniteMagnitude)]
        assertLengths(sizing.allocation(slots, orientation: .vertical, available: 308, divider: 8), [150, 150])
    }

    func testSizesBelongToStableChildrenAndEachAxis() {
        var sizing = SplitSizing()
        let slots = [slot(1), slot(2)]
        let start = sizing.allocation(slots, orientation: .horizontal, available: 200, divider: 0)
        XCTAssertTrue(sizing.resize(start, at: 0, by: 20))
        XCTAssertEqual(sizing.allocation(slots, orientation: .vertical, available: 200, divider: 0).lengths, [100, 100])
        let reversed = sizing.allocation(slots.reversed(), orientation: .horizontal, available: 200, divider: 0)
        assertLengths(reversed, [80, 120])
        XCTAssertFalse(sizing.resize(start, at: 0, by: 10))
        _ = sizing.allocation([slot(1, shown: false), slot(2)], orientation: .horizontal, available: 200, divider: 0)
        assertLengths(sizing.allocation(slots, orientation: .horizontal, available: 200, divider: 0), [120, 80])
        _ = sizing.allocation([slot(2)], orientation: .vertical, available: 200, divider: 0)
        assertLengths(sizing.allocation(slots, orientation: .horizontal, available: 200, divider: 0), [200/1.8, 160/1.8])
    }

    func testAdjustmentCanRoundTripWithAnUnmeasuredAxis() {
        var source = SplitSizing()
        let slots = [slot(10), slot(20)]
        let start = source.allocation(slots, orientation: .vertical, available: 600, divider: 0)
        XCTAssertTrue(source.resize(start, at: 0, by: 50))
        let record = source.adjustment(for: .vertical)
        var replay = SplitSizing()
        replay.apply([record])
        _ = replay.allocation(slots, orientation: .horizontal, available: 600, divider: 0)
        XCTAssertEqual(replay.adjustment(for: .vertical), record)
        assertLengths(replay.allocation(slots, orientation: .vertical, available: 600, divider: 0), [350, 250])
    }

    func testCommittedTrailingSpaceSurvivesAChangeOfPanelKeysInTheSamePatch() {
        var sizing = SplitSizing()
        _ = sizing.allocation([slot(1), slot(2)], orientation: .horizontal, available: 300, divider: 0)
        sizing.apply([SplitAdjustment(orientation: .horizontal, sizes: [], slackWeight: 1)])
        let changed = sizing.allocation([slot(1), slot(3)], orientation: .horizontal, available: 300, divider: 0)
        assertLengths(changed, [100, 100])
        XCTAssertEqual(changed.slack, 100)
    }

    func testReconciliationInvalidatesADragWhoseNeighborWasRemoved() {
        var sizing = SplitSizing()
        let start = sizing.allocation([slot(1), slot(2)], orientation: .horizontal, available: 200, divider: 0)
        sizing.reconcile([slot(1)], orientation: .horizontal)
        XCTAssertFalse(sizing.resize(start, at: 0, by: 10))
    }

    func testFiniteLargeWeightsHaveFiniteCanonicalAdjustments() {
        let large = GridLength.proportional(Double.greatestFiniteMagnitude)
        let slots = [slot(1, large), slot(2, large)]
        var sizing = SplitSizing()
        let start = sizing.allocation(slots, orientation: .horizontal, available: 300, divider: 0)
        XCTAssertTrue(sizing.resize(start, at: 0, by: 50))
        let saved = sizing.adjustment(for: .horizontal)
        XCTAssertNotNil(SplitAdjustment(memberValue: saved.memberValue))
        assertLengths(sizing.allocation(slots, orientation: .horizontal, available: 300, divider: 0), [200, 100])
    }

    func testReturningToAZeroLengthShareDoesNotReopenItOnRelease() {
        var sizing = SplitSizing()
        let slots = [slot(1), slot(2)]
        let start = sizing.allocation(slots, orientation: .horizontal, available: 200, divider: 0)
        XCTAssertTrue(sizing.resize(start, at: 0, by: -500))
        assertLengths(sizing.allocation(slots, orientation: .horizontal, available: 200, divider: 0), [0, 200])
    }

    private func slot(_ id: Int, _ length: GridLength = .fill, min: Double = 0, max: Double? = nil,
                      ideal: Double = 0, shown: Bool = true) -> SplitSlot {
        SplitSlot(id: .numbered(id), length: length, minimum: min, maximum: max, ideal: ideal, isVisible: shown)
    }

    private func assertLengths(_ result: SplitAllocation, _ expected: [Double], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(result.lengths.count, expected.count, file: file, line: line)
        for (actual, wanted) in zip(result.lengths, expected) {
            XCTAssertEqual(actual, wanted, accuracy: 0.000_001, file: file, line: line)
        }
    }
}
