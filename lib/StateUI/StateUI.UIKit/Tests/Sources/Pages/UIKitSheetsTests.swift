// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A page presenting a sheet while `first`, which presents another in it while `second`.
@MainActor
private func sheetsOver(_ first: State<Bool>, _ second: State<Bool>) -> some View {
    Text("beneath")
        .sheet(isPresented: first.projectedValue) {
            Text("On sheet 1")
                .sheet(isPresented: second.projectedValue) { Text("On sheet 2") }
        }
}

/// A page whose button asks for a sheet and a question in one turn, and for a second sheet in it once answered.
private struct SheetAndQuestion: View {
    @Environment(\.window) private var window
    @State private var first = false
    @State private var second = false

    var body: some View {
        Button("Ask", policy: .ignoreWhileRunning) {
            first = true
            _ = try await window.confirm("Sure?", message: "Both come", accept: "Yes", cancel: "No")
            second = true
        }
        .sheet(isPresented: $first) {
            Text("On sheet 1").sheet(isPresented: $second) { Text("On sheet 2") }
        }
    }
}

/// A page whose button shares words, then asks a question once the sharing is answered.
private struct ShareThenAsk: View {
    @Environment(\.window) private var window

    var body: some View {
        Button("Share", policy: .ignoreWhileRunning) {
            _ = try await window.share(text: "Words")
            _ = try await window.confirm("Again?", message: "After the share", accept: "Yes", cancel: "No")
        }
    }
}

/// Pages a window presents over its page, as UIKit presents them.
@MainActor
final class UIKitSheetsTests: XCTestCase {
    /// A question asked in the turn a sheet is asked for stands, is answered, and the sheets asked for before and
    /// after come: the window's root presents everything, one at a time, and UIKit drops nothing.
    @MainActor
    func testAQuestionAskedWithASheetIsAnsweredAndEverySheetComes() throws {
        let host = UIKitRuntime.running(reducesMotion: false) { SheetAndQuestion() }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)

        host.views(UIKitButtonView.self).first?.sendActions(for: .primaryActionTriggered)
        host.settle { host.actToolkit.showing?.alert.viewIfLoaded?.window != nil }
        XCTAssertNotNil(host.actToolkit.showing?.alert.viewIfLoaded?.window, "the question stands")

        XCTAssertEqual(host.actToolkit.showing?.press(.accept, typing: nil), true)
        host.settle {
            root.presentedViewController?.presentedViewController?.viewIfLoaded?.window != nil
                && root.presentedViewController?.presentedViewController?.transitionCoordinator == nil
        }

