// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple

/// UIKit's part of the acts every host performs (`HostActPerformer`): the clock and the zones, a question as an
/// alert over what the user's window shows, a word to VoiceOver, the keyboard's focus, a value kept.
/// Design: docs/design/platforms/uikit/runtime.md#acts
@MainActor
final class UIKitActToolkit: ActToolkit {
    private unowned let runtime: UIKitRuntime

    /// The question showing now, where one is.
    private(set) var showing: UIKitQuestion?

    /// What the host told VoiceOver, in order, where a test asked for it with `[]`; nil keeps nothing.
    var announcedForTesting: [String]?

    init(runtime: UIKitRuntime) {
        self.runtime = runtime
    }

    let host = "UIKit"

    func localDateTime() -> LocalDateTime {
        SystemFacts.localDateTime()
    }

    func utcOffset(of name: String?, on day: LocalDate?) -> Int? {
        SystemFacts.utcOffset(of: name, on: day)
    }

    /// Asks in UIKit's alert over what the window asked shows - its top sheet, else its pages - once nothing moves.
    func show(
        _ question: HostQuestion, over window: MountedElement?,
        answered: @escaping (Result<HostQuestion.Given, ActFailure>) -> Void
    ) -> MountedElement? {
        guard let root = runtime.root(asked: window), let window = root.view.window.flatMap(runtime.element(of:))
        else { return nil }
        let asked = UIKitQuestion(question)
        showing = asked
        asked.ask(in: root) { [weak self] given in
            self?.showing = nil
            answered(.success(given))
        }
        return window
    }

    func announce(_ words: String) {
        announcedForTesting?.append(words)
        UIAccessibility.post(notification: .announcement, argument: words)
    }

    /// The share sheet showing now, where one does.
    private(set) var sharing: UIKitShareSheet?

    func share(
        _ shared: HostShare, over window: MountedElement?, answered: @escaping (Result<ShareResult, ActFailure>) -> Void
    ) -> MountedElement? {
        guard let root = runtime.root(asked: window), let window = root.view.window.flatMap(runtime.element(of:))
        else { return nil }
        let sheet = UIKitShareSheet(shared)
        sharing = sheet
        sheet.offer(in: root) { [weak self] done in
            self?.sharing = nil
            answered(done)
        }
        return window
    }

    /// The pasteboard the clipboard's acts write and read: the system's general one - a test's own, of its own
    /// name, where it gives one.
    var pasteboard = UIPasteboard.general

    func writeClipboard(_ words: String, answered: @escaping (Result<Void, ActFailure>) -> Void) {
        pasteboard.string = words
        answered(.success(()))
    }

    /// iOS asks the user before an application reads what another put on the pasteboard; refused, it reads none.
    func readClipboard(answered: @escaping (Result<String?, ActFailure>) -> Void) {
        answered(.success(pasteboard.string))
    }

    /// Shows every window in `theme`: each window's own style, unspecified for the system's.
    func useTheme(_ theme: Theme?) {
        for (_, controller) in runtime.roster.windows {
            controller.window?.overrideUserInterfaceStyle = Self.style(theme)
        }
    }

    /// Tints every window in `accent`, the system's again where nil: iOS lets the user choose no accent, so the
    /// application's stands.
    func useAccentColor(_ accent: Color?) -> Bool {
        for (_, controller) in runtime.roster.windows { controller.window?.tintColor = Self.tint(accent) }
        return true
    }

    /// UIKit's tint for `accent`; nil for the system's.
    static func tint(_ accent: Color?) -> UIColor? {
        accent.flatMap { UIColor(stateUI: $0.memberValue) }
    }

    /// UIKit's style for `theme`.
    static func style(_ theme: Theme?) -> UIUserInterfaceStyle {
        switch theme {
        case .light?: .light
        case .dark?: .dark
        case nil: .unspecified
        }
    }

