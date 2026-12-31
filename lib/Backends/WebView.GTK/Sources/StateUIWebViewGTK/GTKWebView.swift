// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
import CWebKitGTK
import StateUIGTK
import StateUI
@_spi(Host) import StateUIHost

/// A WebView on GTK: WebKitGTK's own web view, telling what its page does by the host layer's web rules.
/// Design: docs/design/platforms/gtk/controls.md#a-web-view
@MainActor
final class GTKWebView: GTKControl {
    let widget: UnsafeMutablePointer<GtkWidget>

    /// What the view tells: a navigation beginning, one ending, the ways back and forward as they change, and its
    /// web process gone.
    var onNavigating: ((WebNavigationKind, String) -> Void)?
    var onNavigated: ((WebNavigationResult, WebNavigationKind, String) -> Void)?
    var onCanGoBack: ((Bool) -> Void)?
    var onCanGoForward: ((Bool) -> Void)?
    var onProcessGone: (() -> Void)?

    /// The page last asked for, which WebKit gives back as an address alone.
    private(set) var source: WebViewSource?

    private var history = WebHistoryWays()
    private var cause = WebNavigationCause()
    private var reloadSource = WebReloadSource()
    private var requestedLoad = false

    /// Why the navigation WebKit decides on next began, as its action says.
    private var told = WebNavigationKind.newPage

    /// Whether the navigation under way failed, so its finish tells nothing more.
    private var failed = false

    init() {
        widget = webkit_web_view_new()!.assumingMemoryBound(to: GtkWidget.self)
        g_object_ref_sink(widget)
        GTKWebKitSignals.connect(self)
    }

    isolated deinit {
        g_object_unref(widget)
    }

    /// WebKit's web view, as WebKit's calls take it.
    var webView: UnsafeMutableRawPointer { UnsafeMutableRawPointer(widget) }

    /// The address WebKit shows; nil before its first page.
    var address: String? { webkit_web_view_get_uri(webView).map { String(cString: $0) } }

    // MARK: - What the tree gives it

    /// Shows `source` - the agent it is handed with already the view's (`applies`); none leaves the page as it is,
    /// and the page given after it is shown again.
    func show(_ source: WebViewSource?) {
        guard source != self.source else { return }
        self.source = source
        guard let source else { return }
        request(source)
    }

    private func request(_ source: WebViewSource) {
        reloadSource.requested(source)
        requestedLoad = true
        switch source {
        case .address(let address): webkit_web_view_load_uri(webView, address)
        case .html(let document, let baseURL?): webkit_web_view_load_html(webView, document, baseURL)
        case .html(let document, nil): webkit_web_view_load_uri(webView, WebDocumentAddress.address(of: document))
        }
    }

    /// What the view calls itself to the servers it asks; nil for WebKit's own.
    var userAgent: String? {
        get { webkit_settings_get_user_agent(webkit_web_view_get_settings(webView)).map { String(cString: $0) } }
        set { webkit_settings_set_user_agent(webkit_web_view_get_settings(webView), newValue) }
    }

    // MARK: - Its acts

    /// Takes the program's step - back, forward, the page again - which the navigation it begins is told as.
    func step(_ step: WebNavigationKind) {
        let possible: Bool = switch step {
        case .back: webkit_web_view_can_go_back(webView) != 0
        case .forward: webkit_web_view_can_go_forward(webView) != 0
        default: reloadSource.value != nil || address != nil || webkit_web_view_is_loading(webView) != 0
        }
        guard cause.ask(step, if: possible) else { return }
        switch step {
        case .back:
            nativeTookOver()
            webkit_web_view_go_back(webView)
        case .forward:
            nativeTookOver()
            webkit_web_view_go_forward(webView)
        default:
            if let source = reloadSource.value {
                if webkit_web_view_is_loading(webView) != 0 { webkit_web_view_stop_loading(webView) }
                request(source)
            } else { webkit_web_view_reload(webView) }
        }
    }

    private func nativeTookOver() {
        requestedLoad = false
        reloadSource.takenOver()
    }

    /// Runs `script` in the page, answering what it evaluated to as text (`ScriptAnswer`).
    func evaluate(_ script: String) async throws -> String? {
        try await GTKWebKitSignals.evaluate(script, in: self)
    }

    /// Ends the web process under the view, as the system does when memory runs short.
    func endContent() {
        webkit_web_view_terminate_web_process(webView)
    }

    // MARK: - What WebKit tells

    /// WebKit decides on a navigation to `address`: what its action says it is - a step through the history back or
    /// forward by where it lands (`WebHistoryWays.step`).
    func decided(_ navigationType: Int32, landingOn address: String) {
        told = switch navigationType {
        case NavigationType.reload: .reload
        case NavigationType.backForward: WebHistoryWays.step(landingOn: address, behind: behind)
        default: .newPage
        }
    }

    /// The addresses of the pages behind as the page shown arrived: by WebKit's decision on a step, its list already
    /// stands at the step's end.
    private var behind: [String] = []

    /// The addresses of the pages behind the one shown, as WebKit's list of pages holds them.
    private var pagesBehind: [String] {
        guard let pages = webkit_web_view_get_back_forward_list(webView) else { return [] }
        var addresses: [String] = []
        var index: Int32 = -1
        while let item = webkit_back_forward_list_get_nth_item(pages, index) {
            addresses.append(webkit_back_forward_list_item_get_uri(item).map { String(cString: $0) } ?? "")
            index -= 1
        }
        return addresses
    }

    /// A load moved on: it began, its page came, or it ended.
    func loadChanged(_ event: Int32) {
        let address = self.address ?? ""
        switch event {
        case LoadEvent.started:
            if requestedLoad { requestedLoad = false }
            else { reloadSource.takenOver() }
            failed = false
            let event = cause.begin(told: told)
            told = .newPage
            onNavigating?(event, address)
        case LoadEvent.committed:
            reloadSource.committed()
        case LoadEvent.finished where !failed:
            behind = pagesBehind
            onNavigated?(.success, cause.current, address)
        default:
            break
        }
        historyChanged()
    }

    /// A load failed: called off, or not fetched.
    func loadFailed(_ address: String, cancelled: Bool) {
        failed = true
        onNavigated?(cancelled ? .cancelled : .failure, cause.current, address)
    }

    /// The pages behind and ahead may have changed: each way said as it changes (`WebHistoryWays`).
    func historyChanged() {
        let changes = history.changes(
            back: webkit_web_view_can_go_back(webView) != 0, forward: webkit_web_view_can_go_forward(webView) != 0)
        if let back = changes.back { onCanGoBack?(back) }
        if let forward = changes.forward { onCanGoForward?(forward) }
    }

    /// The web process under the view ended.
    func processGone() {
        onProcessGone?()
    }

    /// WebKit's `WebKitLoadEvent` cases the view tells.
    private enum LoadEvent {
        static let started: Int32 = 0
        static let committed: Int32 = 2
        static let finished: Int32 = 3
    }

    /// WebKit's `WebKitNavigationType` cases the view tells apart.
    private enum NavigationType {
        static let backForward: Int32 = 2
        static let reload: Int32 = 3
    }
}
