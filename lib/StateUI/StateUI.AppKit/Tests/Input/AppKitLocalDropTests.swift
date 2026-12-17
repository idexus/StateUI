// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit

@MainActor
final class AppKitLocalDropTests: XCTestCase {
    func testOnePrivateFormatAndOneReleaseAtTheSurfacePoint() throws {
        let area = LocalDrag<Int>()
        var phases: [GesturePhase] = [], locations: [Point] = []
        let host = AppKitRuntime.running {
            ZStack {
                Surface().dragValue(17, in: area).id("source")
                    .area(.absolute(Rect(x: 10, y: 10, width: 40, height: 40)))
            }
            .onLocalDropUpdated(in: area) { drop in
                XCTAssertEqual(drop.value, 17)
                phases.append(drop.phase)
                locations.append(drop.at)
            }
            .width(160).height(90).id("area")
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let surface = try XCTUnwrap(host.viewForTesting(id: .named("area")) as? AppKitZStackView)
        surface.frame.size = NSSize(width: 160, height: 90)
        surface.layoutSubtreeIfNeeded()
        XCTAssertTrue(surface.registeredDraggedTypes.contains(.localValue))
        XCTAssertEqual(AppKitDragSource.carriedPart().types, [.localValue])
        let source = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("source"))?.native as? AppKitElement)
        let native = try XCTUnwrap(source.dragSource), view = try XCTUnwrap(source.view)
        XCTAssertTrue(native.carriesPart)
        let start = view.convert(NSPoint(x: 5, y: 5), to: nil)
        let destination = surface.convert(NSPoint(x: 90, y: 30), to: nil)
        native.partBegan(at: start)
        native.partMoved(to: destination)
        native.partEnded(at: destination, phase: .ended)
        XCTAssertEqual(phases, [.began, .changed, .ended])
        XCTAssertEqual(locations.last, Point(x: 90, y: 30))
    }
}
#endif