    /// Takes the keyboard down: whatever holds the focus in the window asked gives it up; whether anything did.
    func hideOnScreenKeyboard(in window: MountedElement?) -> Bool {
        guard let window = runtime.window(asked: window), Self.holder(in: window) != nil else { return false }
        return window.endEditing(true)
    }

    func focus(_ element: MountedElement) -> Bool? {
        guard let view = (element.native as? UIKitElement)?.view else { return nil }
        guard let focusable = Self.focusable(in: view) else { return false }
        (view as? UIKitBarSearchView)?.resignsAfterPresentation = false
        // Not every view that takes the focus says so: the elements hear it moved.
        defer { runtime.focusMoved() }
        return focusable.becomeFirstResponder()
    }

    func unfocus(_ element: MountedElement) -> Bool {
        guard let view = (element.native as? UIKitElement)?.view else { return false }
        if let bar = view as? UIKitBarSearchView, bar.controller?.isBeingPresented == true, bar.isFirstResponder {
            bar.resignsAfterPresentation = true
        } else {
            Self.holder(in: view)?.resignFirstResponder()
        }
        runtime.focusMoved()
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

    /// A web view's own acts: stepping back or forward, loading again, running a script - which answers once the
    /// page has run it; an ItemsView's scroll to an item; and a map's slide to a region.
    func performOwn(_ call: HostActCall) -> Bool {
        guard [.goBack, .goForward, .reload, .evaluateJavaScript, .scrollTo, .moveToRegion].contains(call.act) else {
            return false
        }
        let core = CoreLink()
        let element: MountedElement
        do {
            element = try runtime.runtime.tree.element(for: call)
        } catch {
            core.fail(call, error.reason, log: { UIKitRuntime.log.error($0) })
            return true
        }
        if call.act == .scrollTo {
            guard let items = (element.native as? UIKitElement)?.view as? UIKitItemsView else {
                core.fail(call, "scrollTo is an act of an ItemsView", log: { UIKitRuntime.log.error($0) })
                return true
            }
            items.scroll(
                to: call.arguments.value(1)?.string ?? "",
                alignment: call.arguments.value(2).flatMap(ScrollAlignment.init(memberValue:)) ?? .nearest,
                answering: call)
            return true
        }
        if call.act == .moveToRegion {
            guard let map = (element.native as? UIKitElement)?.view as? MapKitView else {
                core.fail(call, "moveToRegion is an act of a Map", log: { UIKitRuntime.log.error($0) })
                return true
            }
            guard let region = call.arguments.value(1).flatMap(MapRegion.init(memberValue:)) else {
                core.fail(call, "moveToRegion was given no region", log: { UIKitRuntime.log.error($0) })
                return true
            }
            map.show(region, sliding: true)
            core.reply(call, [])
            return true
        }
        guard let web = (element.native as? UIKitElement)?.view as? WebKitView else {
            core.fail(call, "\(call.act.name) is an act of a web view", log: { UIKitRuntime.log.error($0) })
            return true
        }
        web.perform(call, through: core)
        return true
    }

    /// The application's own acts, registered through `StateUIActs`.
    func performRegistered(_ call: HostActCall) -> Bool {
        UIKitInterop.acts.perform(
            call, in: runtime.runtime.tree, core: CoreLink(), view: { ($0.native as? UIKitElement)?.view },
            log: { UIKitRuntime.log.error($0) })
    }

    func log(_ message: String) {
        UIKitRuntime.log.error(message)
    }

    /// The view that takes the focus for `view`: it, or the first view in it that can.
    private static func focusable(in view: UIView) -> UIView? {
        if view.canBecomeFirstResponder { return view }
        for child in view.subviews { if let found = focusable(in: child) { return found } }
        return nil
    }

    /// The view holding the focus in `view`, where one does.
    private static func holder(in view: UIView) -> UIView? {
        if view.isFirstResponder { return view }
        for child in view.subviews { if let found = holder(in: child) { return found } }
        return nil
    }
}
#endif
