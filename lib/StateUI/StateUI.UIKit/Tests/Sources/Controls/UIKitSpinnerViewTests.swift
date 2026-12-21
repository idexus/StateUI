// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A spinner on UIKit: its indicator hides itself while still, inside a view whose `isHidden` the host keeps.
@MainActor
final class UIKitSpinnerViewTests: XCTestCase {
    /// A spinner the author hid stays hidden as it starts, and a shown one keeps its view shown while still: UIKit's
    /// indicator hides itself by its own `isHidden`, which is the host's for an element's view.
    @MainActor
    func testASpinnerHidesItsIndicatorNotTheViewTheHostShows() throws {
        let running = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            VStack {
                Spinner(running.projectedValue).isVisible(false)
                Spinner(running.projectedValue)
            }
        }
        defer { host.finish() }
        host.settle { false }
        let spinners = host.views(UIKitSpinnerView.self)
        XCTAssertEqual(spinners.map(\.isHidden), [true, false], "still")

        running.wrappedValue = true
        host.settle { spinners.allSatisfy(\.indicator.isAnimating) }
        XCTAssertEqual(spinners.map(\.isHidden), [true, false], "turning")
    }
}
