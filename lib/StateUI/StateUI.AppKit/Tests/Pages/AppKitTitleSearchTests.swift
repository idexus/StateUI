// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

/// A search field as a page's title view, which the window toolbar's search item holds: its handle, its focus heard,
/// and its words, as a search field's on the page.
@MainActor
final class AppKitTitleSearchTests: XCTestCase {
    /// THE KEYBOARD REACHES A SEARCH FIELD LENT TO THE BAR: the element's view is its holder, standing in no window,
    /// and the keyboard goes to the search field the bar holds - found, focused and known to hold it.
    func testTheKeyboardReachesASearchFieldLentToTheBar() throws {
        let holder = AppKitSearchFieldView()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 100), styleMask: [.titled],
            backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let field = holder.lend()
        window.contentView?.addSubview(field)

        XCTAssertNil(holder.window, "the holder stands in no window")
        XCTAssertTrue(AppKitFocus.standing(for: holder) === field, "the lent field stands for it")
        XCTAssertTrue(AppKitFocus.focusable(in: holder) === field, "the keyboard goes to the lent field")
        XCTAssertTrue(window.makeFirstResponder(field))
        XCTAssertTrue(AppKitFocus.holds(holder, window.firstResponder), "the element holds the keyboard")
        XCTAssertTrue(field.isHidden == holder.isHidden)
        holder.isHidden = true
        XCTAssertTrue(field.isHidden, "hidden as its holder is")
    }

    /// THE HANDLE OF A SEARCH IN THE BAR REACHES IT, IN A WINDOW SHOWN: `focus()` puts the keyboard on the search
    /// field the toolbar holds and answers that it took it, the field's focus heard; `unfocus()` takes it off.
    func testTheHandleOfASearchInTheBarFocusesItInAWindowShown() throws {
        Renderer.shared.setApplication(OneWindowApplication(page: { TitleSearch(hiddenFirst: false) }))
        let host = testRuntime(resourceDirectory: nil, presentsWindows: true)
        defer { host.finish() }
        host.startForTesting()
        let holder = try XCTUnwrap(host.viewForTesting(id: .named("query")) as? AppKitSearchFieldView)
        let buttons = host.nativeViews(AppKitButtonView.self)
        let answer = { host.nativeViews(AppKitTextView.self).last?.textForTesting.string }
        settle(host) { holder.search.window != nil }
        try XCTSkipIf(holder.search.window == nil, "the toolbar's search field stands in no window here")

        buttons[0].clickForTesting()
        settle(host) { answer() == "took true" }
        XCTAssertEqual(answer(), "took true", "the act answered, the focus heard")
        XCTAssertNotNil(holder.search.currentEditor(), "the bar's search field holds the keyboard")

        buttons[1].clickForTesting()
        settle(host) { answer() == "released false" }
        XCTAssertEqual(answer(), "released false")
    }

    /// A SEARCH IN THE BAR HIDDEN FROM ITS FIRST RENDER STILL HEARS ITS TYPING: the toolbar takes the search field,
    /// which stands there showing its words - said - and what the user types in it is heard.
    func testASearchHiddenBeforeTheBarTookItIsHeard() throws {
        let host = AppKitRuntime.running { TitleSearch(hiddenFirst: true) }
        defer { host.finish() }
        let holder = try XCTUnwrap(host.viewForTesting(id: .named("query")) as? AppKitSearchFieldView)
        let answer = { host.nativeViews(AppKitTextView.self).last?.textForTesting.string }

        XCTAssertTrue(holder.textField === holder.search, "the search field stands, in the bar")
        XCTAssertTrue(hasComplained("shows its words"), "said")
        holder.search.typeForTesting("tea")
        settle(host) { answer()?.hasPrefix("typed tea") == true }
        XCTAssertEqual(answer(), "typed tea false", "heard")
    }

    /// Pumps until `done` holds: a state written renders on the next pump.
    private func settle(_ host: AppKitRuntime, until done: () -> Bool) {
        for _ in 0..<150 {
            guard !done() else { break }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
        }
    }
}

/// A page whose title view is a search field, hidden from the first render or not, and what it heard last beside
/// whether it holds the focus.
private struct TitleSearch: View {
    let hiddenFirst: Bool
    @State private var query = ""
    @State private var focused = false
    @State private var answer = "-"
    @State private var search = Control<TextField>()

    var body: some View {
        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            VStack {
                Button("Focus").onClicked(policy: .ignoreWhileRunning) {
                    answer = try await search.focus() ? "took" : "refused"
                }
                Button("Unfocus").onClicked(policy: .ignoreWhileRunning) {
                    try await search.unfocus()
                    answer = "released"
                }
                Text("\(answer) \(focused)")
            }
            .titleView {
                TextField($query).kind(.search).isPassword(hiddenFirst).isFocused(into: $focused)
                    .onTextChanged { answer = "typed \($0)" }.control(search).id("query")
            }
        } destination: { _ in Text("Pushed") }
    }
}
#endif
