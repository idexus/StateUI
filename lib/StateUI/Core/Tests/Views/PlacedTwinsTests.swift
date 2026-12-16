// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest
@testable import StateUI

/// A button, a menu or a toggle given its place takes what it took before its place: every method the public API
/// records for `Button` has its twin on `PlacedButton`, every one of `Menu`'s on `PlacedMenu` and of `Toggle`'s on
/// `PlacedToggle` and of `Link`'s on `PlacedLink`, but for what a view alone takes - named below, so a method gained by one and not the other says so.
@MainActor
final class PlacedTwinsTests: XCTestCase {
    /// The methods the record names for `type`, each as its name and labels and its signature, the type's own name
    /// and its placed twin's said `Self`: `isEnabled(_:) func isEnabled(_ state: Binding<Bool>) -> Self.Modified`.
    private func methods(of listed: String, type: String, placed: String, in record: String) -> [String: Set<String>] {
        var methods: [String: Set<String>] = [:]
        for line in record.split(separator: "\n") {
            let prefix = "swift.method \(listed)."
            guard line.hasPrefix(prefix), let colon = line.range(of: ": ") else { continue }
            let name = String(line[line.index(line.startIndex, offsetBy: prefix.count)..<colon.lowerBound])
            var signature = String(line[colon.upperBound...])
            for (pattern, said) in [("\\b\(placed)\\b", "Self"), ("\\b\(type)\\.Modified\\b", "Self"),
                                    ("\\b\(type)\\b", "Self"), ("\\bSelf\\.Modified\\b", "Self")] {
                signature = signature.replacingOccurrences(of: pattern, with: said, options: .regularExpression)
            }
            methods[name, default: []].insert(signature)
        }
        return methods
    }

    /// The signatures of `type` its twin has no equal of, by name, and the twin's no `type` has.
    private func unmatched(_ type: String, _ placed: String) throws -> (missing: Set<String>, extra: Set<String>) {
        let record = try APISurfaceTests.recorded()
        let own = methods(of: type, type: type, placed: placed, in: record)
        let twin = methods(of: placed, type: type, placed: placed, in: record)
        let missing = Set(own.filter { name, signatures in !signatures.isSubset(of: twin[name] ?? []) }.keys)
        let extra = Set(twin.filter { name, signatures in !signatures.isSubset(of: own[name] ?? []) }.keys)
        return (missing, extra)
    }

    /// What placing changes rather than keeps - a placed item's style is the bar's, by a key of `ToolbarButton` - and
    /// what every container declares itself: the one operation its modifiers are built from.
    private let theBars: Set<String> = ["style(_:)", "modified(_:)"]

