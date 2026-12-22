// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

/// An inset chain on UIKit's ZStack holders: each view at the place the host layer's one operation gives it.
@MainActor
final class UIKitInsetChainTests: XCTestCase {
    /// AN INSET CHAIN STANDS ITS VIEWS AT EXACT PLACES IN A PANEL: a heading 20 tall over the whole top, a rail 100
    /// wide under it, the content beside the rail - by the panel's own origin, the panel below another view, left to
    /// right and right to left.
    func testAnInsetChainStandsItsViewsAtExactPlaces() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let host = UIKitRuntime.running(reducesMotion: true) {
                VStack {
                    Text("Above").height(30)
                    Rectangle().fill(.red).id("content")
                        .safeAreaInset(edge: .start, spacing: 0) { Rectangle().fill(.green).width(100).id("rail") }
                        .safeAreaInset(edge: .top, spacing: 0) { Rectangle().fill(.blue).height(20).id("heading") }
                        .width(300).height(180).id("panel").layoutDirection(direction)
                }
            }
            defer { host.finish() }
            func view(_ id: String) -> UIView? {
                func find(_ element: MountedElement) -> MountedElement? {
                    element.id == .named(id) ? element : element.children.lazy.compactMap(find).first
                }
                return host.runtime.tree.root.flatMap(find).flatMap { ($0.native as? UIKitElement)?.view }
            }
            host.settle { host.frame(); return (view("rail")?.frame.width ?? 0) > 0 }
            func place(_ id: String) throws -> CGRect {
                let shown = try XCTUnwrap(view(id))
                return shown.convert(shown.bounds, to: try XCTUnwrap(view("panel")))
            }
            let rightToLeft = direction == .rightToLeft
            XCTAssertEqual(try place("heading"), CGRect(x: 0, y: 0, width: 300, height: 20), "\(direction)")
            XCTAssertEqual(try place("rail"), CGRect(x: rightToLeft ? 200 : 0, y: 20, width: 100, height: 160), "\(direction)")
            XCTAssertEqual(try place("content"), CGRect(x: rightToLeft ? 0 : 100, y: 20, width: 200, height: 160),
                           "\(direction)")
        }
    }

    /// A PAGE'S CHAIN STANDS ITS BANDS BELOW THE BARS AND ITS CONTENT UNDER THEM: a heading 35 tall at a stack page's
    /// content stands below the navigation bar, the scroller ignoring the top runs under both from the window's top,
    /// and keeps clear the bars' depth and the heading's at once.
    func testAPagesChainStandsItsBandsBelowTheBarsAndItsContentUnderThem() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top, spacing: 0) { Text("Heading").height(35).id("heading") }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        func view(_ id: String) -> UIView? {
            func find(_ element: MountedElement) -> MountedElement? {
                element.id == .named(id) ? element : element.children.lazy.compactMap(find).first
            }
            return host.runtime.tree.root.flatMap(find).flatMap { ($0.native as? UIKitElement)?.view }
        }
        host.settle { host.frame(); return (view("heading")?.frame.height ?? 0) > 0 }
        let heading = try XCTUnwrap(view("heading"))
        let window = try XCTUnwrap(heading.window)
        let bars = heading.convert(heading.bounds, to: window).minY
        XCTAssertGreaterThan(bars, 40, "below the status and navigation bars")
        let scroller = try XCTUnwrap(view("scroller") as? UIKitPageScroller)
        XCTAssertEqual(scroller.scroller.convert(scroller.scroller.bounds, to: window).minY, 0, accuracy: 1,
                       "under the bars")
        XCTAssertEqual(scroller.scroller.contentInset.top, bars + 35, accuracy: 1, "clear of both at once")
    }

    /// A BOUND EDGE INSIDE A PAGE'S CHAIN MOVES THE PAGE'S ROOM: the content's ignored edges a binding turns - no other
    /// change - let the scroller under the bars and the heading, and back out below them.
    func testABoundEdgeInsideAPagesChainMovesThePagesRoom() throws {
        let edges = State(wrappedValue: SafeAreaEdges())
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(edges.projectedValue)
                    .safeAreaInset(edge: .top, spacing: 0) { Text("Heading").height(35).id("heading") }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        func view(_ id: String) -> UIView? {
            func find(_ element: MountedElement) -> MountedElement? {
                element.id == .named(id) ? element : element.children.lazy.compactMap(find).first
            }
            return host.runtime.tree.root.flatMap(find).flatMap { ($0.native as? UIKitElement)?.view }
        }
        host.settle { host.frame(); return (view("heading")?.frame.height ?? 0) > 0 }
        let heading = try XCTUnwrap(view("heading"))
        let window = try XCTUnwrap(heading.window)
        let bars = heading.convert(heading.bounds, to: window).minY
        let scroller = try XCTUnwrap(view("scroller") as? UIKitPageScroller)
        let top = { scroller.scroller.convert(scroller.scroller.bounds, to: window).minY }
        XCTAssertEqual(top(), bars + 35, accuracy: 1, "below the bars and the heading")
        XCTAssertEqual(scroller.scroller.contentInset.top, 0, accuracy: 1)
        for (ignored, standing, clear) in [(SafeAreaEdges.top, 0.0, bars + 35), ([], bars + 35, 0)] {
            edges.wrappedValue = ignored
            host.settle { host.frame(); return abs(top() - standing) < 1 }
            XCTAssertEqual(top(), standing, accuracy: 1, "the scroller ignoring \(ignored.rawValue)")
            XCTAssertEqual(scroller.scroller.contentInset.top, clear, accuracy: 1, "its clearance ignoring \(ignored.rawValue)")
        }
    }

    /// UIKIT DRAWS THE EDGE UNDER AN INSET ITSELF: the scroller running under a heading shows the edge its page asks for,
    /// the heading named as standing over it, and the heading draws none of its own; content that scrolls not at all
    /// under it has the heading draw a blur under itself and a line over it, the scroller's name gone with it.
    func testUIKitDrawsTheEdgeUnderAnInset() throws {
        let (scrolls, treatment) = (State(wrappedValue: true), State(wrappedValue: ScrollEdgeTreatment.hard))
        let host = UIKitRuntime.running(reducesMotion: true) {
            Grid {
                if scrolls.wrappedValue {
                    ScrollView { Text("First row").height(900) }.id("scroller")
                } else {
                    Rectangle().fill(.red).id("still")
                }
            }
            .ignoresSafeArea(.top)
            .safeAreaInset(edge: .top, spacing: 0) { Text("Heading").height(35).id("heading") }
            .scrollEdge(treatment.wrappedValue, at: .top)
            .width(240).height(160).id("panel")
        }
        defer { host.finish() }
        func view(_ id: String) -> UIView? {
            (host.runtime.tree.root?.first(id: .named(id))?.native as? UIKitElement)?.view
        }
        host.settle { host.frame(); return (view("heading")?.frame.height ?? 0) > 0 }
        let layer = try XCTUnwrap(view("heading")?.superview as? UIKitZStackView)
        let scroller = try XCTUnwrap(view("scroller") as? UIKitPageScroller).scroller
        let named = { layer.interactions.compactMap { $0 as? UIScrollEdgeElementContainerInteraction } }
        XCTAssertEqual(named().map(\.edge), [.top])
        XCTAssertTrue(named().first?.scrollView === scroller, "the scroller passing under it")
        XCTAssertEqual(scroller.topEdgeEffect.shown, .hard)
        treatment.wrappedValue = .none
        host.settle { host.frame(); return scroller.topEdgeEffect.shown == .none }
        XCTAssertEqual(scroller.topEdgeEffect.shown, ScrollEdgeTreatment.none)
        scroller.contentOffset.y = 100
        XCTAssertNil(layer.insetGround, "none of its own")

        treatment.wrappedValue = .hard
        scrolls.wrappedValue = false
        host.settle { host.frame(); return layer.insetGround?.blur.isHidden == false }
        XCTAssertEqual(named().count, 0, "no scroller under it")
        let ground = try XCTUnwrap(layer.insetGround)
        XCTAssertEqual(ground.blur.frame, CGRect(x: 0, y: 0, width: 240, height: 35))
        XCTAssertEqual(ground.line.frame, CGRect(x: 0, y: 34, width: 240, height: 1))
        XCTAssertTrue(layer.subviews.first === ground.blur && layer.subviews.last === ground.line, "under and over it")
    }

    /// A KEYBOARD COMING UP STANDS A PAGE'S CHAIN ON IT: a foot 40 tall at a stack page's content stands on a keyboard
    /// 300 deep and on the screen's own foot as it goes, nothing of the application's changing; the scroller ignoring
    /// the bottom runs under both, keeping clear of each.
    func testAKeyboardComingUpStandsAPagesChainOnIt() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                ZStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(.bottom)
                    .safeAreaInset(edge: .bottom, spacing: 0) { Text("Foot").height(40).id("foot") }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        func view(_ id: String) -> UIView? {
            func find(_ element: MountedElement) -> MountedElement? {
                element.id == .named(id) ? element : element.children.lazy.compactMap(find).first
            }
            return host.runtime.tree.root.flatMap(find).flatMap { ($0.native as? UIKitElement)?.view }
        }
        host.settle { host.frame(); return (view("foot")?.frame.height ?? 0) > 0 }
        let foot = try XCTUnwrap(view("foot"))
        let window = try XCTUnwrap(foot.window)
        let screen = window.screen
        let scroller = try XCTUnwrap(view("scroller") as? UIKitPageScroller)
        let bottom = { (view: UIView) in view.convert(view.bounds, to: window).maxY }
        let system = window.safeAreaInsets.bottom
        for keyboard in [300.0, 0] {
            let frame = CGRect(x: 0, y: screen.bounds.maxY - keyboard, width: screen.bounds.width, height: max(keyboard, 1))
            NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification, object: nil, userInfo: [
                UIResponder.keyboardFrameEndUserInfoKey: NSValue(cgRect: frame),
                UIResponder.keyboardAnimationDurationUserInfoKey: 0.0,
            ])
            let over = max(system, keyboard)
            host.settle { host.frame(); return abs(bottom(foot) - (window.bounds.maxY - over)) < 1 }
            XCTAssertEqual(bottom(foot), window.bounds.maxY - over, accuracy: 1, "on what stands at the foot, \(keyboard)")
            XCTAssertEqual(bottom(scroller.scroller), window.bounds.maxY, accuracy: 1, "under both, \(keyboard)")
            XCTAssertEqual(scroller.scroller.contentInset.bottom, over + 40, accuracy: 1, "clear of each, \(keyboard)")
        }
    }
}
