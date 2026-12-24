<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# LanguageElement

The language a branch of the interface is written in: the one a screen reader speaks its words in, and whose rules set them - where they break, how they hyphenate. The library says it where a `Localization` is given - the language it speaks - and everything under that element holds it, as the nearest wins.

```swift
enum Language: LanguageTag, CaseIterable {
    case english = "en"
    case polish = "pl"
}

enum Catalog: LanguageCatalog {
    static let defaultLanguage = Language.english
}

struct LetterPage: View {
    @State private var localization = Localization(Catalog.self, language: .polish)

    var body: some View {
        Text("Dzień dobry")
            .environment(localization)
    }
}
```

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

## Its members

Worn by: [Button](../Button.md) · [Canvas](../Canvas.md) · [Capsule](../Capsule.md) · [ColorPicker](../ColorPicker.md) · [DatePicker](../DatePicker.md) · [Ellipse](../Ellipse.md) · [Grid](../Grid.md) · [Image](../Image.md) · [ItemsView](../ItemsView.md) · [Layout](../Layout.md) · [Line](../Line.md) · [Map](../Map.md) · [Path](../Path.md) · [Picker](../Picker.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [ProgressBar](../ProgressBar.md) · [Rectangle](../Rectangle.md) · [SafeAreaInset](../SafeAreaInset.md) · [ScrollView](../ScrollView.md) · [SearchField](../SearchField.md) · [Separator](../Separator.md) · [Slider](../Slider.md) · [Spacer](../Spacer.md) · [Spinner](../Spinner.md) · [SplitView](../SplitView.md) · [Stack](../Stack.md) · [Stepper](../Stepper.md) · [Surface](../Surface.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md) · [TimePicker](../TimePicker.md) · [Toggle](../Toggle.md) · [Toolbar](../Toolbar.md) · [WebView](../WebView.md) · [Window](../Window.md) · [ZStack](../ZStack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/LanguageElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `language` | `.environment(_:)` with a `Localization` | `LanguageTag` | The language the element's words, and those of everything under it, are written in; none where the platform's own stands. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
