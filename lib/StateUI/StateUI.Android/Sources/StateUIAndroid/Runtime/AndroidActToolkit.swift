// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// Android's part of the acts every host performs (`HostActPerformer`): the clock and the zones, a question in the
/// platform's own dialog, a word to TalkBack, the focus and the keyboard, a value kept, and a web view's own acts.
/// A dialog and a script answer later, under a ticket they hand back - a number of the host's one count
/// (`HostNumbers`).
/// Design: docs/design/platforms/android/runtime.md#acts
@MainActor
final class AndroidActToolkit: ActToolkit {
    private let core: CoreLink

    /// The activity standing now, which shows a dialog, and its root and tree: the process's acts outlive each.
    private var context: jobject { AndroidRuntime.context }
    private var root: jobject { AndroidRuntime.shared!.root.reference }
    private func tree() -> MountedTree { AndroidRuntime.shared!.runtime.tree }

    /// The dialogs showing, by ticket, each with what hears its answer.
    private let dialogs = NumberedTable<(Result<HostQuestion.Given, ActFailure>) -> Void>()

    /// The scripts not answered yet, by ticket.
    private let scripts = NumberedTable<HostActCall>()

    /// The tickets of the scripts waiting for their answer, oldest first.
    var waitingScripts: [Int64] { scripts.numbers }

    init(core: CoreLink) {
        self.core = core
    }

    /// Lets go of the dialogs the activity before left unanswered: their questions are asked again.
    func forgetDialogs() {
        dialogs.removeAll()
    }

    let host = "Android Views"

    func localDateTime() -> LocalDateTime {
        let clock = (Java.frame { Java.callStaticObject(JavaAPI.environment, JavaAPI.clock).map(Java.intsOf) } ?? [])
            .map(Int.init) + Array(repeating: 0, count: 7)
        return LocalDateTime(
            date: LocalDate(year: clock[0], month: clock[1], day: clock[2]),
            time: LocalTime(hour: clock[3], minute: clock[4], second: clock[5], millisecond: clock[6]))
    }

    func utcOffset(of zone: String?, on day: LocalDate?) -> Int? {
        let minutes = Java.frame {
            Java.callStaticInt(
                JavaAPI.environment, JavaAPI.utcOffset, .object(zone.flatMap(Java.string)),
                .int(Int32(day?.year ?? 0)), .int(Int32(day?.month ?? 0)), .int(Int32(day?.day ?? 0)))
        }
        return minutes == Int32.min ? nil : Int(minutes)
    }

    /// Puts a question to the user in the platform's own dialog over the activity's window - the one asked, which
    /// is the one it shows; its answer comes back by its ticket.
    func show(
        _ question: HostQuestion, over asked: MountedElement?,
        answered: @escaping (Result<HostQuestion.Given, ActFailure>) -> Void
    ) -> MountedElement? {
        guard let window = AndroidRuntime.window(asked: asked) else { return nil }
        let ticket = dialogs.hold(answered)
        Java.frame {
            let context = context
            switch question.kind {
            case .alert:
                Java.callStatic(
                    JavaAPI.dialogs, JavaAPI.alert, .object(context), .long(ticket),
                    .object(Java.string(question.title ?? "")), .object(Java.string(question.message ?? "")),
                    .object(Java.string(question.accept)))
            case .confirm:
                Java.callStatic(
                    JavaAPI.dialogs, JavaAPI.confirm, .object(context), .long(ticket),
                    .object(Java.string(question.title ?? "")), .object(Java.string(question.message ?? "")),
                    .object(Java.string(question.accept)), .object(Java.string(question.cancelCaption)))
            case .chooseAction:
                // Android's list of actions draws no dangerous one apart.
                Java.callStatic(
                    JavaAPI.dialogs, JavaAPI.chooseAction, .object(context), .long(ticket),
                    .object(Java.string(question.title ?? "")), .object(Java.strings(question.choices)),
                    .object(Java.string(question.cancelCaption)))
            case .prompt:
                Java.callStatic(
                    JavaAPI.dialogs, JavaAPI.prompt, .object(context), .long(ticket),
                    .object(Java.string(question.title ?? "")), .object(Java.string(question.message ?? "")),
                    .object(Java.string(question.accept)), .object(Java.string(question.cancelCaption)),
                    .object(question.placeholder.flatMap(Java.string)),
                    .int(Int32(question.maximumLength ?? -1)),
                    .int(question.traits.inputType(password: false, multiLine: false)),
                    .object(Java.string(question.words)))
            }
        }
        return window
    }