    /// What a view alone takes - a page's furniture, a gesture, a handle, the keyboard, a place in a layout, content
    /// of its own and a part's look in its control's state - which a button or a menu keeps before its place, and
    /// which keeps it off a bar or is left out there.
    private let viewsAlone: Set<String> = [
        "alignment(horizontal:)",
        "alignment(horizontal:vertical:)",
        "alignment(vertical:)",
        "area(_:)",
        "backButtonTitle(_:)",
        "bottomView(scrollEdge:_:)",
        "control(_:)",
        "controlState(_:of:_:)",
        "dragText(_:)",
        "dragValue(_:in:)",
        "identityScope(keeping:)",
        "safeAreaInset(_:_:)",
        "gridColumn(_:)",
        "gridColumnSpan(_:)",
        "gridRow(_:)",
        "gridRowSpan(_:)",
        "interaction(_:)",
        "isDraggable(_:)",
        "isFocused(into:)",
        "layoutBody(_:)",
        "margin(_:)",
        "margin(horizontal:vertical:)",
        "margin(start:top:end:bottom:)",
        "menuBar(order:_:)",
        "onAppearing(_:)",
        "onAppearing(gate:_:)",
        "onAppearing(policy:_:)",
        "onControlStateChanged(_:_:)",
        "onControlStateChanged(_:gate:_:)",
        "onControlStateChanged(_:policy:_:)",
        "onDisappearing(_:)",
        "onDisappearing(gate:_:)",
        "onDisappearing(policy:_:)",
        "onDismissed(_:)",
        "onDismissed(gate:_:)",
        "onDismissed(policy:_:)",
        "onDragEnded(_:)",
        "onDragEnded(gate:_:)",
        "onDragEnded(policy:_:)",
        "onDragEntered(_:)",
        "onDragEntered(gate:_:)",
        "onDragEntered(policy:_:)",
        "onDragExited(_:)",
        "onDragExited(gate:_:)",
        "onDragExited(policy:_:)",
        "onDragStarting(_:)",
        "onDragStarting(gate:_:)",
        "onDragStarting(policy:_:)",
        "onDropped(_:)",
        "onDropped(files:_:)",
        "onDropped(files:gate:_:)",
        "onDropped(files:policy:_:)",
        "onDropped(gate:_:)",
        "onDropped(policy:_:)",
        "onFrameChanged(in:stage:_:)",
        "onFrameChanged(in:stage:gate:_:)",
        "onFrameChanged(in:stage:policy:_:)",
        "onKeyPressed(_:_:)",
        "onKeyPressed(_:gate:_:)",
        "onKeyPressed(_:policy:_:)",
        "onLinkOpened(_:)",
        "onLinkOpened(gate:_:)",
        "onLinkOpened(policy:_:)",
        "onLongPressed(minimum:_:)",
        "onLongPressed(minimum:gate:_:)",
        "onLongPressed(minimum:policy:_:)",
        "onNavigatedFrom(_:)",
        "onNavigatedFrom(gate:_:)",
        "onNavigatedFrom(policy:_:)",
        "onNavigatedTo(_:)",
        "onNavigatedTo(gate:_:)",
        "onNavigatedTo(policy:_:)",
        "onNavigatingFrom(_:)",
        "onNavigatingFrom(gate:_:)",
        "onNavigatingFrom(policy:_:)",
        "onPanUpdated(touchCount:_:)",
        "onPanUpdated(touchCount:gate:_:)",
        "onPanUpdated(touchCount:policy:_:)",
        "onPinchUpdated(_:)",
        "onPinchUpdated(gate:_:)",
        "onPinchUpdated(policy:_:)",
        "onPointerEntered(_:)",
        "onPointerEntered(gate:_:)",
        "onPointerEntered(policy:_:)",
        "onPointerExited(_:)",
        "onPointerExited(gate:_:)",
        "onPointerExited(policy:_:)",
        "onPointerMoved(_:)",
        "onPointerMoved(gate:_:)",
        "onPointerMoved(policy:_:)",
        "onPointerPressed(_:)",
        "onPointerPressed(gate:_:)",
        "onPointerPressed(policy:_:)",
        "onPointerReleased(_:)",
        "onPointerReleased(gate:_:)",
        "onPointerReleased(policy:_:)",
        "onRotationUpdated(_:)",
        "onRotationUpdated(gate:_:)",
        "onRotationUpdated(policy:_:)",
        "onSwiped(directions:threshold:_:)",
        "onSwiped(directions:threshold:gate:_:)",
        "onSwiped(directions:threshold:policy:_:)",
        "onTapped(count:_:)",
        "onTapped(count:gate:_:)",
        "onTapped(count:policy:_:)",
        "onWindowCloseRequested(_:)",
        "overlays(_:)",
        "pageBackground(_:)",
        "pageIcon(_:)",
        "pageTitle(_:)",
        "pageTitlePosition(_:)",
        "popover(isPresented:content:)",
        "popover(item:content:)",
        "setValue(_:whenDescribed:)",
        "sheet(isPresented:content:)",
        "sheet(item:content:)",
        "showsBackButton(_:)",
        "showsCloseButton(_:)",
        "showsNavigationBar(_:)",
        "showsTitle(_:)",
        "splitLength(_:)",
        "titleView(_:)",
        "toolbar(_:_:)",
        "transition(_:)",
        "transitionID(_:)",
        "transitionScope(_:)",
    ]

    func testAPlacedButtonTakesWhatTheButtonTook() throws {
        let (missing, extra) = try unmatched("Button", "PlacedButton")
        XCTAssertEqual(missing.subtracting(viewsAlone).subtracting(theBars).sorted(), [],
                       "a button's method a placed button lacks")
        XCTAssertEqual(extra.subtracting(theBars).sorted(), [], "a placed button's method no button takes")
    }

    func testAPlacedToggleTakesWhatTheToggleTook() throws {
        let (missing, extra) = try unmatched("Toggle", "PlacedToggle")
        XCTAssertEqual(missing.subtracting(viewsAlone).subtracting(theBars).sorted(), [],
                       "a toggle's method a placed toggle lacks")
        XCTAssertEqual(extra.subtracting(theBars).sorted(), [], "a placed toggle's method no toggle takes")
    }

    func testAPlacedLinkTakesWhatTheLinkTook() throws {
        let (missing, extra) = try unmatched("Link", "PlacedLink")
        XCTAssertEqual(missing.subtracting(viewsAlone).subtracting(theBars).sorted(), [],
                       "a link's method a placed link lacks")
        XCTAssertEqual(extra.subtracting(theBars).sorted(), [], "a placed link's method no link takes")
    }

    func testAPlacedMenuTakesWhatTheMenuTook() throws {
        let (missing, extra) = try unmatched("Menu", "PlacedMenu")
        XCTAssertEqual(missing.subtracting(viewsAlone).subtracting(theBars).sorted(), [],
                       "a menu's method a placed menu lacks")
        XCTAssertEqual(extra.subtracting(theBars).sorted(), [], "a placed menu's method no menu takes")
    }
}