        let first = root.presentedViewController, second = first?.presentedViewController
        XCTAssertFalse(first is UIAlertController, "the first sheet over the page")
        XCTAssertNotNil(second?.viewIfLoaded?.window, "the second over the first")
        XCTAssertFalse(second is UIAlertController)
    }

    /// A sheet as large as its loading page takes the standard size as a list comes to the page, and its page's again as the list
    /// goes.
    func testAListArrivingInAFittedSheetRestoresTheStandardSize() throws {
        struct Results: View {
            let ready: Binding<Bool>

            var body: some View {
                VStack {
                    Text("Results")
                    if ready.wrappedValue {
                        ItemsView(0..<50) { Text("Result \($0)") }
                    }
                }
            }
        }

        let ready = State(wrappedValue: false)
        let driver = UIKitDriver()
        _ = driver.start(clock: nil, reducesMotion: true) {
            Text("Under").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                VStack {
                    Results(ready: ready.projectedValue)
                }
            }
        }
        defer { driver.close() }
        let host = try XCTUnwrap(driver.runtime)
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        host.settle { root.presentedViewController?.viewIfLoaded?.window != nil }
        let sheet = try XCTUnwrap(root.presentedViewController)
        for _ in 0..<5 { driver.step() }
        XCTAssertGreaterThan(sheet.preferredContentSize.height, 0)

        ready.wrappedValue = true
        driver.turn()
        for _ in 0..<5 { driver.step() }
        XCTAssertEqual(sheet.preferredContentSize, .zero,
                       "the list inherited the loading page's fitted size")

        ready.wrappedValue = false
        driver.turn()
        host.settle { sheet.preferredContentSize.height > 0 }
        XCTAssertGreaterThan(sheet.preferredContentSize.height, 0)
    }

    /// A sheet closes over a row that faded out of its page, as the page does.
    func testASheetClosesOverARowThatFadedOut() throws {
        let details = State(wrappedValue: true)
        let driver = UIKitDriver()
        _ = driver.start(clock: nil, reducesMotion: false) {
            Text("Under").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                VStack {
                    Rectangle().width(300).height(200)
                    Rectangle().width(300).height(120).isVisible(details.projectedValue)
                }
                .spacing(0)
                .toolbar(.bottom) { Button("Keep") {} }
            }
        }
        defer { driver.close() }
        let host = try XCTUnwrap(driver.runtime)
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        host.settle { root.presentedViewController?.viewIfLoaded?.window != nil }
        let sheet = try XCTUnwrap(root.presentedViewController as? UINavigationController)
        for _ in 0..<5 { driver.step() }
        let before = sheet.preferredContentSize.height

        details.wrappedValue = false
        host.settle { sheet.preferredContentSize.height < before - 100 }
        XCTAssertEqual(sheet.preferredContentSize.height, before - 120, accuracy: 1, "it kept the room of the row that went")
    }

    /// A share sheet ended by its user - shared or not, as UIKit's own completion says - lets what comes after it
    /// pass over the window: the question asked next stands.
    @MainActor
    func testWhatComesAfterAShareSheetStands() throws {
        for shared in [true, false] {
            let host = UIKitRuntime.running(reducesMotion: false) { ShareThenAsk() }
            defer { host.finish() }

            host.views(UIKitButtonView.self).first?.sendActions(for: .primaryActionTriggered)
            // The first share sheet a run shows comes slowly, an iPad's as a popover slowest.
            let stands = { host.actToolkit.sharing?.controller?.viewIfLoaded?.window != nil }
            for _ in 0..<4 {
                guard !stands() else { break }
                host.settle(until: stands)
            }
            XCTAssertTrue(stands(), "the share sheet stands")
            // What UIKit does as the user ends the sheet: it goes, and its own completion says how it ended.
            let sheet = try XCTUnwrap(host.actToolkit.sharing?.controller)
            sheet.dismiss(animated: false)
            sheet.completionWithItemsHandler?(nil, shared, nil, nil)
            host.settle { host.actToolkit.showing?.alert.viewIfLoaded?.window != nil }

            XCTAssertNotNil(host.actToolkit.showing?.alert.viewIfLoaded?.window, "shared: \(shared), the question stands")
        }
    }

    /// A window whose scene iOS let go of and brought back shows its sheets again, and the next sheet asked for
    /// comes over them: nothing is left presented outside the window.
    @MainActor
    func testASceneBroughtBackShowsItsSheetsAgain() throws {
        let scene = try XCTUnwrap(TestScene.scene)
        let (first, second) = (State(wrappedValue: true), State(wrappedValue: false))
        let host = UIKitRuntime.running(reducesMotion: true) { sheetsOver(first, second) }
        defer { host.finish() }
        func root() -> UIViewController? { host.roster.windows.first?.1.window?.rootViewController }
        host.settle { root()?.presentedViewController?.viewIfLoaded?.window != nil }

        host.disconnect(scene)
        host.connect(scene)
        host.settle { root()?.presentedViewController?.viewIfLoaded?.window != nil }
        XCTAssertNotNil(root()?.presentedViewController?.viewIfLoaded?.window, "the sheet stands again")
        XCTAssertNotNil(root()?.presentedViewController?.presentationController?.delegate, "and is heard as it goes")

        second.wrappedValue = true
        host.settle { root()?.presentedViewController?.presentedViewController?.viewIfLoaded?.window != nil }
        XCTAssertNotNil(
            root()?.presentedViewController?.presentedViewController?.viewIfLoaded?.window, "the next comes over it")
    }

    /// Sheets the window starts with stand each over the one before, as UIKit presents over a controller only once
    /// it stands.
    @MainActor
    func testSheetsTheWindowStartsWithStandEachOverTheOneBefore() throws {
        let (first, second) = (State(wrappedValue: true), State(wrappedValue: true))
        let host = UIKitRuntime.running(reducesMotion: true) { sheetsOver(first, second) }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)

        host.settle { root.presentedViewController?.presentedViewController != nil }

        XCTAssertNotNil(root.presentedViewController, "the first sheet over the page")
        XCTAssertNotNil(root.presentedViewController?.presentedViewController, "the second over the first")
    }

    /// A sheet asks UIKit to stand as large as its page - here its least, the words being few - and one holding a
    /// stack, whose pages come and go, at UIKit's own size.
    @MainActor
    func testASheetAsksTheSizeOfItsPageAndAStacksUIKitsOwn() throws {
        let first = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) { sheetsOver(first, State(wrappedValue: false)) }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        host.settle { root.presentedViewController?.viewIfLoaded?.window != nil }
        XCTAssertEqual(root.presentedViewController?.preferredContentSize, CGSize(width: 320, height: 180))

        let stacked = UIKitRuntime.running(reducesMotion: true) {
            Text("beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text("Root") } destination: { _ in Text("Next") }
            }
        }
        defer { stacked.finish() }
        let stackRoot = try XCTUnwrap(stacked.roster.windows.first?.1.window?.rootViewController)
        stacked.settle { stackRoot.presentedViewController?.viewIfLoaded?.window != nil }
        XCTAssertEqual(stackRoot.presentedViewController?.preferredContentSize, .zero, "UIKit's own size")
    }

    /// A sheet stands as the platform's own: a card in the middle of a wide screen - an iPad's - and rising from
    /// the bottom of a narrow one, never a page over the whole of a wide screen.
    @MainActor
    func testASheetStandsAsThePlatformsSheet() throws {
        let first = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) { sheetsOver(first, State(wrappedValue: false)) }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        host.settle { root.presentedViewController?.viewIfLoaded?.window != nil }
        let sheet = try XCTUnwrap(root.presentedViewController)

        XCTAssertEqual(sheet.modalPresentationStyle, .formSheet)
        if root.traitCollection.horizontalSizeClass == .regular {
            XCTAssertLessThan(sheet.view.frame.width, root.view.bounds.width * 0.8, "a card in the middle")
        }
    }

    /// Presenting sheets, moving as UIKit moves them, tells the window nothing: only the user's swipe does.
    @MainActor
    func testSheetsPresentedWithMotionTellTheWindowNothing() throws {
        let (first, second) = (State(wrappedValue: true), State(wrappedValue: true))
        let host = UIKitRuntime.running(reducesMotion: false) { sheetsOver(first, second) }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)

        host.settle { root.presentedViewController?.presentedViewController != nil }
        let settled = Date(timeIntervalSinceNow: 1)
        host.settle { Date() > settled }

        XCTAssertEqual([first.wrappedValue, second.wrappedValue], [true, true])
        XCTAssertNotNil(root.presentedViewController?.presentedViewController, "both still stand")
    }

    /// A window whose sheets were still coming as it went leaves the next window's sheets to come as asked.
    @MainActor
    func testTheNextWindowsSheetsComeAfterOneWhoseSheetsWereMoving() throws {
        let (one, two) = (State(wrappedValue: false), State(wrappedValue: false))
        let before = UIKitRuntime.running(reducesMotion: false) { sheetsOver(one, two) }
        (one.wrappedValue, two.wrappedValue) = (true, true)
        before.settle { before.roster.windows.first?.1.window?.rootViewController?.presentedViewController != nil }
        before.finish()

        let (first, second) = (State(wrappedValue: true), State(wrappedValue: true))
        let host = UIKitRuntime.running(reducesMotion: false) { sheetsOver(first, second) }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        host.settle { root.presentedViewController?.presentedViewController != nil }

        XCTAssertEqual([first.wrappedValue, second.wrappedValue], [true, true], "nothing told the window they went")
        XCTAssertNotNil(root.presentedViewController?.presentedViewController, "both came")
    }

    /// A sheet asked for while the one before is still coming, and already asked to go, comes once that one has
    /// gone: UIKit presents nothing over a controller whose sheet is still moving, and drops what it is asked.
    @MainActor
    func testASheetAskedForWhileTheOneBeforeStillMovesComesOnceItHasGone() throws {
        let (one, two) = (State(wrappedValue: false), State(wrappedValue: false))
        let host = UIKitRuntime.running(reducesMotion: false) {
            VStack {
                Text("beneath").sheet(isPresented: one.projectedValue) { Text("On sheet 1") }
                Text("beside").sheet(isPresented: two.projectedValue) { Text("On sheet 2") }
            }
        }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        let shown = Date(timeIntervalSinceNow: 0.5)
        host.settle { Date() > shown }
        let stands = { host.views(UIKitTextView.self).first { $0.text == "On sheet 2" }?.window != nil }

        one.wrappedValue = true
        host.runtime.pump.turn()
        XCTAssertEqual(root.presentedViewController?.isBeingPresented, true, "the first sheet is on its way in")
        one.wrappedValue = false
        host.runtime.pump.turn()
        two.wrappedValue = true
        host.runtime.pump.turn()
        let given = Date(timeIntervalSinceNow: 3)
        host.settle { stands() || Date() > given }

        XCTAssertTrue(stands(), "the second sheet never stood in the window")
    }

    /// A sheet UIKit takes away without telling the presentation's delegate - an iPad's form sheets over one
    /// another, swiped down one by one - still writes false onto its state, and asked for again it stands again.
    @MainActor
    func testASheetUIKitTakesAwayUntoldWritesItsState() throws {
        let (first, second) = (State(wrappedValue: true), State(wrappedValue: true))
        let host = UIKitRuntime.running(reducesMotion: true) { sheetsOver(first, second) }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        host.settle { root.presentedViewController?.presentedViewController != nil }

        try XCTUnwrap(root.presentedViewController).dismiss(animated: false)
        host.settle { !second.wrappedValue }
        XCTAssertEqual([first.wrappedValue, second.wrappedValue], [true, false], "the top one went")

        root.dismiss(animated: false)
        host.settle { !first.wrappedValue }
        XCTAssertFalse(first.wrappedValue, "the last one went")

        first.wrappedValue = true
        host.runtime.pump.turn()
        host.settle { root.presentedViewController != nil }
        XCTAssertNotNil(root.presentedViewController, "asked again, it stands again")
    }

    /// The user swiping the top sheet down takes it away: false onto its state, the one under it staying.
    @MainActor
    func testTheUsersSwipeTakesTheTopSheetAway() throws {
        let (first, second) = (State(wrappedValue: true), State(wrappedValue: true))
        let host = UIKitRuntime.running(reducesMotion: true) { sheetsOver(first, second) }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        host.settle { root.presentedViewController?.presentedViewController != nil }
        let top = try XCTUnwrap(root.presentedViewController?.presentedViewController)
        let presentation = try XCTUnwrap(top.presentationController)
        guard case .dismissSheets(let pages)? = host.roster.windows.first?.1.shownWindow.backNavigation else {
            return XCTFail("the window's way back is its top sheet")
        }
        XCTAssertEqual(pages.count, 1)

        top.presentingViewController?.dismiss(animated: false)
        presentation.delegate?.presentationControllerDidDismiss?(presentation)
        host.settle { !second.wrappedValue && root.presentedViewController?.presentedViewController == nil }

        XCTAssertEqual([first.wrappedValue, second.wrappedValue], [true, false])
        XCTAssertNotNil(root.presentedViewController, "the first stays")
        XCTAssertNil(root.presentedViewController?.presentedViewController)
    }

    /// A sheet standing at its page's size has room for the bar at the page's foot as well.
    @MainActor
    func testASheetsSizeHoldsTheBarAtItsPagesFoot() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                VStack { Text("Draft").width(300).height(300) }.toolbar(.bottom) { Button("Keep") {} }
            }
        }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        host.settle { root.presentedViewController?.viewIfLoaded?.window != nil }
        let navigation = try XCTUnwrap(root.presentedViewController as? UINavigationController)

        XCTAssertFalse(navigation.isToolbarHidden)
        XCTAssertGreaterThan(navigation.preferredContentSize.height, 300, "the bar takes its height beside the page's")
    }

    /// What covers a sheet for a moment is no room its corners take: the size asked for stays the page's and the bar's.
    @MainActor
    func testASheetAsksNothingForWhatCoversItAWhile() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                VStack { Text("Draft").width(300).height(300) }.toolbar(.bottom) { Button("Keep") {} }
            }
        }
        defer { host.finish() }
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        host.settle { root.presentedViewController?.viewIfLoaded?.window != nil }
        let navigation = try XCTUnwrap(root.presentedViewController as? UINavigationController)
        let page = try XCTUnwrap(navigation.topViewController)
        for _ in 0..<5 { host.layOut(); host.frame() }
        let asked = navigation.preferredContentSize

        for inset in [30.0, 0] {
            page.additionalSafeAreaInsets.top = inset
            for _ in 0..<3 { host.layOut(); host.frame() }
        }
        XCTAssertEqual(navigation.preferredContentSize, asked, "the sheet kept a room nothing takes any more")
    }

    /// A sheet as large as its page follows the page as it grows and as it shrinks, with nothing on its bars changing.
    func testAFittedSheetGrowsWithItsFormWithoutABarChange() throws {
        let height = State(wrappedValue: 200.0)
        let driver = UIKitDriver()
        _ = driver.start(clock: nil, reducesMotion: true) {
            Text("Under").sheet(
                isPresented: State(wrappedValue: true).projectedValue
            ) {
                VStack {
                    Rectangle().width(300).height(height.projectedValue)
                }
                .toolbar(.bottom) { Button("Keep") {} }
            }
        }
        defer { driver.close() }
        let host = try XCTUnwrap(driver.runtime)
        let root = try XCTUnwrap(host.roster.windows.first?.1.window?.rootViewController)
        host.settle { root.presentedViewController?.viewIfLoaded?.window != nil }
        let sheet = try XCTUnwrap(root.presentedViewController as? UINavigationController)
        for _ in 0..<5 { driver.step() }
        let before = sheet.preferredContentSize.height
        XCTAssertGreaterThan(before, 200)

        height.wrappedValue = 320
        host.settle { sheet.preferredContentSize.height >= before + 119 }
        XCTAssertEqual(sheet.preferredContentSize.height, before + 120,
                       accuracy: 1, "the sheet kept the old form's height")

        height.wrappedValue = 200
        host.settle { abs(sheet.preferredContentSize.height - before) < 1 }
        XCTAssertEqual(sheet.preferredContentSize.height, before, accuracy: 1)
    }

    /// Sheets asked for together all stand after a scene that left between two of them comes back.
    func testAReconnectKeepsTheRestOfTheRequestedSheets() throws {
        let scene = try XCTUnwrap(TestScene.scene)
        let first = State(wrappedValue: false)
        let second = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) {
            sheetsOver(first, second)
        }
        defer { host.finish() }
        let owner = try XCTUnwrap(host.roster.windows.first?.1)
        let root = try XCTUnwrap(owner.window?.rootViewController)
        host.settle { root.viewIfLoaded?.window != nil }

        first.wrappedValue = true
        host.settle { root.presentedViewController != nil }
        XCTAssertEqual(owner.shownWindow.sheets.count, 2)
        let one = try XCTUnwrap(root.presentedViewController)
        guard one.presentedViewController == nil else {
            throw XCTSkip("both presentations already completed")
        }

        host.disconnect(scene)
        host.connect(scene)
        host.settle {
            root.presentedViewController?.presentedViewController?
                .viewIfLoaded?.window != nil
        }
        XCTAssertNotNil(
            root.presentedViewController?.presentedViewController?
                .viewIfLoaded?.window,
            "the second sheet was waiting only in the old completion")
    }

    /// A sheet's close over tabs outlives the tab whose page asked for it.
    @MainActor
    func testCloseSurvivesTheRemovalOfTheTabThatSuppliedIt() throws {
        let shown = State(wrappedValue: true)
        let offered = State(wrappedValue: [0, 1])
        let path = State(wrappedValue: [Int]())
        let host = UIKitRuntime.running(reducesMotion: true) {
            Text("Under").sheet(isPresented: shown.projectedValue) {
                NavigationStack(path.projectedValue) {
                    TabView(offered.wrappedValue) { number in
                        Text("Draft \(number)").pageTitle("Draft \(number)")
                    }
                } destination: { _ in
                    Text("Detail")
                }
            }
        }
        defer { host.finish() }

        let tabs = try XCTUnwrap(
            host.runtime.tree.root?.first(type: .tabView))
        let owner = try XCTUnwrap(
            (tabs.native as? UIKitElement)?.standingController)
        host.settle {
            owner.viewIfLoaded?.window != nil
                && UIKitDriver.closeAction(on: owner) != nil
        }
        XCTAssertNotNil(UIKitDriver.closeAction(on: owner))
        weak let original = tabs.selectedTab

        offered.wrappedValue = [1]
        host.settle {
            tabs.arrangedChildren.count == 1 && original == nil
        }
        XCTAssertNil(original)
        XCTAssertEqual(tabs.arrangedChildren.count, 1)

        let close = try XCTUnwrap(UIKitDriver.closeAction(on: owner))
        UIButton().sendAction(close)
        host.settle { !shown.wrappedValue }
        XCTAssertFalse(shown.wrappedValue,
                       "Close still belonged to the tab that went")
    }

    /// Tabs with none to show in a sidebar take no close from the detail's stack.
    @MainActor
    func testEmptySidebarTabsDoNotBorrowTheDetailsClose() throws {
        let documents = State(wrappedValue: [1])
        let host = UIKitRuntime.running(reducesMotion: true) {
            Text("Under").sheet(
                isPresented: State(wrappedValue: true).projectedValue
            ) {
                SidebarView {
                    TabView(documents.wrappedValue) { _ in
                        Text("Folders").pageTitle("Folders")
                    }
                } detail: {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Draft")
                    } destination: { _ in
                        Text("Next")
                    }
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
        }
        defer { host.finish() }

        let split = try XCTUnwrap(host.runtime.tree.root?.first(type: .sidebarView))
        let tabs = try XCTUnwrap(split.arrangedChildren.first)
        let sidebar = try XCTUnwrap(
            (tabs.native as? UIKitElement)?.standingController)
        let detail = try XCTUnwrap(
            (split.visiblePage?.native as? UIKitElement)?.standingController)
        host.settle { UIKitDriver.closeAction(on: detail) != nil }
        XCTAssertNotNil(UIKitDriver.closeAction(on: detail))
        XCTAssertNil(UIKitDriver.closeAction(on: sidebar))

        documents.wrappedValue = []
        host.settle { tabs.arrangedChildren.isEmpty }
        XCTAssertTrue(tabs.arrangedChildren.isEmpty)
        XCTAssertNotNil(UIKitDriver.closeAction(on: detail))
        XCTAssertNil(UIKitDriver.closeAction(on: sidebar),
                     "the empty sidebar borrowed the detail's Close")
    }
}