    /// The act under `ticket` was answered: a dialog accepted or not, with the words chosen or typed; or a script's
    /// value as JSON, said as text (`ScriptAnswer`) - one not accepted fails, its page gone before it answered.
    func answered(ticket: Int64, accepted: Bool, words: String?) {
        if let call = scripts.take(ticket) {
            guard accepted else {
                return core.fail(call, "the page went before the script answered", log: { AndroidRuntime.log.error($0) })
            }
            return core.reply(call, [ScriptAnswer.text(json: words).memberValue])
        }
        dialogs.take(ticket)?(.success(HostQuestion.Given(accepted: accepted, words: words)))
    }

    /// The choice of actions under `ticket` was answered by the action at `place`.
    func actionChosen(ticket: Int64, place: Int) {
        dialogs.take(ticket)?(.success(HostQuestion.Given(chosen: place)))
    }

    /// What the host told the screen reader, in order, where a test asked for it with `[]`; nil keeps nothing.
    var announcedForTesting: [String]?

    /// What the user is offered to share now, and whether the activity has left for the chooser since.
    private(set) var sharing: (shared: HostShare, answered: (Result<ShareResult, ActFailure>) -> Void, left: Bool)?

    /// Whether a test holds the chooser unshown and answers it itself (`answerShareForTesting`).
    var holdsShareForTesting = false

    func share(
        _ shared: HostShare, over window: MountedElement?, answered: @escaping (Result<ShareResult, ActFailure>) -> Void
    ) -> MountedElement? {
        guard let element = AndroidRuntime.window(asked: window) else { return nil }
        sharing = (shared, answered, false)
        if !holdsShareForTesting {
            let offered = Java.frame {
                Java.callStaticBool(JavaAPI.share, JavaAPI.shareOffer, .object(context), .object(Java.string(shared.together)))
            }
            if !offered {
                sharing = nil
                answered(.failure(ActFailure("Android could not offer the share sheet")))
            }
        }
        return element
    }

    /// The activity's phase turned: a chooser it left for is over once it comes back - shared where the user picked
    /// a target, as Android tells nothing of a cancel.
    /// Design: docs/design/platforms/android/runtime.md#sharing
    func phaseTurned(_ phase: SessionPhase) {
        guard var waiting = sharing else { return }
        guard phase == .active else {
            waiting.left = true
            sharing = waiting
            return
        }
        guard waiting.left else { return }
        sharing = nil
        let chosen = Java.callStaticBool(JavaAPI.share, JavaAPI.shareTaken, .object(context))
        waiting.answered(.success(chosen ? .targetSelected : .unconfirmed))
    }

    /// A test's answer for the user: shared, or cancelled.
    func answerShareForTesting(shared: Bool) {
        guard let waiting = sharing else { return }
        sharing = nil
        waiting.answered(.success(shared ? .completed : .cancelled))
    }

    func writeClipboard(_ words: String, answered: @escaping (Result<Void, ActFailure>) -> Void) {
        let wrote = Java.frame {
            Java.callStaticBool(JavaAPI.clipboard, JavaAPI.clipboardWrite, .object(context), .object(Java.string(words)))
        }
        answered(wrote ? .success(()) : .failure(ActFailure("Android could not write the clipboard")))
    }

    /// The clipboard's words - or, where the activity's window is not in focus, why not: Android hands that window
    /// nothing, and an empty clipboard would be a lie.
    /// Design: docs/design/platforms/android/runtime.md#the-clipboard
    func readClipboard(answered: @escaping (Result<String?, ActFailure>) -> Void) {
        guard Java.frame({ Java.callStaticBool(JavaAPI.clipboard, JavaAPI.clipboardReadable, .object(context)) }) else {
            return answered(.failure(ActFailure("Android lets only the window in focus read the clipboard")))
        }
        let words: String? = Java.frame {
            Java.callStaticObject(JavaAPI.clipboard, JavaAPI.clipboardRead, .object(context)).map { Java.text($0) }
        }
        answered(.success(words))
    }

