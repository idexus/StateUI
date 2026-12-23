# Controls and input

StateUI exposes a cross-platform semantic control vocabulary. A host maps each
accepted control to native behavior; it does not make the platform class part
of application code. The complete member inventory and verified coverage are
in [Platform contract](../platform-contract.md).

## API shape

The value that gives a control its purpose belongs in its initializer, and so
does what it cannot be without - a button's action, what choosing it does:

```swift
@State var saved = false

Text("Account")
Button("Save") { saved = true }
Image("avatar.png")
```

Optional capabilities are modifiers:

```swift
Button("Save") { }
    .isEnabled(true)
    .padding(horizontal: 18, vertical: 10)
    .shape(.roundedRectangle(8))
```

This keeps one spelling for a property whether it is authored inline, driven
by a binding, supplied by a style, or animated by the host. A control-specific
modifier appears only on controls for which the semantic capability is honest.

An action longer than its button's line, followed by modifiers, reads better
as a function of its own, so the modifiers read as the button's:

```swift
struct Document: View {
    @State private var kept: String?
    @State private var text = ""

    var body: some View {
        Button("Restore", action: restore)
            .isEnabled(kept != nil)
    }

    private func restore() {
        guard let kept else { return }
        text = kept
    }
}
```

Common view modifiers are grouped by meaning:

- identity and a control's handle;
- visibility, enabled state, opacity, and hit testing;
- size, margin, alignment, clipping, and drawing order;
- planar transform;
- accessibility and automation;
- gestures, frame readings, focus feeds, and motion.

The matrix is authoritative for the exact members and host evidence.

## Enabled state and hit testing

`isEnabled(false)` keeps a view in layout and in the hit-test path, but the
view does not perform its action. On a container it disables interaction in
the contained branch, the bar's actions and menu items declared in it
included.

`ignoresInput(true)` instead takes the view and everything in it out of hit
testing, so input reaches what is behind it. A layout's `letsInputThrough(true)`
takes only its own empty area out: input passes through an overlay's background,
painted or not, while the controls placed inside it still answer. These are distinct
accessibility and interaction semantics; consult the platform matrix before
relying on their native mapping.

## Described and carried values

A plain value is described when the body builds:

```swift
@State var enabled = true

Button(enabled ? "Enabled" : "Disabled") { enabled.toggle() }
    .isEnabled(enabled)
```

The two reads make this description depend on `enabled`. A binding overload
hands the state channel to the host instead:

```swift
@State var volume = 0.5

Slider($volume)
Rectangle()
    .fill(.cornflowerBlue)
    .scaleX($volume)
```

Passing `$volume` does not make the body a reader. Native input and program
writes update the attached controls through the host-carried path. Read
`volume` elsewhere only when the tree actually needs its discrete destination.

