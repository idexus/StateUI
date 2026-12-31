// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@testable import StateUIWeb
import XCTest

/// The Web host moves frame by frame what its views present, and nothing else.
@MainActor
final class WebTravelingPropertiesTests: XCTestCase {
    func testTheTravelingPropertiesAreClosedAroundWhatTheHostPresents() {
        XCTAssertTrue(WebTravelingProperties.presents(.fill, on: .rectangle))
        XCTAssertTrue(WebTravelingProperties.presents(VisualElementContract.width.token, on: .rectangle))
        XCTAssertTrue(WebTravelingProperties.presents(.cornerRadius, on: .rectangle))
        XCTAssertTrue(WebTravelingProperties.presents(.opacity, on: .text))
        XCTAssertTrue(WebTravelingProperties.presents(.translationX, on: .button))
        XCTAssertTrue(WebTravelingProperties.presents(.value, on: .slider))
        XCTAssertTrue(WebTravelingProperties.presents(StackElementContract.spacing.token, on: .stack))
        XCTAssertFalse(WebTravelingProperties.presents(.value, on: .text))
        XCTAssertFalse(WebTravelingProperties.presents(WindowContract.width.token, on: .window),
            "the browser keeps its window")
        XCTAssertFalse(WebTravelingProperties.presents(PropertyKey("custom"), on: .text))
    }
}
