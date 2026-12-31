// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One question for the user in AppKit's own alert - its buttons, a choice's dangerous one marked, a prompt's field -
/// shown as a sheet on the window it is asked in, and answered once, whichever button the user presses.
/// Design: docs/design/platforms/appkit/runtime.md#questions-for-the-user
@MainActor
final class AppKitQuestion {
    /// The question as the host layer reads it.
    let question: HostQuestion

    /// The window it is asked in.
    weak var window: NSWindow?

    let alert = NSAlert()
    private let field = AppKitWordsField(string: "")
    private let bounding: AppKitPromptBound
    private var answer: ((HostQuestion.Given) -> Void)?

    /// Each button's caption and what pressing it answers, in the order AppKit shows them.
    private let buttons: [(caption: String, role: QuestionButton)]

    init(_ question: HostQuestion, in window: NSWindow) {
        self.question = question
        self.window = window
        bounding = AppKitPromptBound(question.maximumLength)
        buttons = question.buttons
        alert.messageText = question.title ?? ""
        alert.informativeText = question.message ?? ""
        for (caption, role) in buttons {
            alert.addButton(withTitle: caption)
            if case .action(let place) = role, place == question.destructive {
                alert.buttons.last?.hasDestructiveAction = true
            }
        }

        if question.kind == .prompt {
            field.stringValue = question.words
            field.placeholderString = question.placeholder
            field.traits = question.traits
            field.isAutomaticTextCompletionEnabled = question.traits.predicts
            field.frame = NSRect(x: 0, y: 0, width: 240, height: 24)
            field.delegate = bounding
            alert.accessoryView = field
        }
    }

    /// Shows the question as a sheet on its window where `presents`, else holds it unshown; `answer` hears the
    /// user's answer once.
    func ask(presenting presents: Bool, answer: @escaping (HostQuestion.Given) -> Void) {
        self.answer = answer
        guard presents, let window else { return }
        alert.beginSheetModal(for: window) { [weak self] response in self?.respond(response) }
        if question.kind == .prompt { alert.window.makeFirstResponder(field) }
    }

    /// The button at `response` was pressed: what it does, with the words a prompt holds, which the host layer cuts
    /// to its bound.
    private func respond(_ response: NSApplication.ModalResponse) {
        let index = response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
        guard buttons.indices.contains(index), let answer else { return }
        self.answer = nil
        // AppKit takes the sheet off its window once this returns: a question shown in answer would hang on it and go too.
        alert.window.orderOut(nil)
        answer(HostQuestion.Given(pressed: buttons[index].role, typing: question.kind == .prompt ? field.stringValue : nil))
    }

    /// The question as it shows: its title, its message, its buttons' captions and a prompt's words.
    var shownForTesting: (title: String, message: String, buttons: [String], field: String?) {
        (alert.messageText, alert.informativeText, buttons.map(\.caption),
         question.kind == .prompt ? field.stringValue : nil)
    }

    /// Presses the button doing `button`, `typing` put in a prompt's field first, as the user does.
    func pressForTesting(_ button: QuestionButton, typing: String?) -> Bool {
        guard let index = buttons.firstIndex(where: { $0.role == button }) else { return false }
        if let typing { field.stringValue = typing }
        let response = NSApplication.ModalResponse(
            rawValue: NSApplication.ModalResponse.alertFirstButtonReturn.rawValue + index)
        if let parent = alert.window.sheetParent {
            parent.endSheet(alert.window, returnCode: response)
        } else {
            respond(response)
        }
        return true
    }
}

/// A prompt's field holding no more than its bound as the user types - in characters as the user sees them, by the
/// host layer's rule (`InputWordsArithmetic.held`) - as the words it answers with are.
/// Design: docs/design/platforms/appkit/runtime.md#questions-for-the-user
@MainActor
private final class AppKitPromptBound: NSObject, NSTextFieldDelegate {
    /// How many characters the field holds; nil for no bound.
    let bound: Int?

    init(_ bound: Int?) {
        self.bound = bound
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        let editor = field.currentEditor() as? NSTextView
        guard let held = InputWordsArithmetic.held(
            field.stringValue, in: nil, toBound: bound, composing: editor?.hasMarkedText() == true)
        else { return }
        field.stringValue = held
        editor?.string = held
        editor?.selectedRange = NSRange(location: held.utf16.count, length: 0)
    }
}

#endif
