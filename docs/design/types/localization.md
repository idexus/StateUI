# Localization

Localization chooses the values that depend on the user's language and
region: words, messages, typefaces, pictures, the way a number or a day is
written. It is typed resources in Swift, not a table of strings: a part of an
application is a struct whose fields are any values, and each language is one
`static let` of it. Everything is written in Swift - the application's
resources, the plural rules and the formats - so the same session writes the
same text on every host, and a test proves the exact text without one.

## A language is a tag

`LanguageTag` is a BCP 47 tag read into its parts: a language, a script, a
region. The script is part of the language: `sr-Latn` and `sr-Cyrl` are two
variants, and folding both into `sr` loses what tells them apart. Where a tag
says no script, `likelyScript` answers the one its language is written in, from
a small table in Swift - Serbian is Cyrillic, Chinese in Taiwan is Traditional.
The same script decides the direction: Arabic, Hebrew and their kin are written
right to left.

A tag is kept in its standard spelling (`pl-PL`, `zh-Hant-TW`), so two
spellings of one tag compare equal. A POSIX locale such as `pl_PL.UTF-8@euro`
reads as its language and region. A tag is read as BCP 47 (RFC 5646) writes it,
in ASCII letters and digits, each part where it stands: a language of two or
three letters and up to three extended languages (`zh-cmn-Hant-TW` keeps its
script and region), a script, a region, variants, extensions - a singleton and
a part at least - and a private use (`x-…`), which alone names no language. A
variant and a singleton stand once; a private use's parts as often as written.
ASCII is checked as written, before any case changes: the Kelvin sign lowers
into an ASCII `k`.
Text that is no tag is kept as written and says so with `isValid`; a match
never takes it.

## A catalog and its parts

A catalog (`LanguageCatalog`) is an application's languages - an enum
whose raw values are tags - and the language that stands in where none of the
user's matches. It holds nothing else, so it never grows with the application.

The resources live in parts (`LocalizedResources`): one struct for each screen,
feature or document, beside the views that show it, with a `switch` over the
catalog's languages and a file for each language. A new part touches no shared
file; a new field fails to compile until every language file of its part says
it; a new language fails to compile in every part until each says it. The
compiler cannot check that a translation is right, that a picture exists or
that a typeface has a script's glyphs - those are tests.

The catalog's language type is its associated type `CatalogLanguage`, a name
no application's own enum takes: an associated type named `Language` would
make an application enum called `Language` refer to the catalog's own type
inside the catalog, which the compiler reports as a recursion. Its raw value
is a `LanguageTag`, so a language's tag is typed where it is written.

A part falls back whole, never a field at a time: every part on a screen comes
in one language, so a word and its typeface never come from two variants.

## Three choices

What is localized has three sources, and none overrides another. The language
picks the resources. The formats (`formatLocale`) write numbers, days and times.
The zone (`timeZone`) is the one the host's zone acts are asked about. A user
may read an English interface with Polish numbers in Warsaw's zone. Text size,
contrast and motion are the user's settings and styles' work, not localization:
a part chooses a base typeface, and the system's scaling still applies to it.

Each choice is optional: nil follows the host's facts and their changes, and
a value holds whatever they say - the one spelling every request of StateUI
gives the system's choice (`theme`, a window's size). Each is a public
`@State`, so a picker takes it by its binding (`localization.$language`).

## One object in state

`Localization<Catalog>` holds the three choices as state and works out what
follows from them on every read: `resolvedLanguage`, the parts, the formats.
Nothing derived is stored, so nothing can go stale. The application owns it in
a `@State` and gives it to a branch with `.environment(_:)`, like any object of
its own; there is no process-wide localization. The nearest one wins, so a
document gives its own and everything in its branch speaks the document's
language, while the interface around it speaks the user's.

`speaking(_:)` makes a fragment in another language: an object whose language
is fixed and whose formats and zone follow its base while its own are nil - on
a fragment nil is "no choice here", the base's standing, as the system's
stands for a base.
The base keeps one for each language, held weakly - what renders it keeps it
alive - so a branch given `localization.speaking(.english)` on every render is
given the same object and is not rebuilt for nothing.

## Reading a part

`@Environment private var res: FilesResources` is a slot keyed by the part's
localization type, `Localization<FilesResources.Catalog>`. The differ fills it
with the nearest one, and the read answers the part in that localization's
`resolvedLanguage`. The language is state, so a body that read a part is
rebuilt when it changes, and only that body: the provider passes a reference
and reads nothing. A part with no localization of its catalog above stops the
program with both names, as an object nobody provided does.

