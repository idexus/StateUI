// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

final class AndroidWebViewTests: XCTestCase {
    static var allTests: [(String, (AndroidWebViewTests) -> () throws -> Void)] {
        [
            ("testWhatThePageDoesArrivesAsTheViewsEvents", testWhatThePageDoesArrivesAsTheViewsEvents),
            ("testAHistoryFlagIsSaidWhenItChanges", testAHistoryFlagIsSaidWhenItChanges),
            ("testAScriptsValueAnswersAsText", testAScriptsValueAnswersAsText),
            ("testAReloadShowsThePageAgainAfterItsProcessDied", testAReloadShowsThePageAgainAfterItsProcessDied),
            ("testAScriptWaitingAsThePageGoesFails", testAScriptWaitingAsThePageGoesFails),
        ]
    }

    /// A navigation starting and ending, and why - a reload says so - how one that timed out ended, and the web
    /// process dying, each as Android's client hears it.
    func testWhatThePageDoesArrivesAsTheViewsEvents() throws {
        try onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running { BrowsingPage(heard: heard) }
            let web = try XCTUnwrap(host.views(AndroidWebView.self).first)

            TestWeb.start(web, at: "https://a.example/")
            TestWeb.finish(web, at: "https://a.example/")
            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()
            host.runtime.pump.turn()
            TestWeb.start(web, at: "https://a.example/")
            Java.call(web.reference, TestWeb.failed, .int(-8))
            TestWeb.finish(web, at: "https://a.example/")
            Java.call(web.reference, TestWeb.processGone)
            host.runtime.pump.turn()

            XCTAssertEqual(heard.values, [
                "navigating newPage https://a.example/", "navigated success newPage https://a.example/",
                "navigating reload https://a.example/", "navigated timeout reload https://a.example/",
                "gone",
            ])
        }
    }

    /// A web view whose process died is made again blank, and a reload shows the page it showed again.
    func testAReloadShowsThePageAgainAfterItsProcessDied() throws {
        try onMainActor {
            let host = AndroidRuntime.running { BrowsingPage(heard: Received<String>()) }
            let web = try XCTUnwrap(host.views(AndroidWebView.self).first)
            let source: () -> MemberValue? = { (try? AndroidDriver.webHolds(WebViewContract.source.token, web)) ?? nil }
            host.settle { source() != nil }
            let shown = try XCTUnwrap(source(), "the page shown")

            Java.call(web.reference, TestWeb.processGone)
            XCTAssertNil(source(), "made again blank")
            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()
            host.settle { source() != nil }

            XCTAssertEqual(source(), shown, "shown again")
        }
    }

    /// Whether there is a page behind and ahead reaches its binding when it changes, and only then.
    func testAHistoryFlagIsSaidWhenItChanges() throws {
        try onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running { BrowsingPage(heard: heard) }
            let web = try XCTUnwrap(host.views(AndroidWebView.self).first)

            web.history(back: true, forward: false)
            web.history(back: true, forward: false)
            web.history(back: false, forward: true)
            host.runtime.pump.turn()

            XCTAssertEqual(heard.values, ["back true", "back false", "forward true"])
        }
    }

    /// A script waiting as the page's process dies fails - the page went - rather than wait for good: nothing the
    /// page ran answers any more.
    func testAScriptWaitingAsThePageGoesFails() throws {
        try onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running { BrowsingPage(heard: heard) }
            let web = try XCTUnwrap(host.views(AndroidWebView.self).first)
            try XCTUnwrap(host.views(AndroidButtonView.self).last).click()
            host.runtime.pump.turn()
            XCTAssertFalse(host.waitingScripts.isEmpty, "the script waits")

            Java.call(web.reference, TestWeb.processGone)
            host.settle { heard.values.contains("no title") }

            XCTAssertEqual(heard.values.filter { $0.contains("title") }, ["no title"])
            XCTAssertTrue(host.waitingScripts.isEmpty, "and waits no more")
        }
    }

    /// A script's value, which Android hands over as JSON, answers as text (`ScriptAnswer`); the act waits under its
    /// ticket and answers with it.
    func testAScriptsValueAnswersAsText() throws {
        try onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running { BrowsingPage(heard: heard) }
            try XCTUnwrap(host.views(AndroidButtonView.self).last).click()
            host.runtime.pump.turn()
            host.answered(ticket: try XCTUnwrap(host.waitingScripts.last), accepted: true, words: "\"Example Domain\"")
            host.settle { heard.values.contains { $0.hasPrefix("title") } }

            XCTAssertEqual(heard.values, ["title Example Domain"])
        }
    }
}

/// A web view and its handle, a button that loads it again and one that asks its page's title - or hears it got none.
private struct BrowsingPage: View {
    @State private var browser = Control<WebView>()
    @State private var back = false
    @State private var forward = false
    let heard: Received<String>

    var body: some View {
        let browser = self.browser
        let heard = self.heard
        return VStack {
            WebView(html: "<p>Written</p>")
                .control(browser)
                .canGoBack(into: $back)
                .canGoForward(into: $forward)
                .onNavigating { heard.values.append("navigating \($0.kind) \($0.address)") }
                .onNavigated { heard.values.append("navigated \($0.result) \($0.kind) \($0.address)") }
                .onProcessTerminated { heard.values.append("gone") }
                .height(200)
            Button("Reload").onClicked(policy: .ignoreWhileRunning) { try await browser.reload() }
            Button("Title?").onClicked(policy: .ignoreWhileRunning) {
                do {
                    heard.values.append("title \(try await browser.evaluateJavaScript("document.title"))")
                } catch {
                    heard.values.append("no title")
                }
            }
        }
        .onChanged(back) { heard.values.append("back \(back)") }
        .onChanged(forward) { heard.values.append("forward \(forward)") }
    }
}

/// What Android's web client tells `StateUIWebView`, told it by hand: the page's own callbacks run on the UI
/// thread only once a test has ended.
@MainActor
enum TestWeb {
    private static let started = Java.method(JavaAPI.webView, "started", "(Ljava/lang/String;)V")
    private static let finished = Java.method(JavaAPI.webView, "finished", "(Ljava/lang/String;)V")
    static let failed = Java.method(JavaAPI.webView, "failed", "(I)V")
    static let processGone = Java.method(JavaAPI.webView, "processGone", "()V")

    /// A navigation to `address` started.
    static func start(_ web: AndroidWebView, at address: String) {
        Java.frame { Java.call(web.reference, started, .object(Java.string(address))) }
    }

    /// The navigation to `address` ended.
    static func finish(_ web: AndroidWebView, at address: String) {
        Java.frame { Java.call(web.reference, finished, .object(Java.string(address))) }
    }
}
