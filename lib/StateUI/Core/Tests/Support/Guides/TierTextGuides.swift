// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what words share: their font, their color, their lines and their language.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let tierTextGuides: [Guide] = [
        (FontElementContract.self, #"""
            ## Say what the words are

            Start with a role. Each platform gives it its own size and weight, and the words grow with the user's text size:

            ```swift
            VStack {
                Text("Inbox").font(.title)
                Text("Today").font(.subtitle)
                Text("3 unread").font(.headline)
                Text("The words of a message, as the platform sets running text.")
                Text("Sent from the Mac").font(.caption)
            }
            .spacing(4)
            ```

            | Role | For |
            | --- | --- |
            | `.display` | the largest words on a screen: a figure, a hero's line |
            | `.title` | a page's title |
            | `.subtitle` | a section's title under it |
            | `.headline` | words that stand out in the body: its size, heavier |
            | `.body` | running text, and what words are when nothing is said |
            | `.caption` | a note under other words, the smallest |

            ## The parts of a font

            A `Font` is one value made of the parts you say. A part that is not said is left as it was, so parts add up:

            ```swift
            VStack {
                Text("A quieter title").font(.title.weight(.regular))
                Text("let total = 3").font(.monospaced.size(13))
                Text("59 s left").font(.attributes(.monospacedDigits))
                Text("Welcome").font(.family("Georgia").size(20).attributes(.italic))
            }
            .spacing(4)
            ```

            | Part | Written | Is |
            | --- | --- | --- |
            | role | `.title`, or `.role(_:)` with a `TextRole` | the step of the platform's type ramp |
            | family | `.system`, `.monospaced`, `.family("Georgia")` | the platform's own font, its font of letters one width, or one by its name |
            | size | `.size(13)` | how tall, in points; stands over the role's |
            | weight | `.weight(.semibold)` | `.regular`, `.medium`, `.semibold` or `.bold`; stands over the role's |
            | attributes | `.attributes(.italic)` | `.italic`, `.monospacedDigits` - a countdown keeps its width - both, or `.none` |

            Keep a font the application uses in more than one place as a value of its own:

            ```swift
            enum Fonts {
                static let heading = Font.title.weight(.semibold)
                static let code = Font.monospaced.size(13)
            }

            @State var opened = 0

            VStack {
                Text("Inbox").font(Fonts.heading)
                Button("Open") { opened += 1 }.font(Fonts.heading)
                TextField("let total = 3").font(Fonts.code)
            }
            ```

            ## What stands over what

            Each part is decided by itself: a style's, then the element's own, then that of the [control
            state](../../interface/styles-and-drawing.md#control-states) it is in. In a text, a run's part stands over the
            text's. `.system` gives the platform's font back under a style or a text that names another:

            ```swift
            Text {
                TextSpan("Total: ")
                TextSpan("42").font(.system)
            }
            .font(.family("Georgia"))
            ```

            ## A part from a state

            A part that follows a state is named by its label, beside the parts said by value. A size animates to each new
            value; a weight, a role and the attributes change at once:

            ```swift
            @State var size = 14.0
            @State var weight = FontWeight.regular

            VStack {
                Text("Preview")
                    .font(.title)
                    .font(size: $size)
                    .font(weight: $weight)
                Slider($size).minimum(10).maximum(40)
                Button("Bold") { weight = .bold }
            }
            .spacing(12)
            ```

            `.font(size:)` takes a state alone: a size you know is `.font(.size(13))`. No state holds a whole font ([a bundle of
            members](../../concepts/state-and-reactivity.md#a-bundle-of-members)), and a run, a style and a control state take a
            font by value.

            ## The user's text size

            Every size follows the user's setting, one written by `.size` too. Keep that. Where words must not grow - a badge, a
            letter drawn as a picture - say `.isFontAutoScalingEnabled(false)`. A row of a fixed `.height` cuts words that grew:
            give it a `.minimumHeight` instead.

            ## Where platforms differ

            - A Mac has no text size of the user's to follow.
            - A family is found by its name among the fonts the platform holds; one it does not hold is drawn in the platform's
              own. `.system` and `.monospaced` are there on every platform. StateUI loads no font files itself.
            - An iPhone's and an iPad's date and time fields keep the platform's own font.
            - A page's bar keeps the platform's font for its items, but on the Web.
            """#),

        (TextColorElementContract.self, #"""
            ## The color of words

            Unsaid, words wear the platform's own color, which is readable in the light theme and in the dark one. A color of
            yours has to be readable in both, so say a pair, or one of the colors that follow the theme:

            ```swift
            @State var overdue = true

            VStack {
                Text("Report").textColor(.text)
                Text("Edited yesterday").textColor(.text.opacity(0.6))
                Text("Due today")
                    .textColor(overdue ? Color(light: .firebrick, dark: .tomato) : .text)
                Button("Done") { overdue = false }.textColor(.accent)
            }
            .spacing(4)
            ```

            `.text` is what the platform writes in, `.accent` the accent in force. `.textColor(.black)` is the likely mistake:
            on a dark page nothing is seen.

            From a state, `.textColor($color)`, the color animates to each new value. A platform's icon beside the words takes
            their color; a picture of yours keeps its own. On a button the color stands in place of the one its
            [role](../../interface/keyboard.md#a-buttons-role) gives.

            ## Where platforms differ

            - An iPhone's and an iPad's date and time fields keep the platform's own color.
            - A page's bar keeps the platform's color for its items, but on the Web.
            """#),

        (TextAlignmentElementContract.self, #"""
            ## Inside its own room

            `.textAlignment(horizontal:)` places the words within the element: `.start`, `.center` or `.end`, which follow the
            writing direction. `.alignment(horizontal:)` places the whole element within its layout:

            ```swift
            @State var amount = "120"

            VStack {
                Text("Two short lines\nin the middle").textAlignment(horizontal: .center)
                TextField($amount).textAlignment(horizontal: .end)
                Text("At the end of the column").alignment(horizontal: .end)
            }
            .width(240)
            .spacing(8)
            ```

            It shows where the element is wider than its words, as in a column. In a row a text is only as wide as its words, so
            nothing moves: give it a `.width`, or use a [Grid](../Grid.md) with a `.fill` column.

            A [Text](../Text.md) places its lines down its height too, `.textAlignment(vertical: .center)`, or both at once.
            Either may come from a state, `.textAlignment(horizontal: $side)`.

            ## Where platforms differ

            - GNOME's and a browser's picker keep their words where the platform puts them.
            - In Windows' search field the typed words move and the placeholder stays at the start.
            """#),

        (LineHeightElementContract.self, #"""
            ## Room between lines

            The number is a multiple of the font's own line, not points: `1.4` suits a page of reading, and `.lineHeight(20)`
            sets each line twenty lines apart. Unsaid, the font's own height stands.

            ```swift
            @State var height = 1.4

            VStack {
                Text("A paragraph long enough to wrap onto several lines, easier to read with a little room between them.")
                    .lineHeight($height)
                    .width(240)
                Slider($height).minimum(1).maximum(2)
            }
            .spacing(12)
            ```

            It is a whole text's: a [run](../TextSpan.md) has no line height of its own.
            """#),

        (LetterSpacingElementContract.self, #"""
            ## Letters set apart

            Points added between letters. A little helps small capitals and short headings; running text needs none:

            ```swift
            VStack {
                Text("Chapter one").textCase(.uppercase).letterSpacing(2).font(.caption)
                Text {
                    TextSpan("Code ")
                    TextSpan("7F3K").letterSpacing(4)
                }
            }
            .spacing(4)
            ```

            From a state, `.letterSpacing($gap)`, it animates to each new value.

            ## Where platforms differ

            - Android spaces the letters of a whole text or a button, never of one run.
            """#),

        (TextDecorationsElementContract.self, #"""
            ## A line under or through

            `.underline`, `.strikethrough`, or both in a list; `[]` is none:

            ```swift
            @State var done = false

            VStack {
                Text("Water the plants").textDecorations(done ? .strikethrough : [])
                Text {
                    TextSpan("Was 20 €").textDecorations([.strikethrough, .underline])
                    TextSpan(", now 15 €")
                }
                Toggle("Done", isOn: $done)
            }
            .spacing(8)
            ```

            An underline reads as a link. Words that open an address are a [Link](../Link.md), which the platform draws, and a
            screen reader names, as one.
            """#),

        (LineBreakElementContract.self, #"""
            ## Words longer than their room

            | `.lineBreak(_:)` | The words |
            | --- | --- |
            | `.wordWrap` | go on to the next line at a space; a text's, unless said |
            | `.characterWrap` | go on to the next line inside a word: a long code, a key |
            | `.tailTruncation` | keep one line and end in an ellipsis |
            | `.headTruncation` | keep one line and begin with an ellipsis |
            | `.middleTruncation` | keep one line and keep both ends: a file's path |
            | `.noWrap` | keep one line, cut where the room ends |

            ```swift
            VStack {
                Text("/Users/me/Documents/Projects/Report.pdf").lineBreak(.middleTruncation)
                Text("9f86d081884c7d659a2feaa0c55ad015a3bf4f1b").lineBreak(.characterWrap)
            }
            .width(200)
            .spacing(8)
            ```

            The ellipsis shows only where the width ends: in a row a text takes the width its words ask, so nothing is cut until
            something bounds it. To keep two lines and cut the rest, a [Text](../Text.md) says `.maximumLines(2)` and wraps; a
            truncation keeps one line whatever `.maximumLines` says.
            """#),

        (TextualElementContract.self, #"""
            ## In one case

            `.textCase(.uppercase)` or `.lowercase` draws the words in one case, and your words stay as you wrote them. A field
            turns what is typed into the case and the state holds it so:

            ```swift
            @State var code = ""

            VStack {
                Text("Serial number").textCase(.uppercase).font(.caption)
                TextField($code).placeholder("ab-1234").textCase(.uppercase)
                Text("The state holds \(code)")
            }
            .spacing(8)
            ```

            `.none`, unless said, draws them as written. Write headings as they read in a sentence and let `textCase` draw them:
            a word typed in capitals stays so everywhere it is used.
            """#),

        (TextElementContract.self, #"""
            ## Words stand in the initializer

            Every element that says words takes them first, as a `String` or as a state holding one. There is no modifier for
            them:

            ```swift
            @State var status = "Synced"
            @State var count = 0

            VStack {
                Text($status)
                Button("Clicked \(count) times") {
                    count += 1
                    status = "Changed"
                }
            }
            ```

            | Written | When the words change |
            | --- | --- |
            | `Text("\(count) items")` | the body that read `count` is built again |
            | `Text($status)` | the platform's control is told, and nothing is built again |

            Use the plain form until something changes many times a second. A field given a plain string, `TextField("Draft")`,
            shows it and keeps nothing the user types: hand it the state.

            Words an application says in more than one language are a [localization's](../../concepts/localization.md).
            """#),

        (LanguageElementContract.self, #"""
            ## Words in another language

            A screen reader speaks words by the rules of their language, and they break and hyphenate by them. The language is
            that of the nearest [localization](../../concepts/localization.md) around the words, so there is nothing to write on
            a view. For a document in another language than the interface, give its branch a localization of its own:

            ```swift
            enum Language: LanguageTag, CaseIterable {
                case english = "en"
                case polish = "pl"
            }

            enum Catalog: LanguageCatalog {
                static let defaultLanguage = Language.english
            }

            struct Letter: View {
                @State private var polish = Localization(Catalog.self, language: .polish)

                var body: some View {
                    VStack {
                        Text("The letter:")
                        VStack { Text("Dzień dobry, piszę w sprawie zamówienia.") }
                            .environment(polish)
                    }
                }
            }
            ```

            Without it a screen reader reads the Polish words by English rules ([a fragment in another
            language](../../concepts/localization.md#a-fragment-in-another-language)).

            ## Where platforms differ

            | Platform | Follows the language |
            | --- | --- |
            | iPhone, iPad, Windows, the Web | every view: its words, and the screen reader |
            | Mac | a text's words, and VoiceOver reading them |
            | Android | how the words of a text, a button and a field are set; TalkBack keeps the system's language |
            | GNOME | how a text's words are set; Orca keeps the system's language |
            """#),
    ]
}
