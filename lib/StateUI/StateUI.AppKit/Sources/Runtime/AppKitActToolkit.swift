// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple

/// AppKit's part of the acts every host performs (`HostActPerformer`): the clock and the zones, a question as an
/// alert on the window the user is looking at, a word to VoiceOver, the keyboard's focus, a value kept.
///
/// THE FOCUS IS THE PLATFORM'S: the host asks the window who holds it and never mirrors that identity as state.
/// `hideOnScreenKeyboard` takes the focus off whatever holds it in the window the user is looking at, answering
/// whether anything did.
/// Design: docs/design/host/runtime.md#acts
@MainActor
final class AppKitActToolkit: ActToolkit {
    private unowned let runtime: AppKitRuntime

    /// The question showing now, where one is.
    private(set) var showing: AppKitQuestion?

    /// What the host told the screen reader, in order, where a test asked for it with `[]`; nil keeps nothing.
    var announcedForTesting: [String]?

    init(runtime: AppKitRuntime) {
        self.runtime = runtime
    }

    let host = "AppKit"

    func localDateTime() -> LocalDateTime {
        SystemFacts.localDateTime()
    }

    func utcOffset(of name: String?, on day: LocalDate?) -> Int? {
        SystemFacts.utcOffset(of: name, on: day)
    }

    /// Asks in AppKit's alert, a sheet on the window asked over.
    /// Design: docs/design/host/runtime.md#questions-for-the-user
    func show(
        _ question: HostQuestion, over window: MountedElement?,
        answered: @escaping (Result<HostQuestion.Given, ActFailure>) -> Void
    ) -> MountedElement? {
        guard let window = runtime.window(asked: window), let element = runtime.element(of: window) else {
            return nil
        }
        let asked = AppKitQuestion(question, in: window)
        showing = asked
        asked.ask(presenting: runtime.presentsWindows) { [weak self] given in
            self?.showing = nil
            answered(.success(given))
        }
        return element
    }

    /// Tells the screen reader `words`, now, over whatever it was saying.
    func announce(_ words: String) {
        announcedForTesting?.append(words)
        NSAccessibility.post(
            element: runtime.userWindow ?? NSApp as Any, notification: .announcementRequested,
            userInfo: [.announcement: words, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    /// The share sheet showing now, where one does.
    private(set) var sharing: AppKitShareSheet?

    func share(
        _ shared: HostShare, over window: MountedElement?, answered: @escaping (Result<ShareResult, ActFailure>) -> Void
    ) -> MountedElement? {
        guard let window = runtime.window(asked: window), let element = runtime.element(of: window),
              let view = window.contentView
        else { return nil }
        let sheet = AppKitShareSheet(shared)
        sharing = sheet
        sheet.offer(over: view, presenting: runtime.presentsWindows) { [weak self] done in
            self?.sharing = nil
            answered(done)
        }
        return element
    }

    /// The pasteboard the clipboard's acts write and read: the system's general one - a test's own, of its own
    /// name, where it gives one.
    var pasteboard = NSPasteboard.general

    func writeClipboard(_ words: String, answered: @escaping (Result<Void, ActFailure>) -> Void) {
        pasteboard.clearContents()
        answered(pasteboard.setString(words, forType: .string)
            ? .success(()) : .failure(ActFailure("The pasteboard refused the text")))
    }

    func readClipboard(answered: @escaping (Result<String?, ActFailure>) -> Void) {
        answered(.success(pasteboard.string(forType: .string)))
    }

    /// Shows every window in `theme`: AppKit's application appearance, none for the system's.
    func useTheme(_ theme: Theme?) {
        NSApplication.shared.appearance = switch theme {
        case .light?: NSAppearance(named: .aqua)
        case .dark?: NSAppearance(named: .darkAqua)
        case nil: nil
        }
    }

    /// Keeps the accent the user chose for the Mac: AppKit draws its controls in it.
    func useAccentColor(_ accent: Color?) -> Bool { false }

    /// Takes the focus off whatever holds it in the window asked; whether anything did.
    func hideOnScreenKeyboard(in window: MountedElement?) -> Bool {
        guard let window = runtime.window(asked: window),
              let holder = window.firstResponder as? NSView,
              holder !== window.contentView
        else { return false }

        return window.makeFirstResponder(nil)
    }

    func focus(_ element: MountedElement) -> Bool? {
        guard let view = (element.native as? AppKitElement)?.view else { return nil }
        guard let window = view.window, let focusable = AppKitFocus.focusable(in: view) else { return false }
        return window.makeFirstResponder(focusable)
    }

    func unfocus(_ element: MountedElement) -> Bool {
        guard let view = (element.native as? AppKitElement)?.view else { return false }
        if let window = view.window, AppKitFocus.holds(view, window.firstResponder) { window.makeFirstResponder(nil) }
        return true
    }

    func keep(_ call: HostActCall) -> Bool {
        switch call.act {
        case .persistValue: runtime.savePersistent(call)
        case .persistSceneValue: runtime.keepSceneValue(call)
        default: return false
        }
        return true
    }

    /// An ItemsView's scroll to an item, a map's slide to a region, and a web view's steps and scripts.
    func performOwn(_ call: HostActCall) -> Bool {
        let owners: [ActKey: String] = [
            .scrollTo: "an ItemsView", .moveToRegion: "a Map",
            .goBack: "a web view", .goForward: "a web view", .reload: "a web view", .evaluateJavaScript: "a web view",
        ]
        guard let owner = owners[call.act] else { return false }
        let core = CoreLink()
        do {
            let element = try runtime.runtime.tree.element(for: call)
            switch (call.act, (element.native as? AppKitElement)?.view) {
            case (.scrollTo, let items as AppKitItemsView):
                items.scroll(
                    to: call.arguments.value(1)?.string ?? "",
                    alignment: call.arguments.value(2).flatMap(ScrollAlignment.init(memberValue:)) ?? .nearest,
                    answering: call)
                return true
            case (.moveToRegion, let map as MapKitView):
                guard let region = call.arguments.value(1).flatMap(MapRegion.init(memberValue:)) else {
                    core.fail(call, "moveToRegion was given no region", log: { AppKitRuntime.log.error($0) })
                    return true
                }
                map.show(region, sliding: true)
            case (.goBack, let web as WebKitView), (.goForward, let web as WebKitView), (.reload, let web as WebKitView),
                (.evaluateJavaScript, let web as WebKitView):
                web.perform(call, through: core)
                return true
            default:
                core.fail(call, "\(call.act.name) is an act of \(owner)", log: { AppKitRuntime.log.error($0) })
                return true
            }
            core.reply(call, [])
        } catch {
            core.fail(call, error.reason, log: { AppKitRuntime.log.error($0) })
        }
        return true
    }

    func performRegistered(_ call: HostActCall) -> Bool {
        AppKitInterop.acts.perform(
            call, in: runtime.runtime.tree, core: CoreLink(), view: { ($0.native as? AppKitElement)?.view },
            log: { AppKitRuntime.log.error($0) })
    }

    func log(_ message: String) {
        AppKitRuntime.log.error(message)
    }
}
#endif
