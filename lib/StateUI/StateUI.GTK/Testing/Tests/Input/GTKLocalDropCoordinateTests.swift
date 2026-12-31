// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver

@MainActor final class GTKLocalDropCoordinateTests: XCTestCase {
    func testAnEnclosingSourceCannotTakeItsDescendantsNativeDrag() throws {
        try onUIThread {
            let area = LocalDrag<Int>()
            var received: [Int] = []
            let host = GTKRuntime.running(reducesMotion: true) {
                ZStack {
                    HStack { Button("Child") { }.dragValue(1, in: area).id("child") }
                        .dragValue(2, in: area).id("parent")
                }
                .width(240).height(150)
                .onLocalDropUpdated(in: area) { drop in
                    if drop.phase == .ended { received.append(drop.value) }
                }
                .id("surface")
            }
            host.layOut()
            @MainActor func view(_ key: String) throws -> GTKView {
                try XCTUnwrap((host.runtime.tree.root?.first(id: .named(key))?.native as? GTKElement)?.view)
            }
            let child = try XCTUnwrap(try view("child").dragAndDrop)
            let parent = try XCTUnwrap(try view("parent").dragAndDrop)
            let surface = try view("surface")
            XCTAssertTrue(child.preparePart(nil, at: .zero))
            child.partBegan()
            XCTAssertFalse(parent.preparePart(nil, at: .zero))
            child.partMoved(to: Point(x: 80, y: 60), over: surface.widget)
            child.partEnded(taken: true)
            XCTAssertEqual(received, [1])
            XCTAssertTrue(parent.preparePart(nil, at: .zero))
            parent.partBegan()
            parent.partMoved(to: Point(x: 80, y: 60), over: surface.widget)
            parent.partEnded(taken: true)
            XCTAssertEqual(received, [1, 2])
        }
    }

    func testTheNativeButtonDragsFromItsContentToASurfaceInBorderCoordinates() throws {
        try onUIThread {
            let area = LocalDrag<Int>()
            var beginnings: [Point] = [], endings: [Point] = []
            let host = GTKRuntime.running(reducesMotion: true) {
                ZStack {
                    Button("Drag") { }.padding(12)
                        .dragValue(1, in: area)
                        .area(.absolute(Rect(x: 10, y: 10, width: 80, height: 50)))
                        .id("source")
                }
                .width(180).height(110)
                .onLocalDropUpdated(in: area) { drop in
                    if drop.phase == .began { beginnings.append(drop.at) }
                    if drop.phase == .ended { endings.append(drop.at) }
                }
                .id("surface")
            }
            host.layOut()
            @MainActor func view(_ key: String) throws -> GTKView {
                try XCTUnwrap((host.runtime.tree.root?.first(id: .named(key))?.native as? GTKElement)?.view)
            }
            let source = try view("source"), surface = try view("surface")
            let drag = try XCTUnwrap(source.dragAndDrop)
            var press = graphene_point_t(x: 3, y: 4), inSurface = graphene_point_t()
            XCTAssertNotEqual(gtk_widget_compute_point(source.widget, surface.widget, &press, &inSurface), 0)
            let start = Point(x: Double(inSurface.x), y: Double(inSurface.y))
            drag.preparePart(nil, at: Point(x: 3, y: 4))
            drag.partBegan()
            drag.partMoved(to: Point(x: 100, y: 70), over: surface.widget)
            drag.partEnded(taken: true)
            XCTAssertEqual(beginnings, [start])
            XCTAssertEqual(endings, [Point(x: 100, y: 70)])
            let global = try XCTUnwrap(source.frameReport(corner: source.cornerAsDrawn, safeArea: nil))
            let outer = try XCTUnwrap(surface.frameReport(corner: surface.cornerAsDrawn, safeArea: nil))
            XCTAssertEqual(global[4] - outer[4], 10, accuracy: 1)
            XCTAssertEqual(global[5] - outer[5], 10, accuracy: 1)
        }
    }

    /// A SURFACE SCROLLED UNDER A DRAG IS DROPPED ON WHERE THE POINTER STANDS.
    func testScrollingUnderADragCountsTheScrollOnce() throws {
        try onUIThread {
            let area = LocalDrag<Int>()
            var endings: [Point] = []

            let host = GTKRuntime.running(reducesMotion: true) {
                ScrollView {
                    ZStack {
                        Rectangle().width(40).height(40)
                            .area(.absolute(Rect(
                                x: 10, y: 60, width: 40, height: 40)))
                            .dragValue(1, in: area)
                            .id("source")
                    }
                    .width(180).height(500)
                    .onLocalDropUpdated(in: area) {
                        if $0.phase == .ended { endings.append($0.at) }
                    }
                    .id("surface")
                }
                .width(200).height(160)
            }
            defer { host.finish() }
            host.layOut()

            let source = try XCTUnwrap(host.view(id: .named("source")))
            let surface = try XCTUnwrap(host.view(id: .named("surface")))
            let scroll = try XCTUnwrap(host.views(GTKScrollView.self).first)
            let drag = try XCTUnwrap(source.dragAndDrop)
            let top = try XCTUnwrap(surface.cornerAsDrawn).y

            XCTAssertTrue(drag.preparePart(nil, at: Point(x: 5, y: 5)))
            drag.partBegan()
            drag.partMoved(to: Point(x: 50, y: 70), over: surface.widget)

            scroll.scroller.move(to: Point(x: 0, y: 40))
            host.settle { (surface.cornerAsDrawn?.y ?? top) < top - 39 }
            XCTAssertEqual(try XCTUnwrap(surface.cornerAsDrawn).y,
                           top - 40, accuracy: 0.5)

            drag.partMoved(to: Point(x: 50, y: 110), over: surface.widget)
            drag.partEnded(taken: true)

            XCTAssertEqual(endings.count, 1)
            XCTAssertEqual(try XCTUnwrap(endings.last).y, 110, accuracy: 0.5,
                           "the scroll was added to the drop twice")
        }
    }
}
