// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A field telling the tree its selection as its user moves it, and taking the tree's as the program's.
/// Design: docs/design/platforms/appkit/registrations.md#a-fields-selection
@MainActor
protocol AppKitSelectionTelling: AnyObject {
    /// What of the selection the tree hears.
    var selectionReports: SelectionReports { get set }

    var onSelectionChanged: ((TextSelection) -> Void)? { get set }

    /// The text the user edits now; nil where nobody edits the field.
    var editedText: NSText? { get }
}

extension AppKitSelectionTelling {
    /// The text's selection in the characters a reader counts.
    private func selection(of text: NSText) -> TextSelection {
        let range = text.selectedRange
        let characters = InputWordsArithmetic.characterSelection(
            utf16Start: range.location, length: range.length, in: text.string)
        return TextSelection(start: characters.start, count: characters.length)
    }

    /// The text says its selection moved - by its user's hand, by typing or by the program.
    func selectionMoved() {
        guard let text = editedText,
              let moved = selectionReports.moved(
                  to: selection(of: text), in: text.string, writing: ProgramWrite.isWriting,
                  composing: (text as? NSTextView)?.hasMarkedText() == true)
        else { return }
        onSelectionChanged?(moved)
    }

    /// The field told the tree its user's `words`: the selection standing after them follows.
    func selectionAfter(_ words: String) {
        guard let text = editedText, let moved = selectionReports.wordsTold(
            words, selection: selection(of: text), composing: (text as? NSTextView)?.hasMarkedText() == true)
        else { return }
        onSelectionChanged?(moved)
    }

    /// Puts the tree's selection in the text the user edits, as the program's.
    func write(_ selection: TextSelection) {
        guard let text = editedText else { return }
        let units = InputWordsArithmetic.utf16Selection(start: selection.start, length: selection.count, in: text.string)
        ProgramWrite.perform { text.selectedRange = NSRange(location: units.start, length: units.length) }
        selectionReports.applied(selection, in: text.string)
    }
}
#endif
