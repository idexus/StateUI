# Localization

| You want | Write |
| --- | --- |
| words in the user's language | [a catalog, and a part for each screen](#the-first-screen) |
| "1 file", "2 files", and what Polish does with them | [a `Message`, `context.plural`](#messages-and-plural-forms) |
| numbers, days and lists as the user writes them | [`localization.number(_:)`, `.date(_:)`](#formats) |
| the user to choose the language | [a `Picker` of `localization.$language`](#changing-the-language) |
| the choice kept until the next launch | [a persistent key](#a-language-kept-between-launches) |
| a page in another language than the rest | [a localization of its own](#a-document-in-its-own-language) |
| the whole of it, file by file | [An application in two languages](localized-application.md) |

## The first screen

Start with `Root`. It owns the language choice and provides it to the
inbox. The picker writes through `localization.$language`. The two text
views read the translated resources and the current count.

```swift
enum AppLanguage: LanguageTag, CaseIterable {
    case english = "en", polish = "pl"
}

enum AppCatalog: LanguageCatalog {
    static let defaultLanguage = AppLanguage.english
}

struct InboxResources: LocalizedResources {
    typealias Catalog = AppCatalog
    let title: String
    let letters: Message<Int>

    static func resources(for language: AppLanguage) -> InboxResources {
        switch language {
        case .english: .english
        case .polish: .polish
        }
    }
}

extension InboxResources {
    static let english = InboxResources(
        title: "Inbox",
        letters: Message { count, context in context.plural(count, one: "\(count) letter", other: "\(count) letters") })
    static let polish = InboxResources(
        title: "Odebrane",
        letters: Message { count, context in
            context.plural(count, one: "\(count) list", few: "\(count) listy", many: "\(count) listów", other: "\(count) listu")
        })
}

struct InboxPage: View {
    @Environment private var res: InboxResources
    @Environment private var localization: Localization<AppCatalog>
    @State private var count = 3

    var body: some View {
        VStack {
            Text(res.title)
            Text(localization.text(res.letters, count))
            Button("+") { count += 1 }
            Picker([nil] + AppLanguage.allCases.map(Optional.some), selection: localization.$language) { language in
                language.map { $0 == .polish ? "Polski" : "English" } ?? "As the system"
            }
        }
    }
}

struct Root: View {
    @State private var localization = Localization(AppCatalog.self)

    var body: some View {
        InboxPage().environment(localization)
    }
}
```

Select **English**, then **Polski**. **Inbox** and **3 letters** become
**Odebrane** and **3 listy**. Press **+** twice for **5 listów** and switch
back to English. The count stays at five.

The compiler checks that every language supplies every required resource.
If you forget `.environment(localization)`, the lookup fails at runtime
and the diagnostic names the missing type.

## What it chooses

Localization chooses the values that depend on the user's language and
region. A value can be a word, a message with arguments, a typeface, a
picture, or anything else a part of the application shows - localization is
typed resources, not a table of strings. Everything is written in Swift: the
application's resources in its own types, and the plural rules and formats in
StateUI. The same session therefore writes the same text on every platform,
and a test proves the exact text without a host.

Three things decide what a user sees, and none overrides another:

| What | Examples | Chosen by |
| --- | --- | --- |
| Resources | words, messages, typefaces, pictures, accessibility text | the language, matched to the application's |
| Formats | numbers, days, times, lists | `formatLocale`, independent of the language |
| Presentation | text size, contrast, theme, motion | the system's settings and styles, not localization |

A user may read an English interface with Polish numbers and a larger text
size: each choice has its own source.

Three types carry localization:

- a **catalog** (`LanguageCatalog`) names the application's languages and
  the one it falls back to - nothing else, so it never grows;
- a **part** (`LocalizedResources`) is one screen's, feature's or document's
  resources, in every language of the catalog, beside the views that show it;
- a **localization** (`Localization`) holds which language, formats and zone
  are in effect, as state the application owns and gives to a branch.

## What StateUI writes itself

StateUI writes the plural rules, month names and list words of English and
Polish, and the formats of the United States, the United Kingdom and Poland,
on every platform alike. An application may speak any language - its words are
its own - but in another one `plural` follows the English rule and months are
English, and in another region days and numbers follow the United States,
`9/30/26`. StateUI says so once. Until yours is written, give a `formatLocale`
StateUI writes (`"en-GB"`, `"pl-PL"`), write days with `.short`, which names
no month, and choose the plural form in the message with a `switch` of your
own.

## The catalog and its parts

The names in the rest of this chapter are those of
[the whole application](localized-application.md), *Files*.

`AppCatalog` holds the languages and `defaultLanguage`. The raw value of each
language is its tag - `"en"`, `"pl"`, or `"sr-Latn"` where a script tells two
variants apart. The catalog names it as its `CatalogLanguage`; naming the enum
after the application, as `AppLanguage` is, tells it apart from another
library's languages wherever both are read.

A part is a struct whose fields are any values: `String`, `Message`, a
typeface, an `ImageSource` - the theme then picks the picture's light or dark
file, so localization does not handle the theme again. Its `switch` over the
catalog's languages is the only place that lists them, and each language is a
`static let` in a file of its own. A new part is a new folder and touches no
shared file, so no dictionary grows into one place. The compiler guards the
rest:

- a new field of `FilesResources` does not compile until `FilesEnglish.swift`
  and `FilesPolish.swift` give it - other parts are not touched;
- a new language in `AppLanguage` does not compile until every part's
  `switch` names it, each error in that part's folder;
- a message given a wrong argument does not compile.

The compiler cannot tell whether a translation is right, whether a picture
exists or whether a typeface has a script's glyphs: those are the
application's tests.

## Adding a language

1. Add its case to `AppLanguage`, with its tag: `case german = "de"`.
2. Build. Every `switch` over the languages fails to compile, one in each
   part's folder: add `case .german: .german`.
3. In each folder add the language's file, `FilesGerman.swift`, with
   `static let german = FilesResources(…)`. It compiles once every field is
   given.
4. Check that StateUI writes the language's formats
   ([above](#what-stateui-writes-itself)); where it does not, give a
   `formatLocale`.
5. For a language written right to left that the user chooses in the
   application, turn the layout too: `.layoutDirection(.rightToLeft)` beside
   `.environment(localization)`. Without it the layout follows the system's
   language.
6. Prove a sentence in a test, with no window:
   `Localization(AppCatalog.self, language: .polish).text(FilesResources.polish.fileCount, 3)`
   is `"3 pliki"`.

## Giving and reading a localization

`FilesRoot` owns a `Localization` in its `@State` and gives it to the page with
`.environment(localization)`, as any object of the application is given.
Below it, a view reads:

- a part, by its type: `@Environment private var res: FilesResources` - it
  comes in the language of the nearest `Localization` of its catalog;
- the localization itself, by its type: `@Environment private var
  localization: Localization<AppCatalog>` - to say a message, to write a
  number or a day, or to change a choice.

A part with no localization of its catalog above stops the program with both
names, as an object nobody gave does. A part is read, never written:
`$res.title` does not compile, as an `@Environment` has no projected value.

## Changing the language

`LanguageSettings` writes `localization.language`. The language is state, so
exactly the bodies that read a part or a format through this localization are
built again; `FilesRoot`, which only passes the reference, is not. Nothing
derived is stored - `resolvedLanguage` and every part are worked out on each
read - so nothing can go stale.

A change of language changes what the views show, not the data or the
identity of the interface: typed text, navigation, selection and running work
stay. A page is not rebuilt from scratch by `.id(localization.resolvedLanguage)`,
which would replace it instead of updating it.

Keep values, not finished text, in state. `@State var message = res.title`
keeps the old language after a change; keep the count, the day or a
`KeyPath<FilesResources, String>`, and turn it into text in the body.

### A language kept between launches

A `Localization` made at launch follows the system again. Keep the tag of the
user's choice under a key of your own, with an empty string for *as the system*,
and hand it over at the start and at each change:

```swift
enum AppLanguage: LanguageTag, CaseIterable {
    case english = "en", polish = "pl"
}

enum AppCatalog: LanguageCatalog {
    static let defaultLanguage = AppLanguage.english
}

extension PersistentKey where Value == String {
    static let language = PersistentKey("com.example.notes.language")
}

struct RootPage: View {
    @State(persistentKey: .language) private var kept = ""
    @State private var localization = Localization(AppCatalog.self)

    var body: some View {
        Picker([nil] + AppLanguage.allCases.map(Optional.some), selection: localization.$language) { language in
            language.map { $0 == .polish ? "Polski" : "English" } ?? "As the system"
        }
        .onCreated { localization.language = AppLanguage(rawValue: LanguageTag(kept)) }
        .onChanged(localization.language) { _, chosen in kept = chosen?.rawValue.identifier ?? "" }
        .environment(localization)
    }
}
```

A tag your catalog no longer has reads as nil, the system's choice. Keep one
`Localization` and write its `language`: a new one, or a new `.id` on the page,
would throw away what the user typed. The language chooses the plural and
`formatLocale` how the digits are written; look at 1, 2, 5, 12, 22 and 112 in
Polish.

## A document in its own language

`ReportPage` owns a second `Localization` for the report, fixed to the
recipient's language and formats, and gives it to `ReportView`. The nearest
localization wins, so everything in the report's branch speaks Polish while
the page around it speaks the interface's language. A change of the
interface's language does not build the report again, and a change of the
report's does not touch the interface. In an application whose documents are
saved, the report's choices are saved with the document: they belong to it,
not to the window.

## A fragment in another language

`report.speaking(.english)` is the same localization speaking English: its
formats and zone follow the report's while its own are nil. It answers
the same object for the same language, so a branch given it on every render
is not built again for nothing. The pair under the report shows one
document in two languages side by side, in two equal columns, so each wraps
its text within half the width on a phone.

## The language the words are written in

A `Localization` says the language it speaks on the branch it is given to,
and every view in that branch is written in it: a screen reader reads the
report above in Polish while it reads the page around it in the interface's
language, and the words are set by the language's rules - where a line
breaks, how a word hyphenates, the typeface a script falls back to. A change
of language reaches the views that hold it, not the body that gives the
localization. Where there is no localization, the platform's own language
holds. How far each platform carries it - every view on iOS, the Web and
Windows, a text's words on the Mac, Android and GTK - the
[LanguageElement](../controls/tiers/LanguageElement.md) page says.

## Messages and plural forms

A `Message` is a field like any other. Each language says the whole sentence
in its own order and grammar, so a translation is never glued from pieces.
It knows nothing of where it is said: `localization.text(res.fileCount, count)`
hands it the context, a `MessageContext` - the grammar of `resolvedLanguage`
and the formats in effect.

`context.plural` picks the form by the language's rule, in the two languages
StateUI writes. English takes one and other; Polish takes one (1), few (2-4,
22-24, ... but not 12-14) and many (0, 5-21, 25-31, ... and 112). `other` is
always given; a form the language needs that the message lacks is said once,
and `other` stands in. `context.isolated(name)` sets a file name or an address
between Unicode's isolation marks, so it keeps its place inside a
right-to-left sentence.
Several arguments are a tuple or a struct: `Message<(name: String, count:
Int)>`.

## Formats

The same formats are on the localization and on a message's context, and
StateUI writes them itself:

```swift
enum ShopLanguage: LanguageTag, CaseIterable {
    case english = "en"
    case polish = "pl"
}

enum ShopCatalog: LanguageCatalog {
    static let defaultLanguage = ShopLanguage.english
}

@MainActor
func written() -> [String] {
    let localization = Localization(ShopCatalog.self, language: .english, formatLocale: "pl-PL")
    let day = LocalDate(year: 2026, month: 9, day: 30)

    return [
        localization.number(12_345.5),                      // 12 345,5
        localization.percent(0.25),                         // 25%
        localization.date(day, format: .long),               // 30 September 2026
        localization.date(day, format: .short),              // 30.09.2026
        localization.time(LocalTime(hour: 7, minute: 30)),  // 07:30
        localization.time(LocalTime(hour: 7, minute: 30, second: 5), format: .medium),  // 07:30:05
        localization.list(["Ania", "Basia", "Celina"]),     // Ania, Basia, and Celina
    ]
}
```

| Part of the text | Follows |
| --- | --- |
| digits, the decimal and grouping separators | `formatLocale` |
| the order of a day's parts, the 12- or 24-hour clock | `formatLocale`'s region |
| month names, the words of a list and of a clock | the sentence's language, `resolvedLanguage` |
| an order the language's grammar fixes | the language: a Polish date says "30 września 2026" in every region |

An English sentence with Polish formats therefore says "30 September 2026"
and writes `12 345,5`; Polish groups digits only from five up (`1234`,
`12 345`). A number with a fraction is written with up to three digits after
the point, or exactly the `fractionDigits` asked for, nine at most, rounded
half away from zero - and in full whatever its size, from the digits Swift
writes for it: `1e20` is `100,000,000,000,000,000,000`.

## Which language is in effect

Each choice of a `Localization` is optional: nil follows the system, its
changes included, and a value holds whatever the system says. Each is a state,
so a picker takes it by its binding - `localization.$language`, as the
settings page above does:

- `language` - with nil, the first of the user's languages the catalog
  speaks: the same tag, then the same language in the same script (the script
  a language is written in where the tag says none: `sr` is Cyrillic), then the
  language alone where the catalog has it bare; the catalog's
  `defaultLanguage` where none matches;
- `formatLocale` - with nil, the language in effect with the system's
  region and clock;
- `timeZone` - a zone the application keeps beside its language. Nothing
  follows it by itself: hand `resolvedTimeZone` to the clock,
  `application.clock.utcOffset(of: localization.resolvedTimeZone)`.
  `clock.now()`, `clock.today()` and the pickers of a `Date` stay in the
  device's zone.

A tag that comes from outside, kept or imported, is read with `LanguageTag(text)`,
which takes any text: ask `isValid` before you trust it. Its `script` is the one
written in it, `likelyScript` the usual one where none is, and `writingDirection`
follows that script.

A user who prefers `de-CH`, then `pl-PL`, then `en-US` sees Files in Polish.
Every part on the screen comes whole from that one language, so a word and its
typeface never come from two variants.

## The library's own words

A dialog shows its own captions where the application gives none:
`window.alert` its "OK", `window.prompt` its "OK" and "Cancel". StateUI says
them in the system's language - Polish "Anuluj" on a Polish system - as the
platform's own buttons beside them do. An application that speaks another
language than the system's passes its own captions from its resources.

A control a host builds where its platform has none names its own parts to a
screen reader in the same language: a `Stepper`'s buttons say "Decrease" and
"Increase" - "Zmniejsz" and "Zwiększ" on a Polish system - on the Web and on
Android. Where the platform has the control, it names those parts itself.

## What a host adds

Every word and number above is worked out in Swift before anything reaches a
host. The user's ordered languages, which `\.locale.languages` holds, every
native host reads from its platform - the preferred languages on Apple's,
GLib's locale names, Android's locale list, the profile's languages on
Windows, the browser's languages on the Web - so a localization following the system reaches the first language
its catalog speaks, and each host gives its toolkit the language a branch's
words are written in ([The language the words are written in](#the-language-the-words-are-written-in)).
Native date and time pickers write their months in the system's language.

## Related contracts

- [Environment](environment.md) covers `.environment(_:)`, `@Environment` and
  the locale facts a localization follows.
- [State and reactivity](state-and-reactivity.md) covers how a write rebuilds
  exactly its readers.
