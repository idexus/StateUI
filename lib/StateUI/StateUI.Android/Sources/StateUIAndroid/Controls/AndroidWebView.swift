// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A WebView: Android's own web view, in the host's `StateUIWebView`, which makes it again should its web
/// process die. What the page does comes back as the element's events, by the host layer's web rules: why a
/// navigation began (`WebNavigationCause`), a way back or forward only as it changes (`WebHistoryWays`).
/// Design: docs/design/platforms/android/controls.md#a-web-view
@MainActor
final class AndroidWebView: AndroidView {
    /// What the view does when a navigation starts: why, and where it goes.
    var onNavigating: ((WebNavigationKind, String) -> Void)?

    /// What the view does when a navigation ends: how, why, and where it went.
    var onNavigated: ((WebNavigationResult, WebNavigationKind, String) -> Void)?

    /// What the view does when there comes to be, or stops being, a page behind it and ahead of it.
    var onCanGoBack: ((Bool) -> Void)?
    var onCanGoForward: ((Bool) -> Void)?

    /// What the view does when its web process died, leaving it blank.
    var onProcessGone: (() -> Void)?

    /// Why the navigation under way began, and why the next begins where the program said so.
    private var cause = WebNavigationCause()

    private var reloadSource = WebReloadSource()
    private var requestedAddress: String?

    /// The way back and forward as last said.
    private var history = WebHistoryWays()

    /// The page's own touches and hovering are seen by its element's gestures before the page gets them.
    override func watchTouches(_ hearing: Hearing) {
        Java.call(reference, JavaAPI.watchWeb, .object(listener.reference))
    }

    init() {
        super.init { number in
            Java.new(JavaAPI.webView, JavaAPI.newWebView, .object(AndroidRenderer.context), .long(number))
        }
    }

    /// Shows the page at an address, or a document written in place, asking as `agent`; none leaves the view
    /// as it is. The page and its agent cross together, the agent first. A document with no address of its own
    /// is gone to as a `data:` address (`WebDocumentAddress`).
    /// Design: docs/design/platforms/android/controls.md#a-web-view
    func show(_ source: WebViewSource?, userAgent agent: String?) {
        setUserAgent(agent)
        if let source { request(source) }
    }

    private func request(_ source: WebViewSource) {
        reloadSource.requested(source)
        Java.frame {
            switch source {
            case .address(let address):
                requestedAddress = address
                Java.call(reference, JavaAPI.loadWeb, .object(Java.string(address)))
            case .html(let document, nil):
                let address = WebDocumentAddress.address(of: document)
                requestedAddress = address
                Java.call(reference, JavaAPI.loadWeb, .object(Java.string(address)))
            case .html(let document, let base?):
                requestedAddress = base
                Java.call(
                    reference, JavaAPI.showWeb, .object(Java.string(document)),
                    .object(Java.string(base)))
            }
        }
    }

    /// What the view calls itself to a server from the next page on; none for the platform's own.
    func setUserAgent(_ agent: String?) {
        Java.frame { Java.call(reference, JavaAPI.setWebUserAgent, .object(agent.flatMap(Java.string))) }
    }

    /// Steps back, forward, or loads the page again - the navigation's cause the program's. Android tells a
    /// navigation after the call returns.
    func goBack() {
        let taken = Java.callBool(reference, JavaAPI.webGoBack)
        cause.ask(.back, if: taken)
        if taken { nativeTookOver() }
    }

    func goForward() {
        let taken = Java.callBool(reference, JavaAPI.webGoForward)
        cause.ask(.forward, if: taken)
        if taken { nativeTookOver() }
    }

    func reload() {
        let possible = reloadSource.value != nil || Java.callBool(reference, JavaAPI.webCanReload)
        guard cause.ask(.reload, if: possible) else { return }
        if let source = reloadSource.value { request(source) }
        else { Java.call(reference, JavaAPI.webReload) }
    }

    /// Runs `script` in the page; what it evaluated to answers the act waiting under `ticket`.
    func evaluate(_ script: String, ticket: Int64) {
        Java.frame { Java.call(reference, JavaAPI.webEvaluate, .object(Java.string(script)), .long(ticket)) }
    }

    /// A navigation began: Android tells no reason, so one the program did not ask for is a new page.
    func navigating(to address: String) {
        if requestedAddress == nil { reloadSource.takenOver() }
        else { requestedAddress = address }
        onNavigating?(cause.begin(told: .newPage), address)
    }

    func navigated(result: Int32, to address: String) {
        if requestedAddress == address {
            requestedAddress = nil
            reloadSource.committed()
        }
        onNavigated?(WebNavigationResult(rawValue: result) ?? .unknown, cause.current, address)
    }

    private func nativeTookOver() {
        requestedAddress = nil
        reloadSource.takenOver()
    }

    /// The history as it stands: a way that changed is said - the way back before the way forward.
    func history(back: Bool, forward: Bool) {
        let changed = history.changes(back: back, forward: forward)
        if let back = changed.back { onCanGoBack?(back) }
        if let forward = changed.forward { onCanGoForward?(forward) }
    }

    /// The element left: the web view lets go of its page and its web process.
    override func detach() {
        super.detach()
        onNavigating = nil
        onNavigated = nil
        onCanGoBack = nil
        onCanGoForward = nil
        onProcessGone = nil
        Java.call(reference, JavaAPI.releaseWeb)
    }
}
