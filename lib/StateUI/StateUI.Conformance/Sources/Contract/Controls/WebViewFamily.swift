// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `WebViewContract` on a host: a web view shows the page it is given, heard as it goes there and as it arrives;
/// the way back and forward heard as they open, and taken by its acts; a page loaded again; a script's answer; the
/// agent it names itself by; and the end of its content heard.
@_spi(Host) public enum WebViewFamily: ConformanceFamily {
    public static let name = "WebView"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("WebView"),
            ConformanceCase("aPageIsHeardGoingAndArriving", proves: [
                VerdictSubject(WebViewContract.source), VerdictSubject(WebViewContract.navigating),
                VerdictSubject(WebViewContract.navigated),
            ]) { s in
                let (heard, going, arrived) = (Received<String>(), Received<WebNavigation>(),
                    Received<WebNavigationEnd>())
                s.start {
                    VStack {
                        WebView(html: Self.page("First"))
                            .onNavigating {
                                heard.values.append("navigating")
                                going.values.append($0)
                            }
                            .onNavigated {
                                heard.values.append("navigated \($0.result)")
                                arrived.values.append($0)
                            }
                            .height(200).id("web")
                    }
                }

                s.settle(for: Self.pageSeconds) { heard.values.contains { $0.hasPrefix("navigated") } }
                s.expect(heard.values.first, "navigating", "heard going before arriving: \(heard.values)")
                s.expect(heard.values.last, "navigated success")
                // The first page is a new one; Windows names no reason for a view's first (`.unknown`).
                s.expect(going.values.first.map { [.newPage, .unknown].contains($0.kind) }, true, "\(going.values)")
                s.expect(arrived.values.last?.kind, going.values.first?.kind, "arriving as it went")
                s.expect(arrived.values.last?.address, going.values.first?.address, "where it went")
                s.expect(try s.held(WebViewContract.source, on: s.element("web")), .html(Self.page("First"), baseAddress: nil))
            },
            ConformanceCase("aScriptsAnswerComesBack", proves: [
                VerdictSubject(WebViewContract.evaluateJavaScript),
            ], needs: [VerdictSubject(WebViewContract.navigated), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let web = Control<WebView>()
                let said = Received<String>()
                let arrived = Received<Bool>()
                s.start {
                    VStack {
                        WebView(html: Self.page("First")).control(web)
                            .onNavigated { _ in arrived.values.append(true) }.height(200).id("web")
                        Button("Ask").onClicked(policy: .ignoreWhileRunning) { said.values.append(try await web.evaluateJavaScript("1 + 1")) }.id("ask")
                    }
                }
                s.settle(for: Self.pageSeconds) { !arrived.values.isEmpty }

                try s.perform(.activate, on: s.element("ask"))
                s.settle(for: Self.pageSeconds) { !said.values.isEmpty }
                s.expect(said.values, ["2"])
            },
            ConformanceCase("theAgentItNamesItselfByIsTheTrees", proves: [
                VerdictSubject(WebViewContract.userAgent), VerdictSubject(WebViewContract.evaluateJavaScript),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let web = Control<WebView>()
                let said = Received<String>()
                let arrived = Received<Bool>()
                s.start {
                    VStack {
                        WebView(html: Self.page("First")).userAgent("StateUI conformance").control(web)
                            .onNavigated { _ in arrived.values.append(true) }.height(200).id("web")
                        Button("Ask").onClicked(policy: .ignoreWhileRunning) {
                            said.values.append(try await web.evaluateJavaScript("navigator.userAgent"))
                        }.id("ask")
                    }
                }
                s.settle(for: Self.pageSeconds) { !arrived.values.isEmpty }
                s.expect(try s.held(WebViewContract.userAgent, on: s.element("web")), "StateUI conformance")

                try s.perform(.activate, on: s.element("ask"))
                s.settle(for: Self.pageSeconds) { !said.values.isEmpty }
                s.expect(said.values, ["StateUI conformance"])
            },
            ConformanceCase("theWayBackAndForwardOpenAndAreTaken", proves: [
                VerdictSubject(WebViewContract.canGoBackChanged), VerdictSubject(WebViewContract.canGoForwardChanged),
                VerdictSubject(WebViewContract.goBack), VerdictSubject(WebViewContract.goForward),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let web = Control<WebView>()
                let second = State(wrappedValue: false)
                let heard = Received<String>()
                let arrived = Received<Bool>()
                s.start {
                    VStack {
                        WebView(html: Self.page(second.wrappedValue ? "Second" : "First")).control(web)
                            .onEvent(WebViewContract.canGoBackChanged) { heard.values.append("back \($0)") }
                            .onEvent(WebViewContract.canGoForwardChanged) { heard.values.append("forward \($0)") }
                            .onNavigated { _ in arrived.values.append(true) }
                            .height(200).id("web")
                        Button("Second").onClicked { second.wrappedValue = true }.id("second")
                        Button("Back").onClicked(policy: .ignoreWhileRunning) { try await web.goBack() }.id("back")
                        Button("Forward").onClicked(policy: .ignoreWhileRunning) { try await web.goForward() }.id("forward")
                    }
                }
                // Each page arrives before the next is asked for: one asked for while another still loads takes its
                // place, as in any browser - and a way opens as its navigation starts, before its page arrives.
                s.settle(for: Self.pageSeconds) { !arrived.values.isEmpty }
                s.expect(arrived.values.isEmpty, false, "the first page arrived")

                var pages = arrived.values.count
                try s.perform(.activate, on: s.element("second"))
                s.settle(for: Self.pageSeconds) { heard.values.contains("back true") && arrived.values.count > pages }
                s.expect(heard.values.contains("back true"), true, "the way back opened")

                pages = arrived.values.count
                try s.perform(.activate, on: s.element("back"))
                s.settle(for: Self.pageSeconds) { heard.values.contains("forward true") && arrived.values.count > pages }
                s.expect(heard.values.contains("forward true"), true, "taken back, the way forward opened")

                // Both ways change as it is taken forward, in no order the contract names.
                let beforeForward = heard.values.count
                try s.perform(.activate, on: s.element("forward"))
                s.settle(for: Self.pageSeconds) { heard.values.dropFirst(beforeForward).contains("forward false") }
                s.expect(heard.values.dropFirst(beforeForward).contains("forward false"), true,
                         "taken forward, the way forward closed")
            },
            ConformanceCase("aPageLoadedAgainIsHeard", proves: [
                VerdictSubject(WebViewContract.reload), VerdictSubject(WebViewContract.navigating),
            ], needs: [VerdictSubject(WebViewContract.navigated), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let web = Control<WebView>()
                let heard = Received<WebNavigationKind>()
                let arrived = Received<Bool>()
                s.start {
                    VStack {
                        WebView(html: Self.page("First")).control(web)
                            .onNavigating { heard.values.append($0.kind) }
                            .onNavigated { _ in arrived.values.append(true) }.height(200).id("web")
                        Button("Reload").onClicked(policy: .ignoreWhileRunning) { try await web.reload() }.id("reload")
                    }
                }
                // The first page arrived: a reload asked while it still loads would be no load of its own.
                s.settle(for: Self.pageSeconds) { !arrived.values.isEmpty }

                try s.perform(.activate, on: s.element("reload"))
                s.settle(for: Self.pageSeconds) { heard.values.count >= 2 }
                s.expect(heard.values.last, .reload)
            },
            ConformanceCase("aReplacementReloadsItsOwnDocument", proves: [
                VerdictSubject(WebViewContract.source), VerdictSubject(WebViewContract.reload),
            ], needs: [
                VerdictSubject(WebViewContract.navigated), VerdictSubject(WebViewContract.evaluateJavaScript), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let web = Control<WebView>()
                let second = State(wrappedValue: false)
                let arrived = Received<Bool>()
                let said = Received<String>()
                s.start {
                    VStack {
                        WebView(
                            html: Self.page(second.wrappedValue ? "Current" : "Previous"),
                            baseAddress: second.wrappedValue ? "https://stateui.invalid/" : nil)
                            .control(web).onNavigated { result in
                                if result.result == .success { arrived.values.append(true) }
                            }.height(200).id("web")
                        Button("Replace and reload").onClicked(policy: .ignoreWhileRunning) {
                            second.wrappedValue = true
                            try await web.reload()
                        }.id("replace")
                        Button("Read").onClicked(policy: .ignoreWhileRunning) {
                            said.values.append(try await web.evaluateJavaScript("document.body.innerText"))
                        }.id("read")
                    }
                }
                s.settle(for: Self.pageSeconds) { !arrived.values.isEmpty }
                s.expect(arrived.values.isEmpty, false, "the preceding page arrived")
                let count = arrived.values.count
                try s.perform(.activate, on: s.element("replace"))
                s.settle(for: Self.pageSeconds) { arrived.values.count > count }
                s.expect(arrived.values.count > count, true, "the replacement arrived")
                try s.perform(.activate, on: s.element("read"))
                s.settle(for: Self.pageSeconds) { !said.values.isEmpty }
                s.expect(said.values.last, "Current", "the source changed before the reload act")
            },
            ConformanceCase("aStepWithNoDestinationDoesNotNameANewPage", proves: [
                VerdictSubject(WebViewContract.goBack), VerdictSubject(WebViewContract.goForward), VerdictSubject(WebViewContract.reload),
                VerdictSubject(WebViewContract.navigating), VerdictSubject(WebViewContract.navigated),
            ], needs: [VerdictSubject(WebViewContract.source), VerdictSubject(WebViewContract.evaluateJavaScript), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                for step in [WebNavigationKind.back, .forward, .reload] {
                    let web = Control<WebView>()
                    let given = State(wrappedValue: false)
                    let began = Received<WebNavigationKind>()
                    let arrived = Received<WebNavigationKind>()
                    let said = Received<String>()
                    s.start {
                        VStack {
                            (given.wrappedValue ? WebView(html: Self.page("New page")) : WebView())
                                .control(web).onNavigating { began.values.append($0.kind) }
                                .onNavigated { result in
                                    if result.result == .success { arrived.values.append(result.kind) }
                                }.height(200).id("web")
                            Button("Step").onClicked(policy: .ignoreWhileRunning) {
                                switch step {
                                case .back: try await web.goBack()
                                case .forward: try await web.goForward()
                                default: try await web.reload()
                                }
                            }.id("step")
                            Button("Show").onClicked { given.wrappedValue = true }.id("show")
                            Button("Read").onClicked(policy: .ignoreWhileRunning) {
                                said.values.append(try await web.evaluateJavaScript("document.body.innerText"))
                            }.id("read")
                        }
                    }
                    try s.perform(.activate, on: s.element("step"))
                    let count = arrived.values.count
                    try s.perform(.activate, on: s.element("show"))
                    s.settle(for: Self.pageSeconds) { arrived.values.count > count }
                    try s.perform(.activate, on: s.element("read"))
                    s.settle(for: Self.pageSeconds) { !said.values.isEmpty }
                    s.expect(said.values.last, "New page")
                    s.expect(began.values.last, .newPage, "the new source after \(step)")
                    s.expect(arrived.values.last, .newPage, "the new source keeps its cause")
                }
            },
            ConformanceCase("theEndOfItsContentIsHeard", proves: [VerdictSubject(WebViewContract.processTerminated)]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        WebView(html: Self.page("First"))
                            .onProcessTerminated { heard.values.append("ended") }.height(200).id("web")
                    }
                }

                try s.perform(.endContent, on: s.element("web"))
                s.settle(for: Self.pageSeconds) { !heard.values.isEmpty }
                s.expect(heard.values, ["ended"])
            },
            ConformanceCase("aPageGivenAgainAfterNoneIsShownAgain", proves: [VerdictSubject(WebViewContract.source)], needs: [
                VerdictSubject(WebViewContract.navigated), VerdictSubject(WebViewContract.evaluateJavaScript),
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let web = Control<WebView>()
                let given = State(wrappedValue: true)
                let arrived = Received<Bool>()
                let said = Received<String>()
                s.start {
                    VStack {
                        (given.wrappedValue ? WebView(html: Self.page("First")) : WebView()).control(web)
                            .onNavigated { _ in arrived.values.append(true) }.height(200).id("web")
                        Button("Change").onClicked(policy: .ignoreWhileRunning) {
                            said.values.append(try await web.evaluateJavaScript("document.body.innerText = 'Changed'"))
                        }.id("change")
                        Button("Ask").onClicked(policy: .ignoreWhileRunning) {
                            said.values.append(try await web.evaluateJavaScript("document.body.innerText"))
                        }.id("ask")
                    }
                }
                s.settle(for: Self.pageSeconds) { !arrived.values.isEmpty }

                // No page given leaves the page as it is; the user changes it; the page given again shows again.
                given.wrappedValue = false
                s.turn()
                try s.perform(.activate, on: s.element("change"))
                s.settle(for: Self.pageSeconds) { said.values == ["Changed"] }
                given.wrappedValue = true
                s.settle(for: Self.pageSeconds) { arrived.values.count == 2 }
                try s.perform(.activate, on: s.element("ask"))
                s.settle(for: Self.pageSeconds) { said.values.count == 2 }
                s.expect(said.values.last, "First", "the page given again, not the one the user left")
            },
        ]
    }

    /// How long a case waits for the web view's own process, in seconds: on a loaded machine one page takes seconds.
    static let pageSeconds = 20

    /// A page saying `words`.
    static func page(_ words: String) -> String {
        "<html><body><p>\(words)</p></body></html>"
    }
}
