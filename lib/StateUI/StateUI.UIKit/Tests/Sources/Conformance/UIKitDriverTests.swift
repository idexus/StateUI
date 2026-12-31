// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIConformance
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import UIKit
import XCTest

/// What the conformance driver reads of a page is what the display's next pass shows.
@MainActor
final class UIKitDriverTests: XCTestCase {
    /// A place is read where UIKit lays the view out: a view a change moved, which no pass of UIKit's has laid out
    /// yet, is read where it goes.
    func testAPlaceIsReadWhereUIKitLaysTheViewOut() throws {
        let driver = UIKitDriver()
        defer { driver.close() }
        let clock = DriverClock()
        let width = State(wrappedValue: 40.0)
        let tree = driver.start(clock: clock, reducesMotion: false) {
            HStack {
                Rectangle()
                    .fill(.red)
                    .width(width.projectedValue)
                    .height(40)
                Rectangle()
                    .fill(.blue)
                    .width(40)
                    .height(40)
                    .id("after")
            }
            .spacing(0)
            .alignment(horizontal: .start, vertical: .top)
        }
        let after = try XCTUnwrap(tree.root?.first(id: .named("after")))
        let start = try driver.place(of: after).x

        width.wrappedValue = 100
        for _ in 0..<12 {
            clock.now += 16
            driver.frame()
        }
        XCTAssertEqual(try driver.place(of: after).x - start, 60, accuracy: 0.5)
    }

    /// A cell UIKit makes ahead of the list's sight stands hidden until it shows: what it holds has no place yet.
    func testWhatAHiddenCellHoldsHasNoPlaceYet() throws {
        let driver = UIKitDriver()
        defer { driver.close() }
        let tree = driver.start(clock: nil, reducesMotion: true) {
            ItemsView(0..<3) { Text("Item \($0)") }.width(200).height(200)
        }
        func text(in element: MountedElement) -> MountedElement? {
            element.type == .text ? element : element.children.lazy.compactMap { text(in: $0) }.first
        }
        var words: MountedElement? { tree.root.flatMap { text(in: $0) } }
        for _ in 0..<50 {
            guard words.flatMap({ try? driver.place(of: $0) }) == nil else { break }
            driver.step()
        }
        let element = try XCTUnwrap(words)
        let view = try XCTUnwrap((element.native as? UIKitElement)?.view)
        let cell = try XCTUnwrap(sequence(first: view, next: \.superview).first { $0 is UICollectionViewCell })
        XCTAssertNoThrow(try driver.place(of: element))

        cell.isHidden = true
        XCTAssertThrowsError(try driver.place(of: element)) { XCTAssertTrue($0 is NotPlaced) }
        XCTAssertThrowsError(try driver.drawnRect(of: element)) { XCTAssertTrue($0 is NotPlaced) }
    }
}
