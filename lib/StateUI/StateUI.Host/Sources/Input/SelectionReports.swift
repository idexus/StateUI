// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a field tells the tree of its selection: its user's alone, each once, and after the words where typing
/// moved it.
/// Design: docs/design/host/runtime.md#a-selection-told
@_spi(Host) public struct SelectionReports: Sendable {
    /// The words the tree last heard of or wrote.
    private var words = ""

    /// The selection the tree last heard of or wrote; nil before any.
    private var told: TextSelection?

    /// A field that has told nothing yet.
    public init() {}

    /// The tree wrote `selection` into a field holding `words`: it is told no more.
    public mutating func applied(_ selection: TextSelection, in words: String) {
        self.words = words
        told = InputWordsArithmetic.heldSelection(selection, in: words)
    }

    /// The tree wrote `words` into the field, its selection where the toolkit left it: the next the toolkit says
    /// is compared with nothing told. The words the field holds already - the user's own, written back - change
    /// nothing.
    public mutating func wordsWritten(_ words: String) {
        guard words != self.words else { return }
        self.words = words
        told = nil
    }

    /// The toolkit says the selection stands at `selection` in a field holding `words`. Answers the selection to
    /// tell, or nil: while the program writes or the user composes, where the words are not the ones told yet -
    /// typing, whose words' report tells the selection after them - and where it stands as told.
    public mutating func moved(
        to selection: TextSelection, in words: String, writing: Bool, composing: Bool
    ) -> TextSelection? {
        guard !writing, !composing, words == self.words else { return nil }
        return tell(selection, in: words)
    }

    /// The field told the tree its user's `words`, the selection standing at `selection` after them. Answers the
    /// selection to tell next, or nil where it stands as told - and while an input method is `composing` the words:
    /// a caret inside marked words is the method's, and the one after the words it commits is told then, once.
    public mutating func wordsTold(_ words: String, selection: TextSelection, composing: Bool) -> TextSelection? {
        self.words = words
        guard !composing else { return nil }
        return tell(selection, in: words)
    }

    private mutating func tell(_ selection: TextSelection, in words: String) -> TextSelection? {
        let held = InputWordsArithmetic.heldSelection(selection, in: words)
        guard held != told else { return nil }
        told = held
        return held
    }
}
