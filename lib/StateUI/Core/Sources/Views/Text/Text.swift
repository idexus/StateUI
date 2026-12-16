// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// `Text`'s own properties, shared by the control and its `Style<Text>`.
public protocol TextProperties: PropertyContainer {}

extension TextProperties {
    /// How many lines a wrapping text shows before it is cut; a `lineBreak`
    /// that keeps one line keeps it whatever this says. A count of -1 means
    /// no limit, which is the default.
    public func maximumLines(_ value: Int) -> Modified {
        setValue(TextContract.maximumLines, value)
    }

    /// Where the lines sit down the text's own height: at its top, center or bottom. The width keeps where its
    /// lines sit.
    public func textAlignment(vertical: VerticalTextAlignment) -> Modified {
        setValue(TextContract.verticalTextAlignment, vertical)
    }

    /// Whether the user can select the words and copy them - an address, a
    /// code, an error to report. Off unless said. It takes no state: the
    /// platform makes the text anew to change it.
    ///
    ///     Text(address).isSelectable(true)
    public func isSelectable(_ value: Bool) -> Modified {
        setValue(TextContract.isSelectable, value)
    }
}

extension TextProperties where Self: TextAlignmentElement {
    /// Where the lines sit across and down the text's own box: each axis as its own form sets it.
    ///
    ///     Text("Draft").textAlignment(horizontal: .start, vertical: .center)
    public func textAlignment(horizontal: TextAlignment, vertical: VerticalTextAlignment) -> Modified {
        writing {
            $0.setValue(TextAlignmentElementContract.horizontalTextAlignment, horizontal)
                .setValue(TextContract.verticalTextAlignment, vertical)
        }
    }
}

/// A read-only piece of text.
///
///     Text("Total")
///         .font(.size(20).weight(.bold))
///         .textAlignment(horizontal: .center)
public struct Text: ElementView, TextualElement, FontElement, TextAlignmentElement,
    PaddingElement, LineHeightElement, LetterSpacingElement, TextDecorationsElement, TextProperties, LineBreakElement {
    /// The node this control describes.
    public var node: Node

    /// Text with no words of its own, made by a host or a conformance case; an application gives a text its words or
    /// its runs.
    @_spi(Host) public init() {
        node = Node(contract: TextContract.self)
    }

    /// Text made of runs, each with a look of its own.
    ///
    ///     Text {
    ///         TextSpan("let ").textColor(.purple)
    ///         TextSpan("counter").textColor(.steelBlue)
    ///         TextSpan(" = 0")
    ///     }
    ///
    /// The one way to color part of the words: text in two colors is two runs. A list of runs goes in whole, each
    /// matched by where it sits, since two tokens may read the same:
    ///
    ///     let tokens = [(text: "let ", color: Color.purple), (text: "counter", color: Color.steelBlue)]
    ///     Text { tokens.map { TextSpan($0.text).textColor($0.color) } }
    public init(@TextSpanBuilder _ spans: () -> [TextSpan]) {
        node = Node(contract: TextContract.self, children: [Node(contract: TextSpansContract.self,
            children: spans().map { $0.node })])
    }

    /// Words showing `text`.
    public init(_ text: String) {
        node = Node(contract: TextContract.self)
        node.write(TextElementContract.text, text)
    }

    /// Words carried from a state, written by the host as it
    /// changes, at no render - only the label measured again.
    ///
    ///     @State private var caption = ""
    ///
    ///     Text($caption)
    ///
    /// - Parameter state: the state the words are read from.
    public init(_ state: Binding<String>) {
        self = Text().text(state)
    }
}

/// One run of text inside a Text, with its own color, size and weight.
///
///     TextSpan("Sold out")
///         .textColor(.firebrick)
///         .font(.weight(.bold))
///
/// Not a view: a run has text and font properties and nothing else, and it
/// goes only in a Text's `spans`.
public struct TextSpan: ModifiableElement, TextualElement, FontElement, LetterSpacingElement, TextDecorationsElement {
    /// The node this run describes.
    public var node: Node

    /// A run showing `text`.
    public init(_ text: String) {
        node = Node(contract: TextSpanContract.self)
        node.write(TextElementContract.text, text)
    }

    /// A run showing the words of a state, read as the run is shown: a write
    /// changes this run's words and builds no view again.
    ///
    ///     @State private var status = "Saved"
    ///
    ///     Text {
    ///         TextSpan("Status: ")
    ///         TextSpan($status).font(.weight(.semibold))
    ///     }
    ///
    /// - Parameter state: the state the words are read from.
    public init(_ state: Binding<String>) {
        node = Node(contract: TextSpanContract.self)
        node.readsWhenDescribed(writing: TextElementContract.text.token) {
            $0.write(TextElementContract.text, state.wrappedValue)
        }
    }

    /// What is drawn behind this run - a highlight over part of a line; a blur
    /// or glass behind a run shows its color.
    public func background(_ value: Material) -> Modified {
        setValue(BackgroundElementContract.background, value)
    }

    /// What is drawn behind this run, in one color.
    public func background(_ value: Color) -> Modified {
        background(.color(value))
    }
}

extension Text {
    /// `maximumLines` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func maximumLines(_ state: Binding<Int>) -> Modified {
        twin(TextContract.maximumLines, by: state)
    }

    /// `textAlignment(vertical:)` from a state, `$x`: the host sets each new value as it stands, and no view is
    /// rebuilt for it.
    public func textAlignment(vertical: Binding<VerticalTextAlignment>) -> Modified {
        twin(TextContract.verticalTextAlignment, by: vertical)
    }

    /// Both axes, the width from a state.
    public func textAlignment(horizontal: Binding<TextAlignment>, vertical: VerticalTextAlignment) -> Modified {
        writing {
            $0.twin(TextAlignmentElementContract.horizontalTextAlignment, by: horizontal)
                .setValue(TextContract.verticalTextAlignment, vertical)
        }
    }

    /// Both axes, the height from a state.
    public func textAlignment(horizontal: TextAlignment, vertical: Binding<VerticalTextAlignment>) -> Modified {
        writing {
            $0.setValue(TextAlignmentElementContract.horizontalTextAlignment, horizontal)
                .twin(TextContract.verticalTextAlignment, by: vertical)
        }
    }

    /// Both axes, each from a state.
    public func textAlignment(
        horizontal: Binding<TextAlignment>, vertical: Binding<VerticalTextAlignment>
    ) -> Modified {
        writing {
            $0.twin(TextAlignmentElementContract.horizontalTextAlignment, by: horizontal)
                .twin(TextContract.verticalTextAlignment, by: vertical)
        }
    }
}