A `Binding` always comes from a `@State` - there is no binding made from
closures - so every binding a control is handed is a storage the host
carries: a state's own, or that of one field of a record,
`$record.field` ([Two words](../concepts/why.md#two-words-state-and-binding)).

A state only the platform writes is handed with `into:`: whether a control
has the focus, `.isFocused(into: $focused)`; whether a web view can go back or
forward, `.canGoBack(into: $back)`; whether a sidebar lies over the page,
`.sidebarOverlays(into: $over)`. The label gives the direction: writing such
a state moves nothing on screen, and the platform's next report replaces it.
What a view shows is read into a state under the same label - the frame a
layout settled on, `.samples(\.layoutFrame, into: $room)`
([frame readings](layout.md#frame-readings)).

## Two-way input and event ordering

Controls with an editable purpose value that crosses to the host as it is
accept either a value or a binding: `TextField`, `TextEditor`,
`Toggle`, `Slider`, `Stepper`, `DatePicker`, `TimePicker` and
`ColorPicker`. A choice the library translates for the host - a picker's
place in its list, a list's selected items, a tab - takes the state alone
([Editing a record: three ways](../concepts/state-and-reactivity.md#editing-a-record-three-ways)).
Every property is one modifier named for it, which takes the value itself
or, where the host can carry the value, a state, `$x`
([A property is one modifier](../concepts/why.md#a-property-is-one-modifier-a-value-or-a-state)).

```swift
@State var enabled = false

Toggle($enabled)
    .onToggled { value in
        // `enabled` already equals `value` here.
    }
```

For native input, the host commits the new value to the binding before it
dispatches the handler. An application write updates the control but does not
raise a user event. Same-value guards on both sides prevent native echoes from
forming a render loop.

Use a binding for state synchronization and a handler for the additional act
caused by the user. Do not duplicate the assignment in the handler.

## Text display

`Text` displays either one text value or a formatted sequence of runs:

```swift
Text {
        TextSpan("let ").textColor(.purple)
        TextSpan("count").font(.weight(.bold))
        TextSpan(" = 0")
    }
```

A text's runs are written as statements, which a `TextSpanBuilder` collects.
`TextSpan` is structural text content, not a `View`: it stands among a label's
runs and nowhere else. It can carry text, font, letter spacing, decoration,
foreground, and run background properties, but it has no independent frame,
margin, line height, or gesture surface, so none of those compiles on a run.
A run's words may come from a state: the run reads it as it is shown, so a
write changes that run's words and builds no view again:

```swift
@State var status = "Saved"

Text {
    TextSpan("Status: ")
    TextSpan($status).font(.weight(.semibold))
}
```

Runs made from a list go in as an array, each matched by where it sits:

```swift
struct Token {
    let text: String
    let color: Color
}

let tokens = [Token(text: "let ", color: .purple), Token(text: "total", color: .black)]

Text {
    tokens.map { TextSpan($0.text).textColor($0.color) }
}
```

A text is made of its words or of its runs, never both: `Text("Total")` or
`Text { … }`.

Text properties distinguish their semantic tier; [Text](../controls/Text.md)
and the tier pages it links list each with its mark per host:

- text-bearing controls - a text, a button, a check box, a switch, the
  fields, a span - take `textCase`, which draws the words `.uppercase` or `.lowercase`
  while the text stays as written; a field turns what is typed into the case
  and reports it so;
- text-styled controls take `textColor`; a text, a button and a span take
  `letterSpacing`, the space between letters, too; those in a font take
  `font` - a `Font`, the parts of it that are said ([a font](#a-font)) - and
  `isFontAutoScalingEnabled`,
  on unless said, which makes the text follow the user's text-size setting -
  iOS's text size, Android's font size, Windows' text size, GNOME's text
  scaling and the browser's font size; a Mac has none to follow;
- aligned controls take `.textAlignment(horizontal:)` - `.start`, `.center` or
  `.end`, following the writing direction - and a text
  `.textAlignment(vertical:)` too - `.top`, `.center` or `.bottom`; a text takes
  both in one call, each a value or a state, and an axis left out keeps where
  its lines sit;
- a label and a span take `textDecorations` - `.underline`, `.strikethrough`,
  or both - and a label `lineHeight`, a multiple of the font's own;
- a label's own properties control wrapping and maximum lines. `lineBreak` is
  `.wordWrap`, the default, `.characterWrap`, which breaks inside a word, or
  `.noWrap`; `.headTruncation`, `.tailTruncation` and `.middleTruncation` keep
  one line and cut it with an ellipsis at that place, which shows only where
  the label's width is bounded. `maximumLines` caps a wrapping label, `-1`,
  the default, meaning no limit. A button's caption takes `lineBreak` too.

```swift
VStack {
    Text("Underlined and struck through")
        .textDecorations([.underline, .strikethrough])

    Text("A long line that has nowhere left to go, so it is cut short with an ellipsis")
        .lineBreak(.tailTruncation)
        .maximumLines(1)

    Text("Letters spaced out")
        .letterSpacing(3)

    Text("59 s left")
        .font(.attributes(.monospacedDigits))

    Text("Two lines,\nlineHeight 2")
        .lineHeight(2)

    Text("One string, drawn in Two Ways")
        .textCase(.uppercase)

    Text("Stays at 16 whatever the system says")
        .font(.size(16))
        .isFontAutoScalingEnabled(false)
}
```

### A font

A `Font` is the font words are set in, as one value: its step of the
platform's type ramp, its family, its size, its weight, its slant and digits.
It says only the parts written. `.font(.size(13))` is a size and nothing
else, so the family and the weight a style gave still stand, and a part said
stands over the same part said before it - a style's, a text's under its run,
an element's under its control state.

```swift
VStack {
    Text("Inbox").font(.title)
    Text("Today").font(.subtitle)
    Text("3 unread").font(.headline)
    Text("The words of a message, as the platform sets running text.")
    Text("Sent from the Mac").font(.caption)
    Text("A quieter title").font(.title.weight(.regular))
    Text("let total = 3").font(.monospaced.size(13))
    Text("59 s left").font(.attributes(.monospacedDigits))
}
```

| Part | Written | What it is |
| --- | --- | --- |
| role | `.display`, `.title`, `.subtitle`, `.headline`, `.body`, `.caption`, or `.role(_:)` with a `TextRole` | what the words are - a page's title, a section's, running text, a note under it; each platform says how large and heavy that is on its own type ramp, growing it with the user's text size where the words scale; `.headline` is the body's size, heavier |
| family | `.system`, `.monospaced`, `.family("Inter")` with a `FontFamily` | the font the platform draws its own words in, its font whose letters are all one width, or a family by the name the application registered it under |
| size | `.size(13)` | how tall, in points; stands over the role's |
| weight | `.weight(.semibold)` | `.regular`, `.medium`, `.semibold` or `.bold`, the font's weights 400 to 700; stands over the role's |
| attributes | `.attributes(.italic)` | `.italic`, `.monospacedDigits` - every digit as wide as the others, so a countdown keeps its width - both, or `.none` |

A part is said over any font by its name, and the result is a value an
application keeps and hands on - one font for a title, a button and a field:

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

`.system` and `.monospaced` are meanings, not names: each platform answers
with its own font, where one family's name is found on one platform and
falls back on the others. `.system` is said to have the platform's font again
under a style or a text that names another:

```swift
Text {
    TextSpan("Total: ")
    TextSpan("42").font(.system)
}
.font(.family("Inter"))
```

A part that follows a state is named by its label and stands beside the
parts said by value:

```swift
@State var size = 14.0
@State var weight = FontWeight.regular

Text("Preview")
    .font(.title)
    .font(size: $size)
    .font(weight: $weight)
```

`size:` moves on the state's channel, so a law declared for `$size` animates
it; `weight:`, `role:` and `attributes:` follow the state's value. No state
holds a whole font ([a bundle of members](../concepts/state-and-reactivity.md#a-bundle-of-members)).
Every element in a font takes it the same way - a text and its runs, a
label, a button, a menu, a toggle, the fields and the pickers; a run, a
style and a control state take it by value.

### Words the user selects

A text's words are read, not selected - unless they are something the user
will copy: an address, a code, an error to report. `isSelectable(true)` lets
them select and copy the words with the platform's own selection:

```swift
VStack {
    Text("221B Baker Street, London NW1 6XE").isSelectable(true)
    Text("Order 7F3K-92QX-L0MA").isSelectable(true)
}
```

A platform may show selectable words in another control than a text, so
another value makes the text anew rather than changing it in place.

### Words with a picture

A `Label` is words and their picture: what a row holds, a section, a status, and
what a button, a toggle, a link and a picker's value show. Both stand in its
initializer, the picture always said - `icon: nil` for none, as a model's
optional picture gives it - and the words may come from a state:

```swift
@State var status = "Synced"

VStack {
    Label("Home", icon: .home)
    Label($status, icon: .refresh)
    Label("Inbox", icon: "inbox.png").iconSize(20).iconSpacing(12)
    Label("Photos", icon: "photos.png").iconSide(.top)
    Label("Other", icon: nil)
}
```

StateUI composes it, the same on every platform: its picture before its words
in a row, the words naming it to a screen reader. `iconSide` stands the picture
elsewhere - `.start`, `.end`, `.top` or `.bottom` of the words - and may come
from a state. `.automatic`, the default, leaves the side to the place showing the
label: before the words among views, and in a `Picker` where the platform's
control puts one. A label wider than what it shows keeps a picture beside its
words at its start, and one over or under them in its middle, as a tile does;
`.alignment(horizontal:)` stands the label as wide as the two alone. With no
picture a label is its words: no room is kept for one, and whatever is said of
its side, its square and its gap changes nothing. A platform's glyph stands
at the platform's own size and a file at its own pixels, unless `iconSize`
writes the square the picture is fitted in - a row of pictures from files
wants one; the two stand in each other's middle, 6 points apart unless
`iconSpacing` says otherwise.
Its words take a text's look - `textColor`, `font` - and a
padding, a border or a background stand around the whole label. On a page's
bar it is the bar's own words with their picture
([toolbars](navigation-and-presentation.md#toolbars)). Words that never have a
picture are a `Text`.

A control takes a label after what it is for, and shows its words and its picture
as the platform's own - one description for the page, a menu and a bar:

```swift
struct Actions: View {
    @State private var favorite = false
    @State private var saves = 0

    private var save: Button {
        Button {
            saves += 1
        } label: {
            Label("Save", icon: .save).iconSpacing(8)
        }
    }

    var body: some View {
        VStack {
            save
            Toggle(isOn: $favorite) { Label("Favorite", icon: .star) }
                .kind(.button)
            Link(address: "https://stateui.dev/docs") {
                Label("Documentation", icon: .link).iconSide(.end)
            }
        }
        .toolbar { save }
        .contextMenu { save }
    }
}
```

The words, their font and color, the picture and where it stands become the
control's own, each from a state where the label takes one from a state, and what
is written on the control after its label stands over them. What is written on the
label as a view - a padding, a background, a gesture - is the control's to say and
is left out, by name. A menu and a bar take the words and the picture and place
them their own way.

## Text entry, caret, and selection

`TextField` is single-line and `TextEditor` is multiline. Both share two-way
text and `onTextChanged`. A `TextField` reports the return key as
`onSubmitted`; a `TextEditor` takes a Return as text, and `isFocused` says
when its editing ends. So an editor's keyboard on the screen goes down another way: on iOS a
drag of the `ScrollView` or `ItemsView` holding it takes the keyboard down
with the finger, on Android the system's Back does; a page with no scroller
offers a button calling `window.hideOnScreenKeyboard()`.

Undo - the Edit menu's, its keys, or the field's own - takes back what the
user typed, and its change reaches the state as typing does. It never takes
back the application's words: writing a field's text leaves the field nothing
of the typing before it to undo. On the Web this holds in Chrome and Firefox;
Safari keeps the earlier steps.

A field for what to search for is a `SearchField`: the platform's search
field, which draws the magnifier and the button that empties it. It is a
control of its own - another native control than a `TextField`, with its own
handle, `Control<SearchField>`, and its own style, `Style<SearchField>()`.

Either field shows the button that empties it as `.showsClearButton(_:)`
says: the button follows the field's own on the Mac and iOS, and where the
platform's field always shows its own or has none, the control dictionary says
so. Only a `TextField` hides its words, `.isPassword(_:)`; what is searched for
is never hidden.

```swift
@State var query = ""

SearchField($query)
    .placeholder("Search notes")
    .onSubmitted {
        if query.isEmpty { query = "All notes" }
    }
```

A one-line field nothing sizes - a `TextField` in a row -
stands at least as wide as twenty digits and as its placeholder, in its own
font, on every platform; a width, a `.fill` column or an area given to it
stands instead.

A field's selection is one value, `TextSelection`: where it starts and how
many characters it holds, the caret alone where it holds none. Both count
characters as a reader sees them, on every platform. `.selection($selection)`
carries it both ways - the field shows each selection the state is written,
and writes back the one its user makes by the keyboard, the pointer or a
finger - and `.selection(_:)` with a value places it once:

```swift
struct NotePage: View {
    @State private var draft = "A note"
    @State private var selection = TextSelection()

    var body: some View {
        VStack {
            TextEditor($draft)
                .selection($selection)
            Text("\(selection.count) selected from \(selection.start)")
            Button("Select the lot") { selection = TextSelection(start: 0, count: .max) }
            Button("Go to end") { selection = TextSelection(start: draft.count) }
        }
    }
}
```

For example, select the single emoji between the two letters.

```swift
struct SelectedWord: View {
    @State private var draft = "A👩🏽‍💻B"
    @State private var range = TextSelection(start: 1, count: 1)

    var body: some View {
        TextEditor($draft).selection($range)
    }
}
```

Use `.selection` for two-way state. To hear only user changes on a
`TextField`, `TextEditor` or a `SearchField` in page content, use
`.onSelectionChanged`. It supplies the range even without a binding.
Use `policy:` when the handler awaits work. The native WinUI
search box has no selection API. A toolbar search exposes the query and
submission, so put the field in the page content when selection matters.

```swift
@State var draft = "A👩🏽‍💻B"
@State var selected = 0
TextEditor($draft).onSelectionChanged { range in selected = range.count }
```

A selection past the words' end is held to them, so `count: .max` selects to
the end. Typing updates the text before reporting the selection.
Setting the selection from the application sends no selection event.
`maximumLength` limits accepted content. Each input option has its own modifier.

| Modifier | On | Meaning |
| --- | --- | --- |
| `placeholder`, `placeholderColor` | every field | what an empty field says, and its color |
| `inputPurpose` | every field | what the text is for - `.plain`, `.text`, `.chat`, `.email`, `.numeric`, `.telephone`, `.url`, and for signing in `.username`, `.newPassword`, `.oneTimeCode` - which picks the keyboard the platform offers and what it fills the field in with |
| `isReadOnly` | every field | the text can be selected and copied but not changed, which is not the same as disabled |
| `isSpellCheckEnabled` | every field | whether the platform marks what it takes to be misspelled |
| `isTextPredictionEnabled` | every field | whether the platform offers the next word |
| `isPassword` | `TextField` | what is typed hides behind the platform's secure-entry marks |
| `submitLabel` | `TextField`, `SearchField` | the return key's caption - `.done`, `.go`, `.next`, `.search`, `.send`; what the key does is `.onSubmitted`, whatever it says. On a keyboard on the screen, `.done`, the platform's own, `.go` and `.search` take the keyboard down, `.next` hands it on to the next field, and `.send` leaves it up for the next message |
| `showsClearButton` | `TextField`, `SearchField` | whether the native button that empties the field shows, where the platform's field has one; a field saying nothing shows what its platform's field shows by itself |
| `stroke`, `lineWidth`, `shape` | every field | an outline of the application's own and the shape the field's ground and outline follow, in place of the platform's frame - as a button's box; AppKit's search field keeps its own |

```swift
@State var code = ""
@State var password = ""
@State var email = ""
@State var hidden = true
@State var done = 0

VStack {
    TextField($code)
        .placeholder("a serial number")
        .textCase(.uppercase)
        .isSpellCheckEnabled(false)
        .isTextPredictionEnabled(false)

    TextField($password)
        .placeholder("a password")
        .isPassword(hidden)
        .submitLabel(.done)

    TextField($email)
        .placeholder("an address, capped at 20")
        .inputPurpose(.email)
        .maximumLength(20)
        .onSubmitted { done += 1 }
}
```

A field whose return key says Next hands the keyboard on as it is submitted,
to the next field its page reads: in the order the page is written, across a
row and then down, past a field hidden or disabled. After the last field the
keyboard stays where it is. A desktop keyboard's Return does the same, though
it shows no caption:

```swift
@State var name = ""
@State var street = ""
@State var city = ""

VStack {
    TextField($name).placeholder("Name").submitLabel(.next)
    TextField($street).placeholder("Street").submitLabel(.next)
    TextField($city).placeholder("City").submitLabel(.done)
}
```

A sign-in form says what each field holds, and the platform fills it in: a
name it keeps, a strong password it makes and keeps for a new account, a code
it received by message. GNOME and WinUI keep nothing to fill a field in from;
there the fields take their keys and checking alone.

```swift
@State var name = ""
@State var password = ""
@State var code = ""

VStack {
    TextField($name).placeholder("Name").inputPurpose(.username)
    TextField($password).placeholder("New password").isPassword(true).inputPurpose(.newPassword)
    TextField($code).placeholder("Code").inputPurpose(.oneTimeCode)
}
```

Focus is not a Boolean command hidden in the description. When state needs to
observe it, use the `isFocused` feed. When an action needs to move it, use the
field's handle; see [A handle on a control](interaction-and-actions.md#a-handle-on-a-control). Where the
field holding the keyboard is not known - a Done button above a form of
several fields - `window.hideOnScreenKeyboard()` takes the focus off whatever
has it in the window. It answers a `Bool`: `true` when something was focused
and is not any more, `false` when the keyboard was already down, which is an
answer and not a failure:

```swift
@Environment(\.window) var window
@State var said = ""

Button("Close keyboard", policy: .ignoreWhileRunning) {
    said = try await window.hideOnScreenKeyboard()
        ? "Focus released"
        : "Nothing was focused"
}
```

## Choices and ranges

A picker requires its choices and selection when it is created. Its style
is written as `Style<Picker>()` without constructing a picker.

Choice controls follow the same binding rule:

```swift
@State var accepted = false
@State var level = 0.25
@State var size = "Medium"

VStack {
    Toggle("I accept the terms", isOn: $accepted)

    Slider($level)
        .minimum(0)
        .maximum(1)

    Picker(["Small", "Medium", "Large"], selection: $size)
}
```

A `Toggle` is an on/off setting in the form the platform gives one, or the
one its kind says - `.switch`, a switch that slides, `.checkbox`, a box that
is ticked, or `.button`, a button that stays pressed while it is on:

```swift
@State var wifi = true
@State var agreed = false
@State var bold = false

VStack {
    Toggle("Wi-Fi", isOn: $wifi)

    Toggle("I accept the terms", isOn: $agreed)
        .kind(.checkbox)

    Toggle("Bold", isOn: $bold)
        .kind(.button)
}
```

Unsaid - `.automatic` - it is the check box on the Mac and the Web, whose
forms tick boxes, and the switch on iOS, Android, Windows and GNOME, whose
settings slide; on a bar it is the bar's two-state button. Each form is another control, so another kind makes the
toggle anew, keeping its state and its words. A member one form does not
take - the Mac's switch keeps the user's accent color, not a tint - is
marked so in the toggle's page of the dictionary.

A toggle says the words it stands for in its initializer -
`Toggle("Wi-Fi", isOn: $wifi)`, or `Toggle($label, isOn: $wifi)` where the
words come from a state - and the words belong to the control: a tap on them
turns it, and assistive technology calls the control by them. A control's
words, a button's too, are said there and nowhere else. A check box's words
stand after its box; a switch's stand at its start and the switch at its end,
mirrored right to left. They take a text's look in every form - `textColor`,
`font` - and stand in the platform's own font where the toggle says none. A toggle's picture is its label's,
`Toggle(isOn: $locked) { Label("Lock", icon: .lock) }`, on and off alike unless
`.offIcon(_:)` says another for off: it
stands on its button, in a menu's entry and on a bar's item: the button shows
the picture of the state it stands in, beside its words or, said
`.shows(.iconOnly)`, alone. A switch and a check box show their words alone,
and a picture written on one is left out, which is said.
`.keyboardShortcut("r")` turns it from the keyboard while its window is in
front, as a click does, and `.shows(.iconOnly)` stands a switch's or a box's
control alone, its words out of sight still naming it to assistive technology.

```swift
import StateUI

struct Player: View {
    @State private var playing = false

    var body: some View {
        Toggle(isOn: $playing) { Label("Play", icon: .pause) }
            .offIcon(.play)
            .kind(.button)
            .shows(.iconOnly)
    }
}
```

A toggle's button stands in a box as a button does - `.background`,
`.stroke`, `.lineWidth`, `.shape` and the room inside it, `.padding` - and its
label places its picture as a button's does,
by `.iconSide`, `.iconSpacing` and `.iconSize`. A box the tree paints is the
button's face on and off: the platform's on look, filled in the toggle's tint,
stands only where nothing is painted, so a painted toggle shows its state by
the picture of each state, or by the look its style gives it while on. A
switch and a check box draw their own control and leave these out, which is
said.

```swift
import StateUI

struct Lock: View {
    @State private var locked = false

    var body: some View {
        Toggle(isOn: $locked) { Label("Lock", icon: .lock).iconSize(15) }
            .offIcon(.unlock)
            .kind(.button)
            .shows(.iconOnly)
            .background(.transparent)
            .shape(.roundedRectangle(5))
            .controlState(.on) { $0.background(.accent.opacity(0.2)) }
    }
}
```

A picker selects a value, not a place in its list: the state holds one of
the values - an application's own enum, a model - and each shows by the words
its `label:` closure gives it, its description unless one is given. The list can change
its order and the selection stays the value it was; a state that may hold
nothing is optional, and the placeholder shows while it is nil. A picker
offers its values as the platform's menu unless it says otherwise -
`.segmented`, a row of segments for a few short values, `.radio`, a radio
button for each, or `.tabBar`, the platform's bar of tabs:

```swift
enum Span: String, CaseIterable { case day = "Day", week = "Week", month = "Month" }

@State var span = Span.week
@State var plan: String? = nil

VStack {
    Picker(Span.allCases, selection: $span) { $0.rawValue }
        .kind(.segmented)

    Picker(["Free", "Team", "Business"], selection: $plan)
        .placeholder("Choose a plan")
        .kind(.radio)
}
```

Values with pictures show by a `Label` each, `icon: nil` for one with none. The
picker takes the words and the picture and
shows them its own way; `.shows(_:)` asks for one of the two, words out of
sight still naming the value to assistive technology:

```swift
enum Place: CaseIterable { case home, search, anywhere }

@State var place = Place.home

VStack {
    Picker(Place.allCases, selection: $place) { place in
        switch place {
        case .home: Label("Home", icon: .home)
        case .search: Label("Search", icon: .search)
        case .anywhere: Label("Anywhere", icon: nil)
        }
    }

    Picker(Place.allCases, selection: $place) { Label("\($0)", icon: .star) }
        .kind(.segmented)
        .shows(.iconOnly)
}
```

The closure is a plain one, handed a value and answering a `String` or a `Label`,
one of the two for the whole list: a `switch`, an `if/else` or a function by its
name; a value left without an answer does not compile. Words from a state are a
label's too, `Label($title, icon: nil)`. Whatever else is written on that label is
left out, which is said. Where a
platform draws one of the two alone - a segment on an iPhone holds words or a
picture - `.shows(.iconOnly)` asks for the picture. A browser's own list holds
words alone.

`.kind(.tabBar)` stands the bar of tabs a tabbed view has by itself, wherever
the picker does. Over a page's rows it floats at the foot, the rows running
under it:

```swift
enum Shelf: CaseIterable { case books, films }

struct Library: View {
    @State private var shelf = Shelf.books

    var body: some View {
        ItemsView(1...60) { Text("\(shelf) \($0)") }
            .ignoresSafeArea(.bottom)
            .safeAreaInset(edge: .bottom) {
                Picker(Shelf.allCases, selection: $shelf) { shelf in
                    switch shelf {
                    case .books: Label("Books", icon: .star)
                    case .films: Label("Films", icon: .play)
                    }
                }
                .kind(.tabBar)
                .margin(horizontal: 16, vertical: 8)
            }
    }
}
```

The bar looks like a tabbed view's and means something else:

| | `Picker` as `.tabBar` | `TabView` |
| --- | --- | --- |
| Selects | a value of the application's | one of its pages |
| Shows pages | none: the page around it reads the state | one for each tab, each kept as it was left |
| Holds navigation | none | a stack and a path in a tab |
| Stands | in any layout, at any size | as a page's or a window's arrangement |

[Picker](../controls/Picker.md) says the whole of its use: its values, its forms, what
hears it, its list, menus and bars. Filter or switch what one page shows with a picker; give the parts of an
application a [`TabView`](navigation-and-presentation.md#tabs).

The application owns the selected value: one choice of several is a picker,
offered as radio buttons where `.radio` says so, and the one state holding its
selection. `.onSelectionChanged` hears the user's selection after the state's
write, and its handler reads the value from the state. If the handler
restores the previous value, the picker shows that value again. Choosing
an equal value at another position sends no event. The first matching
position stays selected. Range bounds are semantic constraints and are
not animated presentation values.

For a menu picker, observe closing separately from selection. Closing the
list can leave the selected value unchanged.

```swift
@State var size = "Medium"
@State var closes = 0
VStack {
    Picker(["Small", "Medium", "Large"], selection: $size).onClosed { closes += 1 }
    Text("Closed \(closes) times")
}
```

## Activity and progress

`Spinner` turns while work with no measurable length runs; `ProgressBar`
says how far along measurable work is:

```swift
@State var loading = true
@State var done = 3.0

VStack {
    Spinner($loading)
        .height(48)

    Toggle("Working", isOn: $loading)

    ProgressBar(done / 5)
        .height(8)

    Stepper($done)
        .minimum(0)
        .maximum(5)
        .step(1)
}
```

`isAnimating`, the spinner's one property, says whether it turns. A still
spinner shows nothing and keeps its room, so `Spinner($loading)` shows it only
while the work runs and nothing around it moves when it stops. `progress` is a fraction from 0 to 1, not a
percentage or a count: work counted in steps divides by their total itself, and
the host clamps a value outside that range. It is the bar's purpose value, so
its initializer alone takes it, in two forms: `ProgressBar(0.4)` sets it, and
`ProgressBar($done)` carries a state the host animates to each new value;
`Spinner($loading)` carries one it sets as it stands. Both
take `.tint`. Nothing about either is the user's to change, so neither reports
anything back.

A stepper shows only its steps. A state sent far - `$done.motionChannel?.move(to: 5)`
- travels smoothly underneath, and the stepper shows each step of where it is
headed on the way, never a number between two; at rest it shows the value
itself.

## Dates and times

A `DatePicker` edits a day and a `TimePicker` a time of day:

```swift
@State var date = LocalDate(year: 2026, month: 9, day: 13)
@State var time = LocalTime(hour: 9, minute: 30)

VStack {
    DatePicker($date)
    TimePicker($time)
}
```

`LocalDate` is a calendar day and `LocalTime` a time of day, neither of them
in any time zone: the value picked is the value kept, wherever the device goes.
Which type to keep, and which module to import for it, is one table in
[Foundation boundary](../concepts/environment.md#foundation-boundary).

A `LocalDateTime` is both at once. Each picker edits its own half and leaves
the other as it stands:

```swift
import StateUI
import StateUIFoundation

struct Visit: Codable, Equatable, Sendable {
    var startsAt: LocalDateTime
    var timeZone: TimeZoneName
}

struct VisitEditor: View {
    @Binding var visit: Visit

    var body: some View {
        VStack {
            DatePicker($visit.startsAt.date)
            TimePicker($visit.startsAt.time)
        }
    }
}
```

### One moment in two pickers

A meeting is one moment for everybody who joins it, and its type is
Foundation's `Date`. Hand the same `Date` to both pickers. The model needs no
field for the day and none for the hour, and knows nothing of StateUI:

```swift
import Foundation
import StateUI

struct Appointment: Codable, Sendable {
    var startsAt: Date
}

struct AppointmentEditor: View {
    @State private var appointment = Appointment(startsAt: Date())

    var body: some View {
        VStack {
            DatePicker($appointment.startsAt)
            TimePicker($appointment.startsAt)
        }
    }
}
```

The two show the day and the time of day the moment falls at in the device's
time zone. Each writes the one `Date`:

- **A day picked keeps the time of day,** to the fraction of a second, and a
  time picked keeps the day. A field that sets hours and minutes keeps the
  seconds too; the Web's shows the seconds where the moment has some, and sets
  them.
- **Two picks in a row both land.** The second goes into the moment the first
  made, whether or not anything was drawn between.
- **Each picker's event is its own user's choice.** `.onDateChanged` hands on a
  `LocalDate` and `.onTimeChanged` a `LocalTime`, after the moment is written.
  The other picker follows and says nothing, and so do both when the program
  writes the moment.
- **The device's zone changed moves the pickers, not the moment.** They show it
  in the new zone, and no event is called. macOS, iOS and Android say so at
  once; on Windows, on Linux and in a browser the pickers follow as the
  application comes back to the front.
- **The moment may live in a class.** `DatePicker($model.startsAt)` edits an
  `@Observable` model's property, through its setter.

Where clocks are turned, a time of day may not exist, or may come twice:

| Picked | What happens |
|---|---|
| A time the clock skips that day - 02:30 in Warsaw on 29 March 2026 | Refused: the moment stands, the picker goes back to what it showed, no event is called, and the log says why |
| A time it shows twice - 02:30 there on 25 October 2026 | The one at the same distance from UTC as the moment had; where neither is, the earlier |
| The day or the time it already shows | Nothing moves, in a repeated hour either |

An application that wants to say more than the picker's going back asks before
it lets the user leave the page: the moment it holds is always a real one.
`.minimum` and `.maximum` take a `LocalDate`, on a picker of a `Date` too.
`DatePicker(appointment.startsAt)`, with no `$`, shows a moment and writes
nothing.

## Colors

A `ColorPicker` is a well showing a color, which the user opens to choose
another in the platform's own picker:

```swift
@State var tint = Color.steelBlue

VStack {
    ColorPicker($tint)
        .choosesOpacity(true)
        .onColorChanged { print("Chose \($0)") }
    Rectangle()
        .fill($tint)
        .height(80)
}
```

The host carries the color on a channel, as it carries a fill or a
background, so one state takes what the user chooses and paints whatever
wears it, with no render. Every change the user makes in the picker is heard,
as a slider's drag is; a color the program writes moves the well and is heard
by nobody. The color is opaque unless `choosesOpacity` is true, and then only
where the platform's picker offers opacity - a browser's color input offers
none. Android has no color picker of its own, so the element is not planned
there: an application for Android offers its own choice, a `Picker` of named
colors, say.

## Images and media providers

`ImageSource` is one of three pictures: a file among the application's
resources, written as its name - a file named `name_dark.png` beside it is
drawn in its place while the dark theme is in force; one of the platform's
own icons, written as a member (`.share`); or a picture's
encoded bytes. An `Image` and a `Label` consume it without exposing a
platform image type.

An icon is chosen by its meaning from a closed set - the members of
`ImageSource`, listed by `ImageSource.platformIcons` - and each host draws
it as its platform draws its own - an SF Symbol, a Material Symbol on Android,
a Segoe Fluent Icons glyph, the GTK theme's symbolic icon - in the color of
what holds it, or in an image's `tint`, at the platform's icon size where
nothing gives it room; a picture of the application's keeps its own colors
under a tint. A `Label`'s `textColor` colors its icon as its words, as a
button's colors its icon. Bytes
are a picture encoded whole - a PNG or a JPEG the application downloaded or
made - shown at one pixel a point:

```swift
let downloaded: [UInt8] = []

Image(.star)
    .width(24)
    .height(24)
    .tint(.orange)

Button {} label: {
    Label("Share", icon: .share)
}

Image(.bytes(downloaded))
```

A picture with frames - a GIF or an animated WebP among the application's
files - runs them, and `isAnimating(false)` stands it on the frame it
reached; a state runs and stands it as it changes. A still picture has none
to run. GTK shows a picture's first frame whatever is written, and
`device.honors(ImageContract.isAnimating)` is false there:

```swift
struct Turning: View {
    @State private var playing = true

    var body: some View {
        Image("dots_turning.gif")
            .isAnimating($playing)
    }
}
```

A button's picture is its label's, beside its words, placed by `iconSide` and
set apart by `iconSpacing` - with `iconSize` the members of
`IconPlacementElementContract`, where any element
standing a picture beside its words has where it stands and how large. A style
says them for every button, `Style<Button>().iconSize(20)`, and the picture too,
`Style<Link>().icon(.link)`: a button of words alone wears it, and one whose
label says a picture, or none by `icon: nil`, keeps to that. A
button standing for its picture alone keeps its
words and leaves them out of sight with `shows(.iconOnly)` - they still name it
to a screen reader:

```swift
Button {} label: {
    Label("Delete", icon: "trash.png")
}
.shows(.iconOnly)

Button {} label: {
    Label("Surprise me", icon: "nav_surprise.png").iconSide(.start).iconSpacing(8)
}
```

`.automatic`, the default, reads as `.start` on a page: the side a line of text
starts from, so the icon follows the layout direction. A button showing its picture alone is the same
control as one with words beside it - the same outline, shape and pressed
state - with `contentMode` for how its picture fills it. `shows` says which
of its words and picture show: `.automatic`, as unsaid - its words beside its
picture among views, its picture alone on a bar - `.textAndIcon`, `.textOnly`
or `.iconOnly`; it takes a state too, `.shows($shown)`. A button with no
picture shows its words whatever it says.

`iconSize` stands the icon in a square that many points across, alone or
beside the words: a platform's glyph is drawn to fit it and a picture is
fitted in it as `contentMode` says, whatever room the button is given; the
button is that square and its padding. Android's and the Web's glyphs keep
to the middle 20 of their 24, so there the square holds that middle and the
glyph's margin stands past it - a glyph as large in its square as on the other
platforms. An `Image` of a platform icon with a written side holds it the
same way, in the square the icon is fitted in, so a tab's picture and a
button's icon of one size stand alike; an image at the icon's own size keeps
its whole drawing. Unset,
each platform sizes the icon itself - a picture alone fills the button on
some, stands at its own size on others - so a row of tools wanting one size
on every platform writes it:

```swift
Button {} label: {
    Label("Save", icon: .download).iconSize(14)
}
.shows(.iconOnly)
```

## A place in a sequence

`PositionDots` is a row of dots saying how many there are and which one
is current - the dots under a run of cards, the steps of a short sequence.
Both are what it is made of, each a value or a state:

```swift
@State var step = 0

VStack {
    PositionDots(count: 4, position: step)
        .currentDotColor(.cornflowerBlue)

    Button("Next") { step = (step + 1) % 4 }
}
```

StateUI composes it of rectangles in a row, so it looks and behaves the same
on every platform. `dotSize` sets how big each dot is and `spacing` how far
apart the marks stand - the dots' size, until `spacing` says. `maximumVisible`
caps the dots, the current one kept among them; the row of a single item is
hidden unless `hidesForSingleItem(false)` asks for it - counted among the items,
so twelve under `maximumVisible(1)` still show their one dot;
`dotShape(.square)` draws squares - a `DotShape`, `.circle` unless said. Given items,
`PositionDots(items, position: shown) { … }` shows each item's own mark, as
many as the items, the current one whole and the others faded. Its look is written on it: being StateUI's own
composition, it takes no `Style`.

## Links

A link requires its words and address when it is created. Its style is
written as `Style<Link>()` without constructing a link.

A `Link` is words that open an address - a page, a mail, a call - in the
application the system gives it, as `application.launch` does:

```swift
@State var help = "https://www.swift.org"

VStack {
    Link("Terms of use", address: "https://www.swift.org/legal")
    Link("Write to us", address: "mailto:hello@example.com")
    Link($help, address: $help)
        .onClicked { print("Help opened") }
}
```

It stands as the platform's own link where it has one, and as a button drawn
as a link elsewhere: in the platform's link color unless `textColor` gives
another, named to a screen reader by its words, and called a link where the
platform's accessibility has the role - Android's has none. StateUI
opens the address as the user chooses the link, before its `onClicked`
handlers run, so a handler only does what else the click means; an address
naming no scheme - an empty one among them - opens nothing on any platform,
on a page, in a menu or on a bar, and one the platform will not open opens
nothing either; the click is heard still. Given a binding, the link takes its
words, its address, or both from their states as they change, with no render. A link stands at its
words' size at the start of its slot - read and clicked on its words, as
every platform's own link is - where another view fills it; it fills or
centers as any view does when told, `.alignment(horizontal: .center)`.

A link is a button holding an address, so it takes what a button's words and
box take - `font`, a picture beside its words by its `Label`, `padding`, a
`shape` and a `stroke`, a `keyboardShortcut`, its look while it is pressed -
and nothing of a button's menu or its role in a window, which do not compile
on it. A link is always the platform's link and a button its button: a link
in a box, or an action as its words alone, is painted - and a keyed style
paints it once for the whole application. A keyed style stands in place of
the type's own, so a button worn by `.wordsAlone` takes none of the states an
application's `Style<Button>()` gives every other button; say its own, as
below. A link written where a button stood is another control, made anew.

```swift
extension StyleKey where Target == Link {
    static let boxed = StyleKey("Boxed")
}

extension StyleKey where Target == Button {
    static let wordsAlone = StyleKey("WordsAlone")
}

@MainActor
enum LinkStyles {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<Link>(.boxed)
                .background(.steelBlue)
                .textColor(.white)
                .shape(.capsule)
                .padding(horizontal: 14, vertical: 6)
            Style<Button>(.wordsAlone)
                .background(.transparent)
                .lineWidth(0)
                .padding(0)
                .textColor(.accent)
                .controlState(.disabled) { $0.opacity(0.4) }
        }
    }
}

struct Account: View {
    @State private var resets = 0

    var body: some View {
        VStack {
            Link("Open on GitHub", address: "https://github.com")
                .style(.boxed)
            Link(address: "https://www.swift.org/documentation") { Label("Documentation", icon: .link) }
                .font(.weight(.semibold))
            Button("Forgot password?") { resets += 1 }
                .style(.wordsAlone)
                .alignment(horizontal: .start)
        }
    }
}
```

A host knows a link's address. On the Web a link is the page's own
`<a href>`, so the browser opens it in a new tab, copies its address and
shows it as the pointer passes; a link that cannot be chosen keeps no
address.

## Web content

`WebView` puts a page of the web in the tree: one fetched from an address, or
a document written in place:

```swift
WebView("https://example.com")
```

A document written in place shows without the network. Its relative links
resolve against the address given beside it, where one is:

```swift
WebView(html: "<h1>Offline</h1><p>Written in place.</p>")
```

A document given no address travels as an address of its own, which on
Android holds at most 2 MB: give a larger document an address beside it.

The web content scrolls itself, so give it room of its own - a Grid row, or a
page without a scroller - rather than a place inside a ScrollView.

What the view is told to do is an act called through its handle; whether there
is a page behind and ahead arrives in a binding:

```swift
@State var browser = Control<WebView>()
@State var canGoBack = false
@State var title = ""

Grid {
    HStack {
        Button("Back", policy: .ignoreWhileRunning) { try await browser.goBack() }
            .isEnabled(canGoBack)
        Button("Reload", policy: .ignoreWhileRunning) { try await browser.reload() }
        Button("Title?", policy: .ignoreWhileRunning) { title = try await browser.evaluateJavaScript("document.title") }
    }
    WebView("https://example.com")
        .canGoBack(into: $canGoBack)
        .control(browser)
        .gridRow(1)
}
.rows(.automatic, .fill)
```

A script answers what it evaluated to as text: words as they are, a number as
it is written, anything else as JSON, and an empty string for no value. A
navigation is heard as it starts, a `WebNavigation` with why - a new page, back, forward, the
page again - and as it ends, a `WebNavigationEnd` with how; the web process ending under the view
is heard too, and `reload()` brings the page back:

```swift
@State var status = "nothing has loaded yet"

WebView("https://example.com")
    .onNavigating { navigation in status = "going to \(navigation.address)" }
    .onNavigated { navigated in status = "\(navigated.result): \(navigated.address)" }
    .onProcessTerminated { status = "the page's process ended" }
```

| Host | The web view |
| --- | --- |
| AppKit | WebKit's `WKWebView` |
| UIKit | WebKit's `WKWebView` |
| Android Views | Android's `WebView` |
| WinUI 3 | WinUI's `WebView2`, over the system's WebView2 runtime - a backend |
| GTK 4 | WebKitGTK 6.0's `WebKitWebView` - a backend |
| Web | the browser's own `<iframe>`, which cannot observe a cross-origin page's navigation or set a user agent |

Where the web engine is a library the platform does not ship with its
toolkit - WebKitGTK, WebView2's runtime - the web view's realization is a
backend, a package of its own in `lib/Backends`, so an application that
shows no web page links no engine. An application showing one depends on it
from that head and registers it before the host runs. A package reached by its
path is known by its folder's name, `WebView.<Host>`, so the dependency gives it
the name the head's product refers to, as the Gallery's GTK and WinUI heads do:

```text
Platforms/<Host>/Package.swift                                                            for GTK or WinUI
  dependencies:  .package(name: "StateUIWebView<Host>", path: "<StateUI>/lib/Backends/WebView.<Host>")
  the head:      .product(name: "StateUIWebView<Host>", package: "StateUIWebView<Host>")

Platforms/<Host>/main.swift
  <Host>WebViewBackend.register()         before the host runs - GTKWebViewBackend, WinUIWebViewBackend
```

## Maps

`Map` shows the platform's own map of the world: MapKit's on macOS, iOS and
iPadOS. Where the platform has no map of its own - Android, Windows, Linux,
the Web - the application registers the one it chooses with the host, with the
provider and the key that map needs ([Children a control
draws](../hosts/gtk.md#children-a-control-draws), on each host's page); the
platform matrix marks it 🧩 there.

A map opens on the region its initializer gives: a center and a radius in
meters, the circle the map shows whole whatever its proportions. Its markers are
its children, and a tap is heard where it fell - on the map itself, on a marker,
or on a marker's details:

```swift
@State var said = "tap the map or a marker"

Map(region: MapRegion(center: MapLocation(latitude: 50.0617, longitude: 19.9373), radiusMeters: 1500))
    .imagery(.hybrid)
    .markers {
        MapMarker("Wawel Castle", at: MapLocation(latitude: 50.0540, longitude: 19.9354))
            .subtitle("Wawel 5")
            .meaning(.place)
            .onSelected { said = "the castle" }
            .onDetailsClicked { said = "the castle's details" }
    }
    .onLocationClicked { place in said = "\(place.latitude), \(place.longitude)" }
    .height(300)
```

A map's markers are written as statements, which a `MapMarkerBuilder` collects.
Markers drawn from data are each given an id - `places.map { MapMarker(at: $0.location).id($0.name) }`
- so a marker put before them leaves the others themselves, each marker and
its open callout where it stood; without one a marker is matched by its position.

The user pans and zooms the map as the platform lets them, and
`isScrollEnabled` and `isZoomEnabled` say whether they may. The region in the
initializer is where the map opens; moving it later is an act through its
handle, which slides the map there:

```swift
@State var map = Control<Map>()

Button("Kraków", policy: .cancelPrevious) {
    try await map.show(MapRegion(center: MapLocation(latitude: 50.06, longitude: 19.94), radiusMeters: 2000))
}
```

`showsUserLocation(true)` draws the user's own position. The platform asks
the user, once, for leave to know it, in words the application gives in its
head's property list: `NSLocationWhenInUseUsageDescription` in
`Platforms/UIKit/Info.plist` on iOS and iPadOS, `NSLocationUsageDescription`
in the Mac application's. Without them the position is never drawn.

## Collections

### Observe the viewport

`onVisibleItemsChanged` reports IDs in data order, excluding headers, footers
and rows prepared beyond the viewport. `preservesScrollPosition(true)` asks
the list to keep the first visible item at its leading offset when the
records change. The default is off. If the record disappears, the list
looks for a surviving successor, then a predecessor. An explicit scroll
takes priority. Verify the resulting offset on your target platform,
particularly when rows change height.

```swift
struct History: View {
    @State private var first = 100
    @State private var visible: [Int] = []

    var body: some View {
        VStack {
            Button("Earlier") { first -= 50 }
            Text("Visible: \(visible.count)")
            ItemsView(first..<200) { id in
                Text("Message \(id)").height(44)
            }
            .onVisibleItemsChanged { visible = $0 }
            .preservesScrollPosition(true)
            .height(320)
        }
    }
}
```

`ItemsView` shows items with the platform's own collection. StateUI says
which items there are and builds an item as the platform's collection comes
near it - the items around those the platform holds in its cells;
the platform scrolls, reuses its cells, shows the user's selection and tells
assistive technology about the items:

```swift
struct Contact: Hashable {
    let name: String
    let phone: String
}

struct ContactsPage: View {
    @State private var selected: String?
    @State private var list = Control<ItemsView<String>>()

    let contacts: [Contact]

    var body: some View {
        Grid {
            ItemsView(contacts, id: \.name) { contact in
                VStack {
                    Text(contact.name).font(.weight(.bold))
                    Text(contact.phone)
                }
                .padding(horizontal: 14, vertical: 10)
            }
            .selection($selected)
            .onItemActivated { name in selected = name }
            .control(list)
            .gridRow(0)

            if let first = contacts.first {
                Button("Back to the top", policy: .cancelPrevious) { try await list.scroll(to: first.name, alignment: .start) }
                    .gridRow(1)
            }
        }
        .rows(.fill, .automatic)
    }
}
```

An item is known by its value, independently of its description. Each value
stands once in a list, and two values that describe alike are still two
items. The list keeps the host token assigned to each value while it stays. Each item is a view of its own: a state it reads
builds that item alone, and a state it declares lives while the item stays
near what the platform holds. The binding given to `.selection` says how many the
user may select - an optional for one, a `Set` for many - and the user's
selection lands on it, while a value the application writes is shown and
reported to nobody. `.onSelectionChanged` hears the user's selection after the
write, and its handler reads it from the state. `.onItemActivated` hears an item opened: a tap on a
phone, a click on a desktop - once for a double-click - and Return on the
selected item of a list selecting one. On an iPad with a hardware keyboard,
Up and Down move the selection and Return opens the selected item.
In a list selecting many a click
changes the selection and opens nothing. Beside a window's main action,
Return goes to the list holding the keyboard first, but on a Mac, where the
main action takes it, as Mac applications do. The list's handle,
`Control<ItemsView<ID>>`, scrolls it to an item by an identity of the list's
own type.

`.layout` lays the items `.list(spacing:)` one under another,
`.row(spacing:)` one beside another, scrolled across, or
`.grid(minimumItemWidth:spacing:)` in as many columns as the width holds.
An item is as tall as it asks in a list and as wide as it asks in a row; a
size written on its view is kept. A list has no height of its own, nor in a
row a width: give it one, or a row of a grid that fills. A list with items that stands with no
room once its page settles says so in the log, once, under
`Complaint.Code.emptyViewport` - with its size, its parent and why. A list
folded to nought by its own `.height(0)` says nothing, and neither does one in
a split view's pane the user dragged shut.

`ItemsView(sections:)` takes `ItemsSection`s, each known by its `.id` and each
with a `.header` and a `.footer`; `.header` and `.footer` on the list stand
before and after everything. An item's value stands once in the whole list,
whatever section holds it: a selection, an activation and `scroll(to:)` name the
item alone, and an item moved to another section is the same item. Where one
thing shows in two sections - a favorite among all the contacts - give each
row its own id, the section's and the thing's together.
`.onEndReached(within:)` hears the user come within so many items of the
end - once, until they scroll away or items come or go; written
more than once, every handler hears it within the farthest distance named - and
`.emptyView` stands in the list's place while it has no items.

### Pull to refresh

A list or a scroller the user pulls down for what is new offers the
platform's own pull and spinner once it hears the pull:

```swift
struct InboxPage: View {
    @State private var mail = ["Welcome"]
    @State private var fetched = 0
    @State private var refreshing = false

    var body: some View {
        ItemsView(mail) { Text($0).padding(12) }
            .isRefreshing($refreshing)
            .onRefreshRequested(policy: .ignoreWhileRunning) {
                defer { refreshing = false }
                try await Task.sleep(for: .seconds(1))
                fetched += 1
                mail.insert("Fresh \(fetched)", at: 0)
            }
    }
}
```

`isRefreshing` carries the spinner both ways: the user's pull writes true
into the state before `onRefreshRequested` runs, and the application writes
false once what it shows is fresh - or true, to show a refresh it began
itself, which runs no handler. Without it the spinner a pull shows goes at
once. `.isRefreshEnabled(false)` withholds the pull while there is nothing to
refresh. An empty list keeps its pull: its empty view stands in a scroller
that offers it. The pull is the platform's - UIKit's refresh control,
Android's swipe to refresh, WinUI's refresh container on a scroller; AppKit,
GTK and the web offer none, and there a refresh is the application's command,
a button or a menu item that sets `isRefreshing` itself.

## Choosing a control

Prefer the smallest accepted native primitive that expresses the behavior.
Compose richer application controls as `View`s. Add a base control only
when the capability has one coherent meaning across target toolkits or belongs
to a clearly optional provider package.
