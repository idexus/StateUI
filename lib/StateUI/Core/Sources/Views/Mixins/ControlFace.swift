// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a control hands its own content: its words, ready to stand there.
///
///     Button("My account", action: openAccount) { face in
///         HStack {
///             face.text
///             Spacer()
///             Image(.forward)
///         }
///     }
///
/// The control is `Owner` - a `Button`, a `Link`, a `Toggle` - and the face is made by it alone. A content that
/// shows none of it takes it unnamed: `{ _ in … }`.
@MainActor
public struct ControlFace<Owner: ControlContentElement> {
    /// The control's words as a text to place and look as any other: the words it was given, or a state's, which
    /// the text follows as the control does, with no content made again. The control keeps its name to assistive
    /// technology by the same words.
    public let text: Text

    init(words: GivenWords) {
        text = words.text
    }
}

/// A control's words as they were given: written, or carried from a state.
enum GivenWords {
    case written(String)
    case carried(Binding<String>)

    /// The text showing them.
    @MainActor var text: Text {
        switch self {
        case .written(let words): Text(words)
        case .carried(let state): Text(state)
        }
    }
}
