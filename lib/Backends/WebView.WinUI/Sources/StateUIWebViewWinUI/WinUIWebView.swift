// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CWebViewWinUI
import StateUIWinUI
import StateUI
@_spi(Host) import StateUIHost

/// A WebView on WinUI: WinUI's WebView2, made by the backend's relay. What the page does comes back as the element's
/// events - why a navigation began and when a way back or forward opens, by the host layer's web rules.
/// Design: docs/design/platforms/winui/controls.md#a-web-view
@MainActor
final class WinUIWebView: WinUIControl {
    let element: OpaquePointer

    /// What the view tells: a navigation beginning, one ending, the ways back and forward as they change, and its
    /// web process gone.
    var onNavigating: ((WebNavigationKind, String) -> Void)?
    var onNavigated: ((WebNavigationResult, WebNavigationKind, String) -> Void)?
    var onCanGoBack: ((Bool) -> Void)?
    var onCanGoForward: ((Bool) -> Void)?
    var onProcessGone: (() -> Void)?

    private var cause = WebNavigationCause()
    private var history = WebHistoryWays()
    private var reloadSource = WebReloadSource()
    private let number: Int64

    /// How many documents with no address of their own it was given: each is shown at an address of its own.
    private var written = 0

    /// What the view calls itself; the page last asked for - its address, and the document written in place there -
    /// whether the next navigation to begin is that page, and whether the one under way is; and the source loaded
    /// last, which `shownSource` answers while the view shows its document.
    private var agent = ""
    private var asked: (address: String, document: String?)?
    private var requestedLoad = false
    private var requestedUnderWay = false
    private var loaded: WebViewSource?

    init() {
        WinUIWebViewCallbacks.listen()
        number = WinUIWebViewCallbacks.reserve()
        element = stateui_webview_winui_make(number, Self.ownAddress(number))!
        WinUIWebViewCallbacks.hold(self, as: number)
    }

    isolated deinit {
        WinUIWebViewCallbacks.forget(number)
        stateui_webview_winui_release(element, number)
    }

    // MARK: - What the tree gives it

    /// What the view calls itself to a server from the next page on; nil for the runtime's own.
    func setUserAgent(_ agent: String?) {
        self.agent = agent ?? ""
        stateui_webview_winui_set_agent(element, number, self.agent)
    }

    /// Shows the page at an address, or a document written in place - at its own address, else at one the backend
    /// gives it - the agent it is handed with already the view's (`applies`); no source leaves the page as it is.
    func show(_ source: WebViewSource?) {
        guard let source else { return }
        request(source)
    }

    /// Loads `source` whole; the complete source stands for a reload until it arrives (`WebReloadSource`).
    private func request(_ source: WebViewSource) {
        reloadSource.requested(source)
        requestedLoad = true
        loaded = source
        switch source {
        case .address(let address): go((address, nil))
        case .html(let document, let base?): go((Self.asAsked(base), document))
        case .html(let document, nil):
            written += 1
            go((Self.documentAddress(number, written), document))
        }
    }

    private func go(_ page: (address: String, document: String?)) {
        asked = page
        if let document = page.document {
            stateui_webview_winui_show(element, number, page.address, document, agent)
        } else {
            stateui_webview_winui_show(element, number, page.address, nil, agent)
        }
    }

    /// `address` as WebView2 asks for it again - its scheme and host in small letters, its path at least a slash -
    /// which a document written in place there is served by.
    /// Design: docs/design/platforms/winui/controls.md#a-web-view
    static func asAsked(_ address: String) -> String {
        guard let marker = address.firstRange(of: "://") else { return address }
        let rest = address[marker.upperBound...]
        let hostEnd = rest.firstIndex { "/?#".contains($0) } ?? rest.endIndex
        let path = rest[hostEnd...]
        return address[..<marker.lowerBound].lowercased() + "://" + rest[..<hostEnd].lowercased()
            + (path.first == "/" ? "" : "/") + path
    }

    /// Where the view `view` shows its `count`th document with no address of its own: a name no network answers.
    static func documentAddress(_ view: Int64, _ count: Int) -> String {
        ownAddress(view) + "\(count)"
    }

    /// The address the view `view`'s documents with no address of their own stand under.
    static func ownAddress(_ view: Int64) -> String {
        "https://page.stateui.invalid/\(view)/"
    }

    // MARK: - Its acts

    /// Steps back or forward, or loads the page again - the navigation's cause the program's step. The page again
    /// asks for the source the reload rule still holds, else is WebView2's own.
    func step(_ step: WebNavigationKind) {
        let source = step == .reload ? reloadSource.value : nil
        guard cause.ask(step, if: source != nil || stateui_webview_winui_can_step(element, step.rawValue)) else { return }
        if let source { return request(source) }
        if step != .reload { tookOver() }
        stateui_webview_winui_step(element, step.rawValue)
    }

    /// A navigation the view did not ask for gives the page again to WebView2's own history.
    private func tookOver() {
        requestedLoad = false
        requestedUnderWay = false
        reloadSource.takenOver()
    }

    /// Runs `script` in the page, answering what it evaluated to as text (`ScriptAnswer`); throws where it did not
    /// run.
    func evaluate(_ script: String) async throws -> String? {
        try await withCheckedThrowingContinuation { answer in
            stateui_webview_winui_evaluate(element, script, WinUIWebViewCallbacks.wait(answer))
        }
    }

    // MARK: - What a test reads

    /// What WebView2 holds of the view - "address" the page's, "document" the one written in place it shows there,
    /// "agent" what it calls itself.
    func read(_ what: String) -> String {
        let length = Int(stateui_webview_winui_read(element, number, what, nil, 0))
        var bytes = [CChar](repeating: 0, count: length + 1)
        _ = bytes.withUnsafeMutableBufferPointer {
            stateui_webview_winui_read(element, number, what, $0.baseAddress, Int32($0.count))
        }
        return String(decoding: bytes.prefix(length).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    /// The page the view shows: the document last written in place where WebView2 stands at the address answering
    /// it, else the address it stands at.
    var shownSource: WebViewSource {
        if case .html(let document, _)? = loaded, let loaded, read("document") == document { return loaded }
        return .address(read("address"))
    }

    /// Ends the processes drawing its pages, as the system ends a web process; whether any was ended.
    func endContent() -> Bool {
        stateui_webview_winui_end_content(element)
    }

    // MARK: - What the page does

    func navigating(told: WebNavigationKind, to address: String) {
        if requestedLoad {
            requestedLoad = false
            requestedUnderWay = true
        } else {
            tookOver()
        }
        onNavigating?(cause.begin(told: told), address)
    }

    func navigated(_ result: WebNavigationResult, at address: String) {
        if requestedUnderWay, result == .success { reloadSource.committed() }
        requestedUnderWay = false
        onNavigated?(result, cause.current, address)
    }

    func historyChanged(back: Bool, forward: Bool) {
        let changed = history.changes(back: back, forward: forward)
        if let back = changed.back { onCanGoBack?(back) }
        if let forward = changed.forward { onCanGoForward?(forward) }
    }

    func ended() {
        onProcessGone?()
    }

    /// WebView2 did not start: the page asked for failed, and no other comes.
    func unstarted() {
        requestedUnderWay = false
        onNavigated?(.failure, cause.begin(told: .newPage), asked?.address ?? "")
    }
}
