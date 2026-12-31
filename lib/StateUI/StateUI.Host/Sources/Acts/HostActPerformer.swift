// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Performs the acts the application calls on the host, and answers each - a reply with its values, or a failure
/// with the reason - so a caller never waits on an act nobody performs: the same on every host, the toolkit's part
/// its own (`ActToolkit`, `FileToolkit`). A question for the user and a file dialog answer when the user does, one
/// showing at a time; an act of the application's own is its registered performer's.
///
/// THE FOCUS IS THE PLATFORM'S: `focus` answers whether the view took it - false is an answer, not a failure: a
/// view disabled, off screen or with nothing to type into refuses it.
/// Design: docs/design/host/runtime.md#acts
@_spi(Host) @MainActor public final class HostActPerformer {
    private let toolkit: any ActToolkit
    private var chosenFiles: Set<ChosenFile> = []
    private var writingFiles: Set<String> = []
    private let files: (any FileToolkit)?
    private let network: (any NetworkToolkit)?
    private let answers: any ActAnswering
    private let tree: () -> MountedTree?

    /// What the user is asked, one showing at a time; each answers under its ticket.
    private let questions = QuestionQueue<(call: HostActCall, asked: Asked, window: AskedWindow?)>()

    /// What stops each call still under way, by the id its answer goes under: a request.
    private var stops: [Int: () -> Void] = [:]

    /// The question showing - one at a time - and how many times it was shown: an answer counts from its latest
    /// showing.
    private var showing: (ticket: Int64, count: Int)?

    /// The window the question showing asks in, which takes it away when it goes.
    private weak var askedIn: MountedElement?

    /// What the user is asked: a question, or a dialog for files.
    private enum Asked {
        case question(HostQuestion)
        case files(HostFileDialog)
        case share(HostShare)
    }

    /// A performer for the acts called on the host whose toolkit `toolkit` is - `files` its toolkit for files and
    /// `network` for requests, where it has them - its answers through `answers`, the elements its acts are on found in `tree`. A
    /// caller an answer resumes runs in a job of its own, which asks for its turn.
    public init(
        toolkit: any ActToolkit, files: (any FileToolkit)? = nil, network: (any NetworkToolkit)? = nil,
        answers: any ActAnswering = CoreLink(), tree: @escaping () -> MountedTree?
    ) {
        self.toolkit = toolkit
        self.files = files
        self.network = network
        self.answers = answers
        self.tree = tree
    }

    /// Puts the keyboard on `element`, as the focus act does, answering no one: the host hands it on.
    public func focus(_ element: MountedElement) {
        _ = toolkit.focus(element)
    }

