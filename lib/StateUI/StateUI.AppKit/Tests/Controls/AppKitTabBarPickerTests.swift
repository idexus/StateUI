// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A picker's pictures on AppKit's controls, and the bar of tabs it may be offered as.
@MainActor
final class AppKitTabBarPickerTests: XCTestCase {
    private static func picker(
        _ kind: PickerKind, _ place: Binding<String>, shows: TextAndIconShown = .automatic
    ) -> Picker {
        Picker(["Home", "Search", "Anywhere"], selection: place) { item in
            switch item {
            case "Home": Label(item, icon: .home)
            case "Search": Label(item, icon: .search)
            default: Label(item, icon: nil)
            }
        }
        .kind(kind).shows(shows)
    }

    /// The bar is the window's own row of tabs, on the system's glass: a capsule whose tabs share its width, each its
    /// picture beside its words.
    func testABarOfTabsIsAWindowsRowOfThemOnGlass() throws {
        let place = State(wrappedValue: "Search")
        let host = AppKitRuntime.running { VStack { Self.picker(.tabBar, place.projectedValue).width(420) } }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.nativeViews(AppKitSegmentedPickerView.self).first)
        let row = AppKitTabsView(frame: .zero).controlForTesting
        XCTAssertEqual(bar.segmentDistribution, row.segmentDistribution)
        XCTAssertEqual(bar.borderShape, row.borderShape)
        XCTAssertEqual(bar.trackingMode, row.trackingMode)
        XCTAssertEqual((0..<3).map { bar.label(forSegment: $0) }, ["Home", "Search", "Anywhere"])
        XCTAssertEqual((0..<3).map { bar.image(forSegment: $0) != nil }, [true, true, false])
        XCTAssertEqual(bar.selectedSegment, 1)

        let glass = try XCTUnwrap(host.nativeViews(NSGlassEffectView.self).first)
        host.runtime.pump.turn()
        host.layOutWindows()
        glass.superview?.layoutSubtreeIfNeeded()
        XCTAssertEqual(glass.frame.width, 420, accuracy: 0.5)
        XCTAssertEqual(glass.cornerRadius, glass.frame.height / 2, accuracy: 0.5)
        XCTAssertEqual(bar.frame.height, glass.frame.height - 8, accuracy: 0.5)

        bar.chooseForTesting(index: 2)
        XCTAssertEqual(place.wrappedValue, "Anywhere")
    }

    /// Out of sight, a value's words still name it to VoiceOver, on every form; a value with no picture shows its words.
    func testWordsOutOfSightNameTheValue() throws {
        for kind in PickerKind.allCases {
            let host = AppKitRuntime.running {
                VStack { Self.picker(kind, State(wrappedValue: "Home").projectedValue, shows: .iconOnly) }
            }
            defer { host.finish() }
            let choosing: (any AppKitChoosing)? = host.nativeViews(AppKitPickerView.self).first
                ?? host.nativeViews(AppKitSegmentedPickerView.self).first ?? host.nativeViews(AppKitRadioPickerView.self).first
            XCTAssertEqual(try XCTUnwrap(choosing).itemTitles, ["Home", "Search", "Anywhere"], "\(kind)")
        }
    }

    /// The field shows the selected value's picture where its words are out of sight, and the words of one with none.
    func testAFieldShowsAPictureOrTheWordsOfAValueWithNone() throws {
        let place = State(wrappedValue: "Home")
        let host = AppKitRuntime.running { VStack { Self.picker(.menu, place.projectedValue, shows: .iconOnly) } }
        defer { host.finish() }
        let menu = try XCTUnwrap(host.nativeViews(AppKitPickerView.self).first)
        let button = try XCTUnwrap(menu.presentedControl as? NSPopUpButton)
        XCTAssertEqual(button.imagePosition, .imageOnly)
        menu.chooseForTesting(index: 2)
        XCTAssertEqual(button.imagePosition, .noImage)
        menu.chooseForTesting(index: 1)
        XCTAssertEqual(button.imagePosition, .imageOnly)
        XCTAssertEqual(button.itemArray.map(\.title), ["Home", "Search", "Anywhere"], "the list's rows say their words")
    }
}
#endif
