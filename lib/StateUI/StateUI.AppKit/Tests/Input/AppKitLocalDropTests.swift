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

    /// The surface taken away during AppKit's drag clears its preview, and the part let go after performs nothing.
    func testASurfaceTakenAwayDuringTheDragClearsItsPreview() throws {
        let area = LocalDrag<Int>()
        let preview = State<Int?>(wrappedValue: nil)
        let showing = State(wrappedValue: true)
        var performed = 0
        let host = AppKitRuntime.running {
            VStack {
                if showing.wrappedValue {
                    ZStack {
                        Surface().dragValue(17, in: area).id("source")
                            .area(.absolute(Rect(x: 10, y: 10, width: 40, height: 40)))
                    }
                    .onLocalDrop(in: area, proposing: { _ in 2 }, preview: preview.projectedValue) { _ in performed += 1 }
                    .width(160).height(90).id("area")
                }
            }
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let surface = try XCTUnwrap(host.viewForTesting(id: .named("area")) as? AppKitZStackView)
        surface.frame.size = NSSize(width: 160, height: 90)
        surface.layoutSubtreeIfNeeded()
        // The test holds what AppKit's drag session holds - the drag source - and not the element it came from.
        let (native, start) = try { () throws -> (AppKitDragSource, NSPoint) in
            let source = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("source"))?.native as? AppKitElement)
            let view = try XCTUnwrap(source.view)
            return (try XCTUnwrap(source.dragSource), view.convert(NSPoint(x: 5, y: 5), to: nil))
        }()
        let destination = surface.convert(NSPoint(x: 90, y: 30), to: nil)
        native.partBegan(at: start)
        native.partMoved(to: destination)
        host.runtime.pump.turn()
        XCTAssertEqual(preview.wrappedValue, 2, "the surface proposes")

        showing.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertNil(host.runtime.tree.root?.first(id: .named("area")), "the surface is taken away")
        XCTAssertNil(preview.wrappedValue, "a surface taken away proposes nothing")

        native.partEnded(at: destination, phase: .ended)
        host.runtime.pump.turn()
        XCTAssertEqual(performed, 0, "nothing is performed")
    }

    /// A part let go counts as let go only over its own surface: with its window in front there and the surface the
    /// nearest under the point - not over another window covering it, nor beside the surface.
    func testAPartIsLetGoOnlyOverItsOwnSurface() throws {
        let area = LocalDrag<Int>()
        let host = AppKitRuntime.running {
            VStack {
                ZStack {
                    Surface().dragValue(17, in: area).id("source")
                        .area(.absolute(Rect(x: 10, y: 10, width: 40, height: 40)))
                }
                .onLocalDropUpdated(in: area) { _ in }
                .width(160).height(90).id("area")
                Text("Beside").height(40)
            }
        }
        defer {
            host.finish()
            AppKitDragSource.windowInFront = { NSWindow.windowNumber(at: $0, belowWindowWithWindowNumber: 0) }
        }
        host.runtime.pump.turn()
        let surface = try XCTUnwrap(host.viewForTesting(id: .named("area")) as? AppKitZStackView)
        let window = try XCTUnwrap(surface.window)
        window.contentView?.layoutSubtreeIfNeeded()
        let source = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("source"))?.native as? AppKitElement)
        let native = try XCTUnwrap(source.dragSource)
        let over = window.convertPoint(toScreen: surface.convert(NSPoint(x: 120, y: 60), to: nil))
        let beside = window.convertPoint(toScreen: surface.convert(NSPoint(x: 80, y: 120), to: nil))

        AppKitDragSource.windowInFront = { _ in window.windowNumber }
        XCTAssertTrue(native.isOverItsSurface(over, in: window), "over its surface")
        XCTAssertFalse(native.isOverItsSurface(beside, in: window), "beside the surface")
        AppKitDragSource.windowInFront = { _ in window.windowNumber + 1 }
        XCTAssertFalse(native.isOverItsSurface(over, in: window), "another window in front there")
    }
}
#endif