    func announce(_ words: String) {
        announcedForTesting?.append(words)
        Java.frame {
            Java.call(root, JavaAPI.announceForAccessibility, .object(Java.string(words)))
        }
    }

    /// Shows the application in `theme` as its own night mode, which every activity takes: the system keeps it from
    /// Android 12, the host before.
    func useTheme(_ theme: Theme?) {
        // The relay takes the theme's number, 0 for the system's.
        Java.callStatic(JavaAPI.environment, JavaAPI.useNightMode, .object(AndroidRuntime.context), .int(theme?.rawValue ?? 0))
    }

    /// Keeps the theme's accent, set before the activity starts - from Android 12 the user's.
    func useAccentColor(_ accent: Color?) -> Bool { false }

    /// Takes the keyboard down from whatever holds the focus in the activity's window, the one asked.
    func hideOnScreenKeyboard(in window: MountedElement?) -> Bool {
        guard AndroidRuntime.window(asked: window) != nil else { return false }
        return Java.callStaticBool(JavaAPI.environment, JavaAPI.hideKeyboard, .object(root))
    }

    func focus(_ element: MountedElement) -> Bool? {
        guard let view = (element.native as? AndroidElement)?.view else { return nil }
        if let bar = (view as? AndroidTextInputView)?.holder as? AndroidBarView,
           !Java.callBool(bar.reference, JavaAPI.revealSearch) { return false }
        return Java.callStaticBool(JavaAPI.views, JavaAPI.focus, .object(view.reference), .bool(true))
    }

    func unfocus(_ element: MountedElement) -> Bool {
        guard let view = (element.native as? AndroidElement)?.view else { return false }
        _ = Java.callStaticBool(JavaAPI.views, JavaAPI.focus, .object(view.reference), .bool(false))
        return true
    }

    func keep(_ call: HostActCall) -> Bool {
        switch call.act {
        case .persistValue: AndroidKeptValues.keep(call, context: context)
        case .persistSceneValue: AndroidRuntime.shared?.keepSceneValue(call)
        default: return false
        }
        return true
    }

    /// A web view's own acts - stepping back or forward, loading again, running a script, which answers by ticket -
    /// and an ItemsView's scroll to an item.
    func performOwn(_ call: HostActCall) -> Bool {
        guard [.goBack, .goForward, .reload, .evaluateJavaScript, .scrollTo].contains(call.act) else { return false }
        let element: MountedElement
        do {
            element = try tree().element(for: call)
        } catch {
            core.fail(call, error.reason, log: { AndroidRuntime.log.error($0) })
            return true
        }
        if call.act == .scrollTo {
            guard let items = (element.native as? AndroidElement)?.view as? AndroidItemsView else {
                core.fail(call, "scrollTo is an act of an ItemsView", log: { AndroidRuntime.log.error($0) })
                return true
            }
            items.scroll(
                to: call.arguments.value(1)?.string ?? "",
                alignment: call.arguments.value(2).flatMap(ScrollAlignment.init(memberValue:)) ?? .nearest,
                answering: call)
            return true
        }
        guard let web = (element.native as? AndroidElement)?.view as? AndroidWebView else {
            core.fail(call, "\(call.act.name) is an act of a web view", log: { AndroidRuntime.log.error($0) })
            return true
        }
        switch call.act {
        case .goBack: web.goBack()
        case .goForward: web.goForward()
        case .reload: web.reload()
        default:
            web.evaluate(call.arguments.value(1)?.string ?? "", ticket: waitForScript(call))
            return true
        }
        core.reply(call, [])
        return true
    }

    /// Keeps a script's `call` waiting for its answer, under the ticket this answers.
    private func waitForScript(_ call: HostActCall) -> Int64 {
        scripts.hold(call)
    }

    func performRegistered(_ call: HostActCall) -> Bool {
        AndroidInterop.acts.perform(
            call, in: tree(), core: core, view: { ($0.native as? AndroidElement)?.view }, log: { AndroidRuntime.log.error($0) })
    }

    func log(_ message: String) {
        AndroidRuntime.log.error(message)
    }
}
