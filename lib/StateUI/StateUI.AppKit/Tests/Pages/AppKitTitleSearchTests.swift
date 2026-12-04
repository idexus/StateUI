// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

/// A search field as a page's title view, which the window toolbar's search item holds: its handle and its focus
/// heard, as a search field's on the page.
@MainActor
final class AppKitTitleSearchTests: XCTestCase {

    /// THE HANDLE OF A SEARCH IN THE BAR REACHES IT, IN A WINDOW SHOWN: `focus()` puts the keyboard on the search
    /// field the toolbar holds and answers that it took it, the field's focus heard; `unfocus()` takes it off.
    func testTheHandleOfASearchInTheBarFocusesItInAWindowShown() throws {
        Renderer.shared.setApplication(OneWindowApplication(page: { TitleSearch() }))
        let host = testRuntime(resourceDirectory: nil, presentsWindows: true)
        defer { host.finish() }
        host.startForTesting()
        let search = try XCTUnwrap(host.viewForTesting(id: .named("query")) as? AppKitSearchFieldView)
        let buttons = host.nativeViews(AppKitButtonView.self)
        let answer = { host.nativeViews(AppKitTextView.self).last?.textForTesting.string }
        settle(host) { search.window != nil }
        try XCTSkipIf(search.window == nil, "the toolbar's search field stands in no window here")

        buttons[0].clickForTesting()
        settle(host) { answer() == "took true" }
        XCTAssertEqual(answer(), "took true", "the act answered, the focus heard")
        XCTAssertNotNil(search.currentEditor(), "the bar's search field holds the keyboard")

        buttons[1].clickForTesting()
        settle(host) { answer() == "released false" }
        XCTAssertEqual(answer(), "released false")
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

/// A page whose title view is a search field, and what it heard last beside whether it holds the focus.
private struct TitleSearch: View {
    @State private var query = ""
    @State private var focused = false
    @State private var answer = "-"
    @State private var search = Control<SearchField>()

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
                SearchField($query).isFocused(into: $focused)
                    .onTextChanged { answer = "typed \($0)" }.control(search).id("query")
            }
        } destination: { _ in Text("Pushed") }
    }
}
#endif
