import StateUI

/// Runs of text inside one Text, each with a look of its own.
struct TextSpanSample: SampleContent, ExampleContent {
    // listing: TextSpanSample
    @State private var highlighted = 1

    /// The words of the pin line's second run, which the run reads itself.
    @State private var second = "📌"

    /// Whether the pin line shows its second run.
    @State private var showsSecond = true

    /// The line one word of which is colored - the word the button moves.
    private let words = ["A", "Text", "has", "one", "TextColor"]
    // listing: end

    static let id = "textSpan"
    static let title = "TextSpan"
    static let summary = "Text in more than one color: a Text's runs, each with a look of its own."

    // listing: TextSpanSample keep
    var body: some View {
        VStack {
            // `highlighted` is read here, so moving the highlight builds this
            // closure.
            DebugInfoLabel()

            // Three colors in one line, which is what runs are FOR: a label
            // has one `textColor`, so this is the only way.
            Text()
                .spans {
                    TextSpan("let ").textColor(Palette.brand)
                    TextSpan("counter").textColor(Palette.accent)
                    TextSpan(" = 0")
                }
                .fontSize(17)
                .fontFamily("Menlo")

            Text()
                .spans {
                    TextSpan("Sold ")
                        .fontSize(17)
                        .textColor(Palette.text)

                    TextSpan("out")
                        .fontSize(17)
                        .fontWeight(.bold)
                        .textColor(Palette.onAccent)
                        .background(Palette.accent)
                }

            Text()
                .spans {
                    words.enumerated().map { index, word in
                        TextSpan(word + " ")
                            .fontSize(17)
                            .textColor(index == highlighted ? Palette.accent : Palette.text)
                            .fontWeight(index == highlighted ? .bold : .regular)
                    }
                }

            Button("Move the highlight")
                .onClicked { highlighted = (highlighted + 1) % words.count }

            // Two runs of the same words, each its own look. The second
            // reads its words from `second` itself, so changing them builds
            // nothing here; `showsSecond` is read here, so the switch does.
            Text()
                .spans {
                    TextSpan("📌").textColor(Palette.brand)
                    if showsSecond {
                        TextSpan($second)
                            .fontWeight(.bold)
                            .textColor(Palette.accent)
                    }
                    TextSpan(" pinned")
                }
                .fontSize(17)

            Button("Change the second run")
                .onClicked { second = second == "📌" ? "e\u{301}📌" : "📌" }

            Toggle("The second run", isOn: $showsSecond).kind(.switch)
                .accessibilityIdentifier("textSpan.second")

            // A run takes what its label wears unless it says otherwise:
            // no decorations and no letter spacing, said, stand against the
            // label's underline and spacing.
            Text("")
                .textDecorations(.underline)
                .letterSpacing(3)
                .spans {
                    TextSpan("spaced and underlined, ")
                    TextSpan("then plain")
                        .textDecorations([])
                        .letterSpacing(0)
                }

            // `text` and `spans` are MUTUALLY EXCLUSIVE: a label
            // given both shows the runs.
            Text("this text never appears")
                .spans {
                    TextSpan("the runs win")
                        .fontSize(17)
                        .textColor(Palette.text)
                }

        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Two colors in one line is what runs are for: a label has one `textColor`, "
                + "so text in two colors is two runs. A run carries font and text properties "
                + "of its own - size, family, weight, a background behind those words alone. "
                + "It is not a view, so it has no margin, width or height.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("A list is the usual way, one run per token - which is how the code block "
                + "under every example here is drawn. Moving the highlight sends the two runs "
                + "that changed and nothing else; the host keeps the rest of the line, the "
                + "same way it keeps a list of rows.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("The pin line's second run reads its words from a state: Change writes them - a letter "
                + "with a combining mark, then an emoji - and nothing is built again: the count stays. The "
                + "switch takes the run away, and the runs around it keep their looks.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("A run takes its label's underline and spacing unless it says its own: "
                + "`.textDecorations([])` and `.letterSpacing(0)` are said, and stand against the "
                + "label's, where a run saying nothing wears them.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("`text` and `spans` are MUTUALLY EXCLUSIVE: the last label is given "
                + "both, and it shows only the runs.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("The type is `TextSpan`, not `Span`: Swift's own standard library has "
                + "a `Span` in scope in every file, and it wins - `Span(\"…\")` does not "
                + "compile.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
