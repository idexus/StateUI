// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance
import XCTest

/// Where a view stands, as its handler hears it.
@MainActor
final class UIKitFrameReportTests: XCTestCase {
    /// A view says nothing of where it stands before a layout places it: the first report its handler hears is
    /// where it is laid out.
    @MainActor
    func testAViewSaysNothingBeforeItIsLaidOut() {
        let heard = Received<[Double]>()
        let host = UIKitRuntime.running {
            VStack {
                Rectangle()
                    .fill(.steelBlue)
                    .width(120)
                    .height(60)
                    .hearsLayoutFrame { heard.values.append($0) }
            }
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }
        host.settle { !heard.values.isEmpty }

        XCTAssertEqual(heard.values.first.map { Array($0.prefix(4)) }, [0, 0, 120, 60])
    }

    /// A view that joins a shown page says nothing before its layout either: a display frame comes before the
    /// layout pass that places it.
    @MainActor
    func testAViewThatJoinsSaysNothingBeforeItIsLaidOut() {
        let heard = Received<[Double]>()
        let shown = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            VStack {
                Text("above").height(20)
                if shown.wrappedValue {
                    Rectangle()
                        .fill(.steelBlue)
                        .width(120)
                        .height(60)
                        .hearsLayoutFrame { heard.values.append($0) }
                }
            }
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }
        shown.wrappedValue = true
        host.runtime.pump.turn()
        host.frame()
        host.settle { heard.values.count >= 2 || heard.values.first?[2] == 120 }

