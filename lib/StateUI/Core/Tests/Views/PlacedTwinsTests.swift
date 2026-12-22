// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest
@testable import StateUI

/// An item given its place on a bar takes what it took before: every method the public API records for a `Button`, a
/// `Link`, a `Menu`, a `Picker`, a `Toggle`, a `Text` and a `Label` is the placed one's too, but for what a view alone
/// takes - named below, so a method gained by one and not the other says so.
@MainActor
final class PlacedTwinsTests: XCTestCase {
    /// `signatures` with `type` - the element, or the placed one - said `Self`:
    /// `isEnabled(_:) func isEnabled(_ state: Binding<Bool>) -> Self`.
    private func said(_ names: [String: Set<String>], ofSelf type: String) -> [String: Set<String>] {
        names.mapValues { signatures in
            Set(signatures.map { original in
                var signature = original
                for (pattern, said) in [("Placed<(Item|Self)>", "Self"), ("\\b\(type)\\.Modified\\b", "Self"),
                                        ("\\b\(type)\\b", "Self"), ("\\bItem\\b", "Self"),
                                        ("\\bSelf\\.Modified\\b", "Self")] {
                    signature = signature.replacingOccurrences(of: pattern, with: said, options: .regularExpression)
                }
                return signature
            })
        }
    }

    /// The methods of `type` it lacks once placed, by name, and those it has placed alone.
    private func unmatched(_ type: String) throws -> (missing: Set<String>, extra: Set<String>) {
        let record = try APISurfaceTests.recorded()
        let own = said(RecordedMethods(of: type, in: record).names, ofSelf: type)
        let placed = said(RecordedMethods(of: "Placed", holding: type, in: record).names, ofSelf: type)
        let missing = Set(own.filter { name, signatures in !signatures.isSubset(of: placed[name] ?? []) }.keys)
        let extra = Set(placed.filter { name, signatures in !signatures.isSubset(of: own[name] ?? []) }.keys)
        return (missing, extra)
    }

    /// What every container declares itself: the one operation its modifiers are built from.
    private let everyContainers: Set<String> = ["modified(_:)"]

    /// What no bar shows, which an element takes before its place and its bar leaves out by name: a list's opening in
    /// content, the room words and a picture take there.
    private let noBars: Set<String> = [
        "iconSize(_:)", "iconSpacing(_:)", "isOpen(_:)", "maximumLines(_:)", "onClosed(_:)", "onClosed(gate:_:)",
        "onClosed(policy:_:)", "onOpened(_:)", "onOpened(gate:_:)", "onOpened(policy:_:)",
        "textAlignment(horizontal:vertical:)", "textAlignment(vertical:)",
    ]

    /// What a view alone takes - a page's furniture, a gesture, a handle, the keyboard, a place in a layout, content
    /// of its own and a part's look in its control's state - which a button or a menu keeps before its place, and
    /// which keeps it off a bar or is left out there.
    private let viewsAlone: Set<String> = [
        "alignment(horizontal:)",
        "alignment(horizontal:vertical:)",
        "alignment(vertical:)",
        "area(_:)",
        "backButtonTitle(_:)",
        "control(_:)",
        "controlState(_:of:_:)",
        "dragText(_:)",
        "dragValue(_:in:)",
        "frameKey(_:)",
        "identityScope(keeping:)",
        "safeAreaInset(edge:spacing:_:)",
        "scrollEdge(_:at:)",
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
        "onFramesChanged(for:_:)",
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
        "toolbar(_:_:)",
        "transition(_:)",
        "transitionID(_:)",
        "transitionScope(_:)",
    ]

    func testAPlacedItemTakesWhatItTook() throws {
        for type in ["Button", "Link", "Menu", "Picker", "Toggle", "Text", "Label"] {
            let (missing, extra) = try unmatched(type)
            // One set of entries on a menu, and a picker's; no press opens a menu on words.
            let menus: Set<String> = ["Menu", "Picker", "Text", "Label"].contains(type) ? ["contextMenu(_:)"] : []
            XCTAssertEqual(missing.subtracting(menus).subtracting(viewsAlone).subtracting(noBars).subtracting(everyContainers).sorted(), [],
                           "\(type)'s methods it lacks once placed")
            XCTAssertEqual(extra.subtracting(everyContainers).sorted(), [], "a placed \(type)'s methods it has not itself")
        }
    }
}