    /// Performs one act, and answers it.
    public func perform(_ call: HostActCall) {
        switch call.act {
        case .currentTime:
            reply(call, HostActs.currentTime(toolkit.localDateTime()))
        case .utcOffset:
            guard let (zone, day) = HostActs.utcOffsetQuestion(call) else { return fail(call, "the act names no day it asks of") }
            if let day, !CalendarArithmetic.exists(day) { return fail(call, HostActs.noDay(day).reason) }
            // An empty name is no zone, never the device's own.
            if zone?.isEmpty == true { return fail(call, HostActs.unknownZone(zone).reason) }
            guard let minutes = toolkit.utcOffset(of: zone, on: day) else {
                return fail(call, HostActs.unknownZone(zone).reason)
            }
            reply(call, HostActs.utcOffset(minutes: minutes))
        case .alert, .confirm, .chooseAction, .prompt:
            guard let question = HostQuestion(call) else { return fail(call, "the act asks nothing") }
            ask(call, .question(question), in: AskedWindow(call))
        case .share:
            guard let shared = HostShare(call) else { return fail(call, "the act offers nothing to share") }
            ask(call, .share(shared), in: AskedWindow(call))
        case .openFiles, .saveFile, .readFile, .replaceFile, .launchFile, .launchAddress:
            guard let files else { return fail(call, notPerformed(call)) }
            perform(call, files: files)
        case .sendRequest:
            send(call)
        case .cancelCall:
            stop(call)
        case .announce:
            toolkit.announce(call.arguments.first?.string ?? "")
            reply(call, [])
        case .writeClipboard:
            toolkit.writeClipboard(call.arguments.first?.string ?? "") { [weak self] result in
                self?.deliver(call, result.map { [] })
            }
        case .readClipboard:
            toolkit.readClipboard { [weak self] read in
                switch read {
                case .success(let words): self?.reply(call, [words.map { .string($0) } ?? .nothing])
                case .failure(let failure): self?.fail(call, failure.reason)
                }
            }
        case .useTheme:
            let theme = call.arguments.first.flatMap(Theme.init(memberValue:))
            toolkit.useTheme(theme)
            CoreLink().holdTheme(theme)
            reply(call, [])
        case .useAccentColor:
            let accent = call.arguments.first.flatMap(Color.init(memberValue:))
            CoreLink().holdAccentColor(toolkit.useAccentColor(accent) ? accent : nil)
            reply(call, [])
        case .hideOnScreenKeyboard:
            switch window(asked: AskedWindow(call)) {
            case .some(let window): reply(call, [.bool(toolkit.hideOnScreenKeyboard(in: window))])
            case .none: reply(call, [.bool(false)])
            }
        case .focus, .unfocus:
            aim(call)
        case .presentationSample:
            sample(call)
        case .handlerFailed:
            toolkit.log("a handler failed: \(call.arguments.first?.string ?? "")")
            reply(call, [])
        default:
            if [.persistValue, .persistSceneValue].contains(call.act), toolkit.keep(call) { return reply(call, []) }
            guard !toolkit.performOwn(call), !toolkit.performRegistered(call) else { return }
            fail(call, notPerformed(call))
        }
    }

    /// Why `call` fails on a host that does not perform its act.
    private func notPerformed(_ call: HostActCall) -> String {
        "the \(toolkit.host) host does not perform the act '\(call.act.name)'"
    }

    // MARK: - Questions for the user

    /// Asks the user in `window`; the answer comes back when they give it.
    private func ask(_ call: HostActCall, _ asked: Asked, in window: AskedWindow?) {
        let (ticket, showsNow) = questions.ask((call, asked, window))
        if showsNow { show(ticket, call: call, asked: asked, in: window) }
    }

    /// The window `asked` names, as its toolkit takes it: `.some(nil)` for the window the user is in, nil where the
    /// window it names is not open.
    /// Design: docs/design/core/acts.md#a-windows-acts
    private func window(asked: AskedWindow?) -> MountedElement?? {
        guard let asked, !asked.isTheUsers else { return .some(nil) }
        guard let element = asked.element(in: tree()?.root) else { return nil }
        return .some(element)
    }

    /// Puts a question, a file dialog or a share sheet to the user over the window it names - answered as the user dismissing it
    /// does where that window closed while it waited; with no window to ask in by its turn it fails, and the next
    /// takes its turn.
    /// Design: docs/design/host/runtime.md#questions-for-the-user
    private func show(_ ticket: Int64, call: HostActCall, asked: Asked, in named: AskedWindow?) {
        guard case .some(let over) = window(asked: named) else {
            dismiss(ticket, asked, of: call)
            return showFirst()
        }
        let count = (showing?.ticket == ticket ? showing?.count ?? 0 : 0) + 1
        showing = (ticket, count)
        let window = switch asked {
        case .question(let question):
            toolkit.show(question, over: over) { [weak self] given in
                guard let self, showing?.ticket == ticket, showing?.count == count else { return }
                answer(ticket, given.map(question.answer))
            }
        case .files(let dialog):
            files?.show(dialog, over: over) { [weak self] chosen in
                guard let self, showing?.ticket == ticket, showing?.count == count else { return }
                if case .success(let granted) = chosen { chosenFiles.formUnion(granted) }
                answer(ticket, chosen.map(dialog.answer))
            }
        case .share(let shared):
            toolkit.share(shared, over: over) { [weak self] done in self?.answer(ticket, done.map { [$0.memberValue] }) }
        }
        if let window {
            if showing?.ticket == ticket { askedIn = window }
            return
        }
        forget(ticket)
        fail(call, "there is no window to ask the user in")
        if questions.answered(ticket)?.next != nil { showFirst() }
    }