        XCTAssertEqual(heard.values.first.map { Array($0.prefix(4)) }, [0, 20, 120, 60])
    }

    /// A control UIKit sizes as it makes it - a stepper, a spinner, a date picker - says nothing before its layout
    /// places it either: the size it is born with is no layout's.
    @MainActor
    func testAControlBornWithASizeSaysNothingBeforeItIsLaidOut() {
        for element in ["Stepper", "Spinner", "DatePicker", "TimePicker"] {
            let heard = Received<[Double]>()
            let shown = State(wrappedValue: false)
            let host = UIKitRuntime.running {
                VStack {
                    Text("above").height(20)
                    if shown.wrappedValue {
                        Specimens.view(element, [
                            Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                            HearFrame(ViewContract.layoutFrame) { numbers in heard.values.append(numbers) },
                        ])
                    }
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            defer { host.finish() }
            shown.wrappedValue = true
            host.runtime.pump.turn()
            host.frame()
            host.settle { heard.values.last.map { Array($0.prefix(4)) } == [0, 20, 120, 40] }

            XCTAssertEqual(heard.values.map { Array($0.prefix(4)) }, [[0, 20, 120, 40]], element)
        }
    }

    /// The safe area is where a page's content may stand: under a stack's bar too, not the status bar alone - a view
    /// at the top corner of its page reads nothing from it.
    @MainActor
    func testAViewAtItsPagesTopCornerStandsAtTheSafeAreasCorner() throws {
        let heard = Received<[Double]>()
        let host = UIKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack {
                    Rectangle()
                        .fill(.steelBlue)
                        .width(120)
                        .height(60)
                        .hearsLayoutFrame { heard.values.append($0) }
                }
                .alignment(horizontal: .start, vertical: .top)
                .pageTitle("Top")
            } destination: { _ in Text("Below") }
        }
        defer { host.finish() }
        host.settle { (heard.values.last?[5] ?? 0) > 0 }

        let report = try XCTUnwrap(heard.values.last)
        XCTAssertGreaterThan(report[5], 60, "under the status bar and the stack's bar")
        XCTAssertEqual(Array(report[6...7]), [0, 0], "at the corner of the safe area")
    }

    /// A scroll moves what stands in the scroller: a view's place in the window is said again, though nothing laid
    /// it out anew - its place in its parent stays.
    @MainActor
    func testAScrollSaysWhereAViewStandsInTheWindow() throws {
        let heard = Received<[Double]>()
        let host = UIKitRuntime.running {
            ScrollView {
                VStack {
                    Rectangle()
                        .fill(.steelBlue)
                        .width(120)
                        .height(60)
                        .hearsLayoutFrame { heard.values.append($0) }
                    Rectangle()
                        .fill(.firebrick)
                        .width(120)
                        .height(3000)
                }
                .alignment(horizontal: .start)
            }
        }
        defer { host.finish() }
        host.settle { !heard.values.isEmpty }
        let before = try XCTUnwrap(heard.values.last)
        let scroller = try XCTUnwrap(host.views(UIKitScrollView.self).first?.scroller)

        scroller.setContentOffset(CGPoint(x: 0, y: 100), animated: false)
        host.frame()
        host.settle { heard.values.last?[5] != before[5] }

        let after = try XCTUnwrap(heard.values.last)
        XCTAssertEqual(after[5], before[5] - 100, "its place in the window moved with the scroll")
        XCTAssertEqual(Array(after.prefix(4)), Array(before.prefix(4)), "its place in its parent stays")
    }

    /// A list's scroll moves its rows with no layout: a view in a row says where it stands once the list moved - by
    /// less than a row, so no row coming into view lays anything out.
    @MainActor
    func testAViewInAListSaysWhereItStandsOnceTheListMoved() throws {
        let heard = Received<[Double]>()
        let host = UIKitRuntime.running {
            VStack {
                ItemsView(0..<100) { item in
                    Rectangle()
                        .fill(item == 2 ? .firebrick : .steelBlue)
                        .width(120)
                        .height(60)
                        .hearsLayoutFrame { if item == 2 { heard.values.append($0) } }
                }
                .width(200).height(300)
            }
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }
        host.settle { !heard.values.isEmpty }
        let before = try XCTUnwrap(heard.values.last)
        let list = try XCTUnwrap(host.views(UIKitItemsView.self).first)

        list.collection.setContentOffset(CGPoint(x: 0, y: 30), animated: false)
        host.settle { heard.values.last?[5] != before[5] }

        let after = try XCTUnwrap(heard.values.last)
        XCTAssertEqual(after[5], before[5] - 30, "30 higher in its window")
        XCTAssertEqual(Array(after.prefix(4)), Array(before.prefix(4)), "where it was in its cell")
    }

    /// A LIST'S FIRST ROW DRAWN SMALLER STANDS WHERE IT IS LAID OUT.
    @MainActor
    func testAFirstRowDrawnSmallerStandsWhereItIsLaidOut() throws {
        let scale = State(wrappedValue: 1.0)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                ItemsView(0..<30) { _ in
                    Rectangle().fill(.steelBlue)
                        .width(120).height(60)
                        .scale(scale.projectedValue)
                }
                .width(200).height(300)
            }
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }

        func row(_ index: Int) -> MountedElement? {
            host.runtime.tree.root?.first(type: .itemsView)?
                .children.dropFirst(index).first?.placed
        }

        host.layOut()
        host.settle { row(0)?.native.frameNumbers() != nil }

        let rows = try [0].map { try XCTUnwrap(row($0)) }
        let before = try rows.map {
            try XCTUnwrap($0.native.frameNumbers())
        }

        scale.wrappedValue = 0.5
        host.settle {
            guard let corner = rows[0].native.cornerAsDrawn else {
                return false
            }
            return abs(corner.y - before[0][5] - 15) < 0.1
        }

        for (index, item) in rows.enumerated() {
            let drawn = try XCTUnwrap(item.native.cornerAsDrawn)
            let after = try XCTUnwrap(item.native.frameNumbers())
            XCTAssertEqual(drawn.x, before[index][4] + 30, accuracy: 0.1)
            XCTAssertEqual(drawn.y, before[index][5] + 15, accuracy: 0.1)
            XCTAssertEqual(after[4], before[index][4], accuracy: 0.1,
                           "the scale moved the row's layout across")
            XCTAssertEqual(after[5], before[index][5], accuracy: 0.1,
                           "the scale moved the row's layout down")
        }
    }

    /// A PANEL SIZED BY A HAND STAYS WHERE ITS STACK PUTS IT, though what reads its size writes its words anew: read in
    /// the frame that lays it out, the words come under the width they say, and no place glides after the finger.
    @MainActor
    func testAPanelSizedByAHandStaysInTheMiddle() throws {
        let clock = DriverClock()
        let width = State(wrappedValue: 220.0)
        let host = UIKitRuntime.running(clock: clock) {
            ScrollView {
                VStack {
                    VStack {
                        GeometryReader { geometry in Text("\(Int(geometry.size.width))").id("words") }
                            .width(width.projectedValue).height(120).alignment(horizontal: .center).id("panel")
                    }
                    .id("parent")
                    Slider(width.projectedValue).minimum(140).maximum(340).id("slider")
                }
                .motionLaw(.eased(.milliseconds(500)), for: width.projectedValue)
            }
        }
        defer { host.finish() }
        func view(_ id: String) -> UIView? {
            (host.runtime.tree.root?.first(id: .named(id))?.native as? UIKitElement)?.view
        }
        host.settle { (view("panel")?.frame.width ?? 0) > 0 }
        for _ in 0..<10 {
            clock.now += 16
            host.frame()
            host.layOut()
        }
        func slider(_ view: UIView) -> UISlider? { (view as? UISlider) ?? view.subviews.lazy.compactMap(slider).first }
        let thumb = try XCTUnwrap(view("slider").flatMap(slider))
        let (panel, parent) = (try XCTUnwrap(view("panel")), try XCTUnwrap(view("parent")))
        thumb.sendActions(for: .touchDown)
        for step in 1...12 {
            thumb.value = Float(220 + step * 8)
            thumb.sendActions(for: .valueChanged)
            // UIKit lays some moves out before the display's frame, as a finger's come between two.
            if step % 4 == 0 { host.layOut() }
            clock.now += 16
            host.frame()
            host.layOut()
            XCTAssertEqual(panel.frame.width, CGFloat(220 + step * 8), accuracy: 0.5)
            XCTAssertEqual(panel.frame.midX, parent.bounds.midX, accuracy: 0.5, "in the middle, step \(step)")
            XCTAssertEqual((view("words") as? UIKitTextView)?.text, "\(220 + step * 8)", "its words the width drawn")
        }
        thumb.sendActions(for: .touchUpInside)
    }
}
