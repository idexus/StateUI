// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import WebKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A WebView on Apple's platforms: WebKit's own web view. What the page does comes back as the element's events - a
/// navigation as it starts and ends, with why; a history flag only when it changes; the web process dying.
/// Design: docs/design/platforms/apple/web.md#a-web-view
@_spi(Host) @MainActor
public final class WebKitView: WKWebView, WKNavigationDelegate {
    /// What the view does when a navigation starts: why, and where it goes.
    public var onNavigating: ((StateUI.WebNavigationKind, String) -> Void)?

    /// What the view does when a navigation ends: how, why, and where it went.
    public var onNavigated: ((WebNavigationResult, StateUI.WebNavigationKind, String) -> Void)?

    /// What the view does when there comes to be, or stops being, a page behind it and ahead of it.
    public var onCanGoBack: ((Bool) -> Void)?

    /// What the view does when there comes to be, or stops being, a page ahead of it.
    public var onCanGoForward: ((Bool) -> Void)?

    /// What the view does when its web process died, leaving it blank.
    public var onProcessGone: (() -> Void)?

    /// Why the navigation under way began, and why the next begins where the program said so.
    private var cause = WebNavigationCause()

    // HTML with a base keeps its own bytes for reload; native navigation takes over when it leaves that document.
    // Design: docs/design/platforms/apple/web.md#a-web-view
    private var reloadSource = WebReloadSource()
    private var requestedNavigation: ObjectIdentifier?
    private var requested: Set<ObjectIdentifier> = []

    /// The way back and forward as last said.
    private var history = StateUIHost.WebHistoryWays()

    /// A web view of WebKit's own configuration, its own navigations' delegate.
    public init() {
        super.init(frame: .zero, configuration: WKWebViewConfiguration())
        navigationDelegate = self
    }

    /// Never made from an archive.
    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("WebKitView is made in code")
    }

    /// Shows the page at an address, or a document written in place, asking as `agent` - the platform's own where
    /// none; no source leaves the page as it is. A document with no address of its own is gone to as a `data:`
    /// address (`WebDocumentAddress`).
    public func show(_ source: WebViewSource?, userAgent agent: String?) {
        customUserAgent = agent
        if let source { request(source) }
    }

    private func request(_ source: WebViewSource) {
        let navigation: WKNavigation?
        switch source {
        case .address(let address):
            guard let url = URL(string: address) else { return }
            navigation = load(URLRequest(url: url))
        case .html(let document, let base?):
            navigation = loadHTMLString(document, baseURL: URL(string: base))
        case .html(let document, nil):
            guard let url = URL(string: WebDocumentAddress.address(of: document)) else { return }
            navigation = load(URLRequest(url: url))
        }
        if let navigation {
            requestedNavigation = ObjectIdentifier(navigation)
            reloadSource.requested(source)
            requested.insert(ObjectIdentifier(navigation))
        }
    }

    /// Steps back or forward in the page's history, or loads the page again - the navigation's cause said as the
    /// program's.
    public func step(_ event: StateUI.WebNavigationKind) {
        let possible: Bool = switch event {
        case .back: canGoBack
        case .forward: canGoForward
        default: reloadSource.value != nil || url != nil || isLoading
        }
        guard cause.ask(event, if: possible) else { return }
        switch event {
        case .back: _ = goBack()
        case .forward: _ = goForward()
        default:
            if let source = reloadSource.value {
                if isLoading { stopLoading() }
                request(source)
            } else { _ = reload() }
        }
    }

    /// Runs `script` in the page; `answered` hears what it evaluated to, as text (`ScriptAnswer`) - nothing for no
    /// value.
    public func evaluate(_ script: String, answered: @escaping (String?) -> Void) {
        evaluateJavaScript(script) { value, _ in
            MainActor.assumeIsolated { answered(ScriptAnswer.text(json: Self.json(value))) }
        }
    }

    /// The value WebKit hands back, written as JSON; nil for none.
    static func json(_ value: Any?) -> String? {
        // What JSON cannot say - not a number, a date - raises rather than throws: it is asked first.
        guard let value, !(value is NSNull), JSONSerialization.isValidJSONObject([value]) else { return nil }
        return (try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed))
            .flatMap { String(data: $0, encoding: .utf8) }
    }

    // MARK: - What the page does

    /// A navigation of the page itself begins: heard with its cause, and allowed.
    public func webView(
        _ web: WKWebView, decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        if action.targetFrame?.isMainFrame != false {
            let told: StateUI.WebNavigationKind = switch action.navigationType {
            case .backForward: backForward(to: action.request.url)
            case .reload: .reload
            case .linkActivated, .formSubmitted, .formResubmitted, .other: .newPage
            @unknown default: .unknown
            }
            onNavigating?(cause.begin(told: told), action.request.url?.absoluteString ?? "")
        }
        decisionHandler(.allow)
    }

    /// Whether a step through the history goes back or forward, by where it lands (`WebHistoryWays.step`).
    private func backForward(to address: URL?) -> StateUI.WebNavigationKind {
        WebHistoryWays.step(
            landingOn: address?.absoluteString ?? "", behind: backForwardList.backList.map(\.url.absoluteString))
    }

    /// A navigation started outside `show`: the native page takes over from the authored reload source.
    public func webView(_ web: WKWebView, didStartProvisionalNavigation navigation: WKNavigation?) {
        if let navigation, !requested.contains(ObjectIdentifier(navigation)) {
            requestedNavigation = nil
            reloadSource.takenOver()
        }
    }

    /// A navigation committed: a fetched source is no longer needed; authored HTML with a base keeps its bytes.
    public func webView(_ web: WKWebView, didCommit navigation: WKNavigation?) {
        if let navigation, requestedNavigation == ObjectIdentifier(navigation) { reloadSource.committed() }
        sayHistory()
    }

    /// A navigation landed.
    public func webView(_ web: WKWebView, didFinish navigation: WKNavigation?) {
        if let navigation {
            requested.remove(ObjectIdentifier(navigation))
            if requestedNavigation == ObjectIdentifier(navigation) { reloadSource.committed() }
        }
        sayHistory()
        onNavigated?(.success, cause.current, url?.absoluteString ?? "")
    }

    /// The history as it stands: a way that changed is said - the way back before the way forward.
    private func sayHistory() {
        let changed = history.changes(back: canGoBack, forward: canGoForward)
        if let back = changed.back { onCanGoBack?(back) }
        if let forward = changed.forward { onCanGoForward?(forward) }
    }

    /// A navigation failed once committed.
    public func webView(_ web: WKWebView, didFail navigation: WKNavigation?, withError error: any Error) {
        if let navigation { requested.remove(ObjectIdentifier(navigation)) }
        onNavigated?(Self.result(error), cause.current, url?.absoluteString ?? "")
    }

    /// A navigation failed before it committed.
    public func webView(_ web: WKWebView, didFailProvisionalNavigation navigation: WKNavigation?, withError error: any Error) {
        if let navigation { requested.remove(ObjectIdentifier(navigation)) }
        onNavigated?(Self.result(error), cause.current, url?.absoluteString ?? "")
    }

    /// The web process died, leaving the view blank.
    public func webViewWebContentProcessDidTerminate(_ web: WKWebView) {
        requested.removeAll()
        onProcessGone?()
    }

    /// How a navigation that failed ended: cancelled, timed out, or failed.
    private static func result(_ error: any Error) -> WebNavigationResult {
        switch (error as NSError).code {
        case NSURLErrorCancelled: .cancelled
        case NSURLErrorTimedOut: .timeout
        default: .failure
        }
    }
}
