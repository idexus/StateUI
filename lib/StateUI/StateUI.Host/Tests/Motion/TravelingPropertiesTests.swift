// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What a host moves frame by frame: the properties its views present and whose values travel, and nothing else.
@MainActor
final class TravelingPropertiesTests: XCTestCase {
    /// A rectangle's fill, size and corners travel, as a view's opacity, a page's background, a line's transform, a
    /// window's place and an arrangement's bar colors do; a stepper's value, a map's opacity and a property no host
    /// knows arrive at once.
    func testTheSurfaceIsClosedAroundWhatAViewPresents() {
        for property: PropertyKey in [.fill, VisualElementContract.width.token, VisualElementContract.height.token, .cornerRadius] {
            XCTAssertTrue(TravelingProperties.presents(property, on: .rectangle), "\(property)")
        }
        XCTAssertTrue(TravelingProperties.presents(.opacity, on: .text))
        XCTAssertTrue(TravelingProperties.presents(.background, on: .page))
        XCTAssertTrue(TravelingProperties.presents(.geometryTransform, on: .line))
        XCTAssertTrue(TravelingProperties.presents(.x, on: .window))
        XCTAssertTrue(TravelingProperties.presents(.barBackground, on: .sidebarView))
        XCTAssertTrue(TravelingProperties.presents(.barForegroundColor, on: .tabView))

        XCTAssertFalse(TravelingProperties.presents(.value, on: .stepper))
        XCTAssertFalse(TravelingProperties.presents(.opacity, on: .map))
        XCTAssertFalse(TravelingProperties.presents(PropertyKey("custom"), on: .text))
    }

    /// A spacer's or a surface's box travels as a layout's does - what it is made of, its outline, its shape, its size
    /// - and it holds no padding to move.
    func testASpacersAndASurfacesBoxTravelAsALayoutsDoes() {
        for type: NodeType in [.spacer, .surface] {
            for property: PropertyKey in [
                .background, BorderElementContract.stroke.token, BorderElementContract.lineWidth.token, .shape, .opacity,
                VisualElementContract.width.token, .rotation,
            ] {
                XCTAssertTrue(TravelingProperties.presents(property, on: type), "\(type) \(property.name)")
            }
            XCTAssertFalse(TravelingProperties.presents(.padding, on: type), "\(type)")
        }
    }

    /// A spacer's preferred lengths travel, and a change to one stands its stack's children again; no other element
    /// has them to move.
    func testASpacersPreferredLengthsTravelAndArrangeItsStack() {
        for property in [SpacerContract.preferredWidth.token, SpacerContract.preferredHeight.token] {
            XCTAssertTrue(TravelingProperties.presents(property, on: .spacer), property.name)
            XCTAssertFalse(TravelingProperties.presents(property, on: .surface), property.name)
            XCTAssertTrue(MountedElement.arrangedProperties.contains(property), property.name)
        }
    }

    /// Every turn, scale and shift of a view's drawing travels - a tip about a flat view's axis as a turn in its
    /// plane does - and where it turns about arrives at once.
    func testEveryTurnScaleAndShiftOfADrawingTravels() {
        let moving = MountedElement.transformProperties.subtracting([.pivotX, .pivotY])
        for type: NodeType in [.text, .rectangle, .stack, .button, .image] {
            for property in moving.sorted(by: { $0.name < $1.name }) {
                XCTAssertTrue(TravelingProperties.presents(property, on: type), "\(property.name) on \(type.name)")
            }
            XCTAssertFalse(TravelingProperties.presents(.pivotX, on: type), "where \(type.name) turns about")
        }
    }

    /// What a host's toolkit paints only at rest arrives at once on that host, and the rest of the surface travels.
    func testWhatAToolkitPaintsAtRestArrivesAtOnce() {
        let atRest: [NodeType: Set<PropertyKey>] = [.text: [.padding, .background]]

        XCTAssertFalse(TravelingProperties.presents(.padding, on: .text, atRest: atRest))
        XCTAssertFalse(TravelingProperties.presents(.background, on: .text, atRest: atRest))
        XCTAssertTrue(TravelingProperties.presents(.textColor, on: .text, atRest: atRest))
        XCTAssertTrue(TravelingProperties.presents(.padding, on: .stack, atRest: atRest))
    }
}
