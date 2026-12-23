// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A picker's values as pictures on UIKit: its bar of tabs is the bar a tabbed view shows, and words out of sight are said.
@MainActor
final class UIKitTabBarPickerTests: XCTestCase {
    private let places = ["Home", "Search", "Favorites"]

    private func label(_ place: String) -> Label {
        Label(place, icon: place == "Home" ? .home : place == "Search" ? .search : .heart)
    }

    /// `.tabBar` IS UIKIT'S OWN TAB BAR, each tab a value's picture over its words as a tabbed view's is; a tap selects the value,
    /// and the program's selection tells nobody.
    func testABarOfTabsIsUIKitsOwn() throws {
        let place = State(wrappedValue: "Search")
        var heard: [String] = []
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Picker(self.places, selection: place.projectedValue) { self.label($0) }.kind(.tabBar)
                    .onSelectionChanged { heard.append(place.wrappedValue) }
            }
        }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(UIKitTabBarPickerView.self).first)
        host.settle { bar.bounds.width > 0 }
        let items = try XCTUnwrap(bar.items)
        XCTAssertEqual(items.map(\.title), places)
        XCTAssertTrue(items.allSatisfy { $0.image != nil })
        XCTAssertTrue(bar.selectedItem === items[1])
        XCTAssertGreaterThan(bar.bounds.height, 40, "as tall as UIKit's bar asks to be")

        bar.tabBar(bar, didSelect: items[2])
        host.settle { place.wrappedValue == "Favorites" }
        XCTAssertEqual(heard, ["Favorites"])
        place.wrappedValue = "Home"
        host.settle { bar.selectedItem === items[0] }
        XCTAssertTrue(bar.selectedItem === items[0])
        XCTAssertEqual(heard, ["Favorites"], "the program's selection tells nobody")
    }

    /// WORDS OUT OF SIGHT ARE SAID: a segment's, a tab's, a menu's button's, by VoiceOver.
    func testWordsOutOfSightNameTheirPictures() throws {
        let place = State(wrappedValue: "Search")
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                ForEach(PickerKind.allCases) { kind in
                    Picker(self.places, selection: place.projectedValue) { self.label($0) }.kind(kind).shows(.iconOnly)
                }
            }
        }
        defer { host.finish() }
        host.settle { host.views(UIKitTabBarPickerView.self).first?.items?.count == 3 }
        let segments = try XCTUnwrap(host.views(UIKitSegmentedPickerView.self).first)
        XCTAssertEqual((0..<3).map { segments.imageForSegment(at: $0)?.accessibilityLabel }, places)
        XCTAssertEqual((0..<3).map { segments.titleForSegment(at: $0) }, [nil, nil, nil])
        let bar = try XCTUnwrap(host.views(UIKitTabBarPickerView.self).first)
        XCTAssertEqual(bar.items?.map { $0.accessibilityLabel ?? "" }, places)
        XCTAssertEqual(bar.items?.map { $0.title ?? "" }, ["", "", ""])
        let button = try XCTUnwrap(host.views(UIKitPickerView.self).first)
        XCTAssertEqual(button.configuration?.title, "")
        XCTAssertEqual(button.configuration?.image?.accessibilityLabel, "Search")
        XCTAssertEqual(button.menu?.children.map(\.title), places, "its list is read all the same")
        let radios = try XCTUnwrap(host.views(UIKitRadioPickerView.self).first)
        XCTAssertEqual(radios.arrangedSubviews.map { $0.accessibilityLabel ?? "" }, places)
    }

    /// A tab that comes later wears the look given, as those that stood do.
    func testATabThatComesLaterWearsTheLookGiven() throws {
        let (place, more) = (State(wrappedValue: "Home"), State(wrappedValue: false))
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Picker(more.wrappedValue ? self.places : Array(self.places.prefix(2)), selection: place.projectedValue) {
                    self.label($0)
                }
                .kind(.tabBar).font(.size(20))
            }
        }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(UIKitTabBarPickerView.self).first)
        host.settle { bar.items?.count == 2 }
        more.wrappedValue = true
        host.settle { bar.items?.count == 3 }
        let sizes = (bar.items ?? []).map { ($0.titleTextAttributes(for: .normal)?[.font] as? UIFont)?.pointSize }
        let first = try XCTUnwrap(sizes.first ?? nil)
        XCTAssertEqual(sizes, [first, first, first])
    }
}
