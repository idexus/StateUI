// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// The layouts that move: the stacks and the grid, whose room around and
/// between their children comes through the registry. What ARRANGES those
/// children is the host's, and stays there - as does a scroll view, whose view
/// is made with the host's own closures, and an absolute layout, whose
/// placement a binding carries.
@MainActor
final class AppKitLayoutRegistrationTests: XCTestCase {
    func testTurningAStackKeepsItsNativeViewAndChildren() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.properties[StackContract.orientation.token] = Orientation.horizontal.memberValue
        stack.children = .arranged([HostPatch(id: .named("child"), type: .button)])
        host.applyForTesting(tree(stack))
        let view = try XCTUnwrap(host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        let child = try XCTUnwrap(host.viewForTesting(id: .named("child")))
        XCTAssertEqual(view.orientation, .horizontal)

        var turned = HostPatch(id: .named("stack"), type: .stack)
        turned.properties[StackContract.orientation.token] = Orientation.vertical.memberValue
        host.applyForTesting(changedTree(turned))
        XCTAssertTrue(host.viewForTesting(id: .named("stack")) === view)
        XCTAssertTrue(host.viewForTesting(id: .named("child")) === child)
        XCTAssertEqual(view.orientation, .vertical)
    }

    /// The registry realizes the stacks and the grid, each with the members it
    /// takes - and claims nothing of the layouts it does not make.
    @MainActor
    func testTheRegistryRealizesTheStacksAndTheGrid() {
        let realization = AppKitRegistrations.registry.realization

        XCTAssertTrue(realization.elements.isSuperset(of: ["Stack", "Grid"]))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Stack", owner: "StackElement", member: "spacing")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Stack", owner: "PaddingElement", member: "padding")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Grid", owner: "Grid", member: "rows")))

        XCTAssertFalse(
            realization.elements.contains("ZStack"),
            "a ZStack's placement is carried by a binding, and is not the registry's yet")
    }

    /// A scroll view's members come through the registry though its VIEW IS
    /// THE HOST'S: the registry realizes the element and makes nothing for it,
    /// so the host's own arm - which binds the reports that go through a
    /// user transaction, and the request for display frames - still stands.
    @MainActor
    func testTheRegistryRealizesAScrollViewWithoutMakingIt() {
        let realization = AppKitRegistrations.registry.realization

        XCTAssertTrue(realization.elements.contains("ScrollView"))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "ScrollView", owner: "ScrollView", member: "orientations")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "ScrollView", owner: "ScrollView", member: "scrollOffset")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "ScrollView", owner: "PaddingElement", member: "padding")))

        XCTAssertNil(
            AppKitRegistrations.registry.makeView(
                for: .scrollView, sending: { _, _ in }, reporting: { _, _, _ in }),
            "the host makes this view, so the registry makes none for it")
    }

    /// A scroll view takes the members its registration names, and rests in
    /// its contract's default state where the tree describes none of them - a
    /// registration applies on CHANGE, so the view is born as the contract
    /// says rather than as AppKit would leave it.
    @MainActor
    func testAScrollViewTakesItsMembersAndRestsAtItsContractsDefault() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        let bare = HostPatch(id: .named("bare"), type: .scrollView)
        host.applyForTesting(tree(bare))

        let resting = try XCTUnwrap(host.viewForTesting(id: .named("bare")) as? AppKitScrollView)
        XCTAssertEqual(resting.orientations, .vertical, "the contract scrolls vertically unless told otherwise")
        XCTAssertTrue(resting.hasVerticalScroller, "which is a vertical scroller, described or not")

        var scroll = HostPatch(id: .named("scroll"), type: .scrollView)
        scroll.properties[.orientations] = .enumeration(Orientations.horizontal.rawValue)
        scroll.properties[.padding] = .numbers([4, 8, 12, 16])
        scroll.properties[.verticalScrollIndicator] = .enumeration(ScrollIndicatorVisibility.never.rawValue)
        host.applyForTesting(tree(scroll))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("scroll")) as? AppKitScrollView)
        XCTAssertEqual(native.orientations, .horizontal)
        XCTAssertEqual(native.padding.start, 4)
        XCTAssertEqual(native.padding.top, 8)
        XCTAssertEqual(native.padding.end, 12)
        XCTAssertEqual(native.padding.bottom, 16)
        XCTAssertFalse(native.hasVerticalScroller, "`.never` takes the bar away")
    }

    /// A stack takes the space between its children and the space inside its
    /// own edge, and follows the tree when either changes.
    @MainActor
    func testAStackTakesItsSpacingAndPadding() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.properties[StackElementContract.spacing.token] = .number(12)
        stack.properties[.padding] = .numbers([4, 8, 12, 16])
        host.applyForTesting(tree(stack))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        XCTAssertEqual(native.spacing, 12)
        XCTAssertEqual(native.padding.start, 4)
        XCTAssertEqual(native.padding.top, 8)
        XCTAssertEqual(native.padding.end, 12)
        XCTAssertEqual(native.padding.bottom, 16)

        var closer = HostPatch(id: .named("stack"), type: .stack)
        closer.properties[StackElementContract.spacing.token] = .number(2)
        host.applyForTesting(changedTree(closer))

        XCTAssertEqual(native.spacing, 2)
    }

    /// A grid takes its rows and columns as the kind-and-amount pairs they
    /// travel as, and the spacings between them.
    @MainActor
    func testAGridTakesItsRowsColumnsAndSpacings() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var grid = HostPatch(id: .named("grid"), type: .grid)
        // An auto length carries a 1 rather than nothing, so every length
        // crosses as the same two parts - a kind and a number (`GridLength`).
        grid.properties[.rows] = .values([
            .values([.enumeration(0), .number(40)]),
            .values([.enumeration(2), .number(1)]),
        ])
        grid.properties[.columns] = .values([
            .values([.enumeration(1), .number(1)]),
        ])
        grid.properties[GridContract.rowSpacing.token] = .number(6)
        grid.properties[.columnSpacing] = .number(9)
        host.applyForTesting(tree(grid))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("grid")) as? AppKitGridView)

        XCTAssertEqual(native.rows, Thresholds([.fixed(40), .automatic]))
        XCTAssertEqual(native.columns, Thresholds([.proportional(1)]))
        XCTAssertEqual(native.rowSpacing, 6)
        XCTAssertEqual(native.columnSpacing, 9)
    }
}
#endif