    /// Shows what is now first in line.
    private func showFirst() {
        guard let (ticket, first) = questions.first else { return }
        show(ticket, call: first.call, asked: first.asked, in: first.window)
    }

    /// Asks again the question showing, whose dialog went with the window it stood over - an activity made again:
    /// its answer comes from the dialog shown now. A file dialog stands in the platform's own window, which answers
    /// the next, and is not asked again.
    public func askAgain() {
        guard let (ticket, first) = questions.first, case .question = first.asked else { return }
        show(ticket, call: first.call, asked: first.asked, in: first.window)
    }

    /// Answers every question waiting - the one showing and those behind it - as the user dismissing it does: the
    /// window they were asked in went for good. A file dialog answers that nothing was chosen; an answer its dialog
    /// gives later counts for nothing.
    public func dismissAll() {
        while let (ticket, first) = questions.first {
            dismiss(ticket, first.asked, of: first.call)
        }
    }

    /// The windows open now are `open`: what shows over a window gone - a question, a file dialog - is answered as
    /// the user dismissing it does, as nobody is left to answer it, and the next asks over the window the user is in
    /// now; an answer its dialog gives later counts for nothing.
    /// Design: docs/design/host/runtime.md#questions-for-the-user
    public func windowsOpen(_ open: [MountedElement]) {
        guard let showing, let (ticket, first) = questions.first, ticket == showing.ticket,
              !open.contains(where: { $0 === askedIn })
        else { return }
        dismiss(ticket, first.asked, of: first.call)
        showFirst()
    }

    /// Answers what was asked under `ticket` as the user dismissing it does.
    private func dismiss(_ ticket: Int64, _ asked: Asked, of call: HostActCall) {
        forget(ticket)
        _ = questions.answered(ticket)
        switch asked {
        case .question(let question): deliver(call, .success(question.answer(.dismissed)))
        case .files(let dialog): deliver(call, .success(dialog.answer([])))
        case .share: deliver(call, .success([ShareResult.unconfirmed.memberValue]))
        }
    }

    /// What was shown under `ticket` is shown no more.
    private func forget(_ ticket: Int64) {
        guard showing?.ticket == ticket else { return }
        showing = nil
        askedIn = nil
    }

    /// What was asked under `ticket` was answered: its caller hears the answer, and the next shows.
    private func answer(_ ticket: Int64, _ answer: Result<[MemberValue], ActFailure>) {
        forget(ticket)
        guard let (asked, next) = questions.answered(ticket) else { return }
        deliver(asked.call, answer)
        if next != nil { showFirst() }
    }

    /// Hands `call`'s caller its answer; the caller resumes in a job of its own, which asks for its turn.
    private func deliver(_ call: HostActCall, _ answer: Result<[MemberValue], ActFailure>) {
        switch answer {
        case .success(let values): reply(call, values)
        case .failure(let failure): fail(call, failure.reason)
        }
    }

    // MARK: - Files and launches

    /// A file dialog waits its turn among the questions; a file is read, and a file or an address launched, at once.
    /// Design: docs/design/host/runtime.md#files
    private func perform(_ call: HostActCall, files: any FileToolkit) {
        if let dialog = HostFileDialog(call) { return ask(call, .files(dialog), in: AskedWindow(call)) }
        let file = call.arguments.value(0).flatMap(ChosenFile.init(memberValue:))
        let launched: (Bool) -> Void = { [weak self] took in self?.deliver(call, .success([.bool(took)])) }
        switch call.act {
        case .replaceFile:
            guard let file, chosenFiles.contains(file) else {
                return reply(call, [DocumentWriteError.accessLost.memberValue])
            }
            guard let contents = call.arguments.value(1)?.bytes else {
                return reply(call, [DocumentWriteError.failed.memberValue])
            }
            guard writingFiles.insert(file.address).inserted else {
                return reply(call, [DocumentWriteError.conflict.memberValue])
            }
            files.replace(file, contents: contents) { [weak self] error in
                guard let self, writingFiles.remove(file.address) != nil else { return }
                deliver(call, .success([error.memberValue]))
            }
        case .readFile:
            guard let file else { return fail(call, "the act names no file") }
            let maximum = call.arguments.value(1)?.number.map {
                Int(memberValue: .number(min(max($0, 0), 0x1p52))) ?? 0
            }
            files.read(file, atMost: maximum) { [weak self] read in self?.deliver(call, read.map { [$0.memberValue] }) }
        case .launchFile:
            guard let file else { return fail(call, "the act names no file") }
            files.launch(file, answered: launched)
        default:
            let address = call.arguments.value(0)?.string ?? ""
            // An address naming no scheme opens nothing, wherever it was chosen; the toolkit is never asked.
            guard HostAddress.namesItsScheme(address) else { return reply(call, [.bool(false)]) }
            files.launch(address: address, answered: launched)
        }
    }

