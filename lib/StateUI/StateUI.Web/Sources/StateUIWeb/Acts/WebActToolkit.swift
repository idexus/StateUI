// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The Web's part of the acts every host performs (`HostActPerformer`): the clock and the zones as the browser has
/// them, a question in the browser's modal dialog, a word to the screen reader through the page's live region, the
/// focus, a value kept in the browser's storage for the page's site, a list scrolled to an item, and a web view's
/// steps and scripts.
/// Design: docs/design/platforms/web/runtime.md#acts
@MainActor
final class WebActToolkit: ActToolkit {
    private unowned let runtime: WebRuntime

    init(runtime: WebRuntime) {
        self.runtime = runtime
    }

    let host = "Web"

    func localDateTime() -> LocalDateTime {
        WebRelay.localDateTime
    }

    func utcOffset(of zone: String?, on day: LocalDate?) -> Int? {
        WebRelay.utcOffset(of: zone, on: day)
    }

    /// The question shown, held until the user answers it: the host layer shows one at a time.
    private var asking: WebQuestion?

    /// Design: docs/design/platforms/web/pages.md#questions-for-the-user
    func show(
        _ question: HostQuestion, over window: MountedElement?,
        answered: @escaping (Result<HostQuestion.Given, ActFailure>) -> Void
    ) -> MountedElement? {
        guard let window = runtime.window(asked: window) else { return nil }
        let shown = WebQuestion(question) { [weak self] given in
            self?.asking = nil
            answered(.success(given))
        }
        asking = shown
        shown.show()
        return window
    }

    /// The window shown went: the question standing over it goes with it, answering nobody - the host layer answers
    /// it (`HostActPerformer.windowsOpen`).
    func windowWent() {
        asking?.withdraw()
        asking = nil
    }

    func announce(_ words: String) {
        WebRelay.announce(words)
    }

    /// The browser's share sheet where it has one: shared where the user sends it on, cancelled where they take it
    /// away; a browser with none fails the act with that reason.
    func share(
        _ shared: HostShare, over window: MountedElement?, answered: @escaping (Result<ShareResult, ActFailure>) -> Void
    ) -> MountedElement? {
        guard let window = runtime.window(asked: window) else { return nil }
        let listener = WebRelay.once {
            let words = WebRelay.fileWords
            answered(WebRelay.fileKept ? .success(words == "1" ? .completed : .cancelled) : .failure(ActFailure(words)))
        }
        WebRelay.share(text: shared.text, address: shared.address, listener)
        return window
    }

    func writeClipboard(_ words: String, answered: @escaping (Result<Void, ActFailure>) -> Void) {
        let listener = WebRelay.once {
            answered(WebRelay.fileKept ? .success(()) : .failure(ActFailure(WebRelay.fileWords)))
        }
        WebRelay.writeClipboard(words, listener)
    }

    /// The browser asks the user before a page reads the clipboard; refused, the read fails with its reason.
    func readClipboard(answered: @escaping (Result<String?, ActFailure>) -> Void) {
        let listener = WebRelay.once {
            let words = WebRelay.fileWords
            answered(WebRelay.fileKept ? .success(words.isEmpty ? nil : words) : .failure(ActFailure(words)))
        }
        WebRelay.readClipboard(listener)
    }

    func useTheme(_ theme: Theme?) {
        WebRelay.useTheme(theme)
        WebEnvironment.reportWords(to: CoreLink(), in: theme ?? (WebRelay.prefersDark ? .dark : .light))
    }

    /// Draws the page's controls in `accent`, the host's own again where nil: a browser lets the user choose no
    /// accent for a page, so the application's stands. The accent the page draws in is reported again.
    func useAccentColor(_ accent: Color?) -> Bool {
        WebRelay.useAccentColor(accent?.memberValue.argb)
        CoreLink().setAccentColor(Color(argb: WebRelay.accentColor))
        return true
    }

    /// Takes the focus off the field holding it in the window the browser shows, the one asked.
    func hideOnScreenKeyboard(in window: MountedElement?) -> Bool {
        runtime.window(asked: window) != nil && WebRelay.blurField()
    }

    func focus(_ element: MountedElement) -> Bool? {
        guard let view = (element.native as? WebElement)?.view else { return nil }
        return WebRelay.focus(view.node)
    }

    func unfocus(_ element: MountedElement) -> Bool {
        guard let view = (element.native as? WebElement)?.view else { return false }
        WebRelay.unfocus(view.node)
        return true
    }

    func keep(_ call: HostActCall) -> Bool {
        switch call.act {
        case .persistValue:
            WebKeptValues.keep(call, application: runtime.keptUnder)
        case .persistSceneValue:
            let scenes = runtime.scenes
            if scenes.keep(call.arguments), let text = scenes.changed(root: runtime.runtime.tree.root) {
                WebKeptValues.writeScenes(text, application: runtime.keptUnder)
            }
        default:
            return false
        }
        return true
    }

    /// An ItemsView's scroll to an item, and a web view's steps and scripts - which a document of another site takes
    /// none of.
    func performOwn(_ call: HostActCall) -> Bool {
        let owners: [ActKey: String] = [
            .scrollTo: "an ItemsView",
            .goBack: "a web view", .goForward: "a web view", .reload: "a web view", .evaluateJavaScript: "a web view",
        ]
        guard let owner = owners[call.act] else { return false }
        let core = runtime.runtime.core
        let elsewhere = "the page cannot reach into a document of another site"
        do {
            let element = try runtime.runtime.tree.element(for: call)
            switch (call.act, (element.native as? WebElement)?.view) {
            case (.scrollTo, let items as WebItemsView):
                items.scroll(
                    to: call.arguments.value(1)?.string ?? "",
                    alignment: call.arguments.value(2).flatMap(ScrollAlignment.init(memberValue:)) ?? .nearest,
                    answering: call)
                return true
            case (.goBack, let frame as WebIFrameView), (.goForward, let frame as WebIFrameView),
                 (.reload, let frame as WebIFrameView):
                let step: WebNavigationKind = call.act == .goBack ? .back : call.act == .goForward ? .forward : .reload
                guard frame.step(step) else {
                    core.fail(call, elsewhere, log: log)
                    return true
                }
            case (.evaluateJavaScript, let frame as WebIFrameView):
                let ran = frame.evaluate(call.arguments.value(1)?.string ?? "")
                guard ran.ran else {
                    core.fail(call, elsewhere, log: log)
                    return true
                }
                core.reply(call, [ran.answer.memberValue])
                return true
            default:
                core.fail(call, "\(call.act.name) is an act of \(owner)", log: log)
                return true
            }
            core.reply(call, [])
        } catch {
            core.fail(call, error.reason, log: log)
        }
        return true
    }

    func performRegistered(_ call: HostActCall) -> Bool {
        WebInterop.acts.perform(
            call, in: runtime.runtime.tree, core: runtime.runtime.core, view: { ($0.native as? WebElement)?.view },
            log: log)
    }

    func log(_ message: String) {
        WebRuntime.log.error(message)
    }
}