A part is a value, read and never written: `$res.title` does not compile, as an
`@Environment` has no projected value.

## Matching a language

A language of nil - the default - takes the user's languages in order - the
host's ordered list, or its one language where it gives none - and the first
the catalog speaks:

1. the same tag;
2. the same language in the same script, the script worked out where unsaid;
3. the language alone, where the catalog has it bare.

None matching, the catalog's `defaultLanguage` speaks. A user preferring
`de-CH`, `pl-PL`, `en-US` of a catalog in English and Polish gets Polish; one
with `sr-Latn-RS` gets `sr-Latn`, not the Cyrillic variant.

## The language a branch is written in

A `Localization` given with `.environment(_:)` - on a view, a window or a
scene - says the language it speaks on the element it is given on
(`LanguageElementContract.language`), and everything under it holds that
language unless a nearer localization says another: a document in Polish
inside an English interface is read in Polish by a screen reader and set by
Polish rules. The element reads the language as it is described, not the body
that gives the localization: the user choosing another language describes
that element again and never its provider, whose body reads nothing of the
localization unless it reads a part. A composed view's modifiers land on its
body's root with what they read. Where no localization stands, no language is
said, and the platform's own stands.

## Messages

`Message<Arguments>` is a field like any other: each language says the whole
sentence in its own order and grammar, so a translation is never glued from
pieces. It knows nothing of where it is said; `localization.text(message,
arguments)` hands it the context - the grammar of `resolvedLanguage` and the
formats in effect. Several arguments are a tuple or a struct.

`plural` picks the form a count takes by the language's rule: English one and
other, Polish one, few and many (`112` ends in 12, so it is many). `other` is
always given; a form the language needs and the message lacks is said once in
debug, and `other` stands in. `isolated(_:)` sets inserted text - a file name,
an address - between Unicode's isolate marks, so a Latin name keeps its place
in a right-to-left sentence.

## Formats in Swift

The formats are StateUI's own, written by hand: one file for each language
under `Types/Localization/Languages` holds its plural rule, its month names as
a date says them (Polish in the genitive: "30 września 2026"), the words of a
list and of a twelve-hour clock, and the regions whose formats StateUI writes
for it. No engine of the platform is asked, so the text is the same on every
host; the price is that a language is work in StateUI, and a user's own
patterns in the system's settings are not read - only the facts the host
reports (the 24-hour clock where the formats are the system's).

A number with a fraction is written from the digits Swift writes for it - the
shortest that read back as the same number, `String(Double)` - split at the
point and rounded there in decimal, half away from zero, carrying into the
whole (`MessageContext.number`): one path for every size, so a number past
what an `Int` holds is written in full and grouped like any other, as the
user wrote it - `1e23` is `100,000,000,000,000,000,000,000`, not the binary
value's `99,999,999,999,999,991,611,392` - and no product of a whole and a
fraction ever outgrows a number. Infinity and not-a-number keep Swift's
spelling.

The words of a format follow the sentence's language; the digits, separators,
the order of a day's parts and the clock follow the formats' region. An English
sentence with Polish formats says "30 September 2026" and writes `12 345,5`.
An order the language's grammar fixes stays: a Polish month in the genitive
follows its day, so a Polish sentence with American formats says "30 września
2026" - "września 30" is no Polish - while its digits stay American, `9/30/26`.
A language or region StateUI does not write yet is said once and written in
English and the United States' formats.

## The library's own words

What StateUI says by itself - the "OK" and "Cancel" a dialog shows when the
application gives no caption, what a window's chrome says of its own controls
(`ChromeWords`: back, the sidebar, close, more, the main menu), the Edit
menu's entries a host builds itself (`EditWords`: undo, redo, cut, copy,
paste, delete, select all - on the Mac, WinUI, GTK and the Web), the Mac's own
menus (`MenuWords`: File, New Window, Edit, Window, Minimize, Bring All to
Front, Quit), and what a control a host composes where its platform has none
says of its own parts to a screen reader (`ControlWords`: a stepper's step
down and step up on the Web and on Android) - is a part of resources like an
application's, `LibraryWords`, in the languages StateUI writes, each in its
language's file. It speaks the system's language, matched as a language of
nil is: the library cannot know which of an application's localizations a
dialog belongs to, and the platform's own buttons beside it speak the system's
language too. An application that speaks another passes its own captions.
