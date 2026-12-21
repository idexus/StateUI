// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@testable import StateUIWeb
import XCTest

/// A link into the application on the Web is the page's address with a fragment: told as the page starts and as
/// the fragment changes. The address is the browser's, so the suite runs it in a browser (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebLinksTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testALinkIsThePagesAddressWithAFragment() throws {
        try WebBrowser.run("history.replaceState(null, '', location.pathname + location.search)")
        let heard = Heard()
        let host = WebRuntime.running(application: { LinkedApplication(heard: heard) })
        defer {
            host.finish()
            try? WebBrowser.run("history.replaceState(null, '', location.pathname + location.search)")
        }
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(heard.addresses, [], "the page's own address is no link")

        try WebBrowser.run("location.hash = 'note/7'")
        for _ in 0..<20 {
            guard heard.addresses.isEmpty else { break }
            host.step()
        }
        XCTAssertEqual(heard.addresses.count, 1, "the fragment changed")
        XCTAssertTrue(heard.addresses.last?.hasSuffix("#note/7") == true, "the whole address: \(heard.addresses)")
    }

    /// A fragment's move is a link, not the way back: the history the browser moves for it takes no page away,
    /// and going back over the fragment's entry moves the fragment again; back over the page's own entry is the
    /// way back.
    func testAFragmentMovedIsNoWayBack() throws {
        try WebBrowser.run("history.replaceState(null, '', location.pathname + location.search)")
        let host = WebRuntime.running { Text("Page") }
        var back = 0
        let listener = WebRelay.listener { back += 1 }
        defer {
            WebRelay.forget(listener)
            host.finish()
            try? WebBrowser.run("history.replaceState(null, '', location.pathname + location.search)")
        }
        WebRelay.listenToHistory(listener)
        WebRelay.pushHistory()

        try WebBrowser.run("location.hash = 'note/8'")
        for _ in 0..<10 { host.step() }
        XCTAssertEqual(back, 0, "a link, not the way back")

        try WebBrowser.run("history.back()")
        try settle(host) { try WebBrowser.evaluate("location.hash", on: 0) == nil }
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(back, 0, "back over the fragment's entry moves the fragment again: no page goes")

        try WebBrowser.run("history.back()")
        try settle(host) { back > 0 }
        XCTAssertEqual(back, 1, "back over the page's own entry is the way back")
    }

    /// A LINK TO A FRAGMENT OF THE PAGE LEADS THERE: its address the page's own, the browser follows it in place
    /// as it is clicked, and the application hears the link - as a link of its own scheme leads into it elsewhere.
    func testALinkToAFragmentLeadsIntoThePage() throws {
        try WebBrowser.run("history.replaceState(null, '', location.pathname + location.search)")
        let heard = Heard()
        let host = WebRuntime.running(application: { LinkedApplication(heard: heard, link: "#note/9") })
        defer {
            host.finish()
            try? WebBrowser.run("history.replaceState(null, '', location.pathname + location.search)")
        }
        let link = "document.querySelector('a.stateui-link')"
        try settle(host) { try WebBrowser.truth("!!\(link)", on: 0) }
        XCTAssertEqual(try WebBrowser.evaluate("\(link).getAttribute('href')", on: 0), "#note/9", "the page's own address")

        try WebBrowser.run("\(link).click()")
        try settle(host) { !heard.addresses.isEmpty }
        XCTAssertEqual(try WebBrowser.evaluate("location.hash", on: 0), "#note/9")
        XCTAssertTrue(heard.addresses.last?.hasSuffix("#note/9") == true, "the application heard it: \(heard.addresses)")
    }

    /// Steps the page until `done`, a few seconds at most.
    private func settle(_ host: WebRuntime, until done: () throws -> Bool) throws {
        for _ in 0..<100 {
            guard try !done() else { break }
            host.step()
        }
    }
}

/// What the linked application's window heard.
@MainActor
private final class Heard {
    var addresses: [String] = []
}

private struct LinkedApplication: Application {
    var heard = Heard()
    /// A link the window shows, where one is given.
    var link: String?

    var body: some Scene {
        let (heard, link) = (self.heard, self.link)
        return WindowGroup {
            VStack {
                Text("Links")
                if let link { Link("Open the note", address: link) }
            }
            .onLinkOpened { heard.addresses.append($0) }
        }
    }
}