    /// Opens the address of a link the user chose, as a launched one opens - in the application the system gives
    /// it - with no caller to answer; nothing where the host launches nothing.
    /// Design: docs/design/host/runtime.md#a-link-chosen
    public func open(link address: String) {
        guard HostAddress.namesItsScheme(address) else { return }
        files?.launch(address: address) { _ in }
    }

    // MARK: - Requests

    /// Sends the request the act names through the toolkit for requests; an address with no scheme only where the
    /// platform reads it against a page.
    /// Design: docs/design/core/acts.md#requests
    private func send(_ call: HostActCall) {
        guard let network else { return fail(call, notPerformed(call)) }
        guard let request = HostRequest(call) else { return fail(call, "the act names no address") }
        guard request.namesItsScheme || network.readsRelativeAddresses else {
            return fail(call, "the address '\(request.address)' names no scheme, and no page stands to read it against")
        }
        var finished = false
        let stop = network.send(request) { [weak self] answered in
            finished = true
            if let id = call.completion { self?.stops[id] = nil }
            self?.deliver(call, answered.map(\.answer))
        }
        if let id = call.completion, !finished { stops[id] = stop }
    }

    // MARK: - A call stopped

    /// Stops the call the act names, its caller's run having ended: a request is stopped, a question still waiting
    /// its turn leaves the queue unasked. A question showing stays for the user, its answer reaching no one.
    /// Design: docs/design/core/acts.md#a-call-ends-with-its-run
    private func stop(_ call: HostActCall) {
        guard let id = call.arguments.value(0).flatMap(Int.init(memberValue:)) else { return }
        stops.removeValue(forKey: id)?()
        if let ticket = questions.ticket(where: { $0.call.completion == id }), ticket != showing?.ticket {
            _ = questions.answered(ticket)
        }
    }

    // MARK: - The focus

    /// Puts the focus on the view the act names, or takes it off (`MountedTree.element(for:)`).
    private func aim(_ call: HostActCall) {
        guard let tree = tree() else { return fail(call, "no tree is shown") }
        let element: MountedElement
        do {
            element = try tree.element(for: call)
        } catch {
            return fail(call, error.reason)
        }
        if call.act == .unfocus {
            guard toolkit.unfocus(element) else { return fail(call, "\(element.id) has no view") }
            return reply(call, [])
        }
        guard let took = toolkit.focus(element) else { return fail(call, "\(element.id) has no view") }
        reply(call, [.bool(took)])
    }

    /// Answers how the act's view stands now; one that stands nowhere yet, or is the application's no more, fails.
    /// Design: docs/design/core/acts.md#where-a-view-stands-asked
    private func sample(_ call: HostActCall) {
        guard let tree = tree() else { return fail(call, "no tree is shown") }
        do {
            let element = try tree.element(for: call)
            guard let sample = element.presentationSample else {
                return fail(call, "\(element.id) stands nowhere on a page yet")
            }
            reply(call, [sample.memberValue])
        } catch {
            fail(call, error.reason)
        }
    }

    private func reply(_ call: HostActCall, _ values: [MemberValue]) {
        answers.reply(call, values)
    }

    private func fail(_ call: HostActCall, _ reason: String) {
        answers.fail(call, reason, log: { [toolkit] in toolkit.log($0) })
    }
}
