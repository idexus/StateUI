<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ToolbarSearchField

The search on a bar - what a `SearchField` written in `.toolbar { }` or a `Toolbar` is - standing on the bar it is written on, as its platform stands a bar's search.

```swift
@State var query = ""

Text("Results for \(query)")
    .toolbar {
        SearchField($query).placeholder("Search notes")
    }
```

## A search on the bar

A `SearchField` in a page's toolbar is where the platform searches: under the title, in the title bar, or as a
magnifier that opens. `.toolbar(.searchEdge)` chooses the bar for it, an iPhone's foot and the top elsewhere:

```swift
struct Notes: View {
    @State private var query = ""
    private let titles = ["Groceries", "Trip", "Ideas"]

    private var found: [String] {
        query.isEmpty ? titles : titles.filter { $0.lowercased().contains(query.lowercased()) }
    }

    var body: some View {
        ItemsView(found) { Text($0).padding(12) }
            .emptyView { Text("Nothing about \(query)") }
            .pageTitle("Notes")
            .toolbar(.searchEdge) {
                SearchField($query).placeholder("Search notes")
            }
    }
}
```

The typing lands on the state, and the page reading it follows. `.onSubmitted` hears Return.
Use `.isFocused(into: $searching)` to react before the first letter and when the field
gives up the keyboard. Clearing the text alone keeps the search active.
A `Control<SearchField>` pinned with `.control(field)` can ask the field for focus
or give it up. Check the result of `focus()` when the platform folds the field.

`.collapses(.always)` starts an empty search as a magnifier even on a wide bar.
Open it and type a few letters. Deleting the last letter keeps the field ready for the next one.

- Click or tap outside the search to end editing. An empty field returns to its magnifier.
  A query stays visible and keeps filtering. This works with a hardware keyboard too.
- Use the search's Close action or press Escape while editing to clear the filter and end editing.
  A field that normally fits on the bar stays in place. A collapsed one returns to its magnifier.
- A native text clear button can empty the field while you keep typing. Use focus to track editing
  and the query to filter results.

A saved query opens the field without requesting the keyboard. Moving the search to another
bar or returning to its page keeps the filter visible. Use the same binding on both bars.
While an input method is composing text, it handles Escape first.

A page has one search on its bars; a second is left out. The field's look and its button that empties it are the bar's.
Typing heard by `.onTextChanged` keeps the field off the bar: follow the state instead
([SearchField](SearchField.md)).

## On each host

Layer: `adaptive`. Every base host presents it by its platform's conventions, keeping StateUI's state contract.

Inherits: [AutomationElement](tiers/AutomationElement.md) · [PlaceholderElement](tiers/PlaceholderElement.md) · [TextElement](tiers/TextElement.md) · [EnabledElement](tiers/EnabledElement.md) · [SubmitElement](tiers/SubmitElement.md) · [FocusElement](tiers/FocusElement.md)

| Mark | Meaning |
| :---: | --- |
| ✅ | Proven by every test of it that ran on that host. |
| ☑️ | Proven, the host recording what is missing. |
| ✓ | Proven only through the host's own entry or record, not the toolkit's; it counts as met. |
| – | Never on that host's family, which meets the contract there. |
| 🧩 | Left to the application, which registers its own control for it with that host. |
| ❌ | A test of it failed. |
| ◐ | Some of its tests proved it, another could not run or read. |
| · | The driver cannot yet do or read what its test needs. |
| ⏸ | Its test waits on a member the host does not realize. |
| ⌛ | Said at another revision of its family than it stands at. |
| empty | Not realized, or no run - the note says which. |

See [the dictionary](README.md) for how a mark is given.

<table>
<thead><tr><th>Host</th><th>Created</th><th>Members (10)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>9 ✅ · 1 –</td><td><code>NSSearchToolbarItem</code> at the bar's end, which AppKit keeps in sight as the other items go behind its overflow; an <code>NSSearchField</code> on the strip at the page's foot</td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>10 ✅</td><td>the navigation item's <code>UISearchController</code>, on its bar or among a phone's <code>toolbarItems</code>; its <code>UISearchBar</code> in another <code>UIToolbar</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Android Views</td><td align="center">✅</td><td>10 ✅</td><td>the search field as the <code>Toolbar</code>'s collapsible action view, behind a magnifier</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>8 ✅ · 1 ✓ · 1 –</td><td><code>AutoSuggestBox</code> in the <code>TitleBar</code>'s content, or between a foot's <code>CommandBar</code>s</td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>8 ✅ · 2 –</td><td>a search <code>GtkToggleButton</code> in the <code>AdwHeaderBar</code> revealing a <code>GtkSearchBar</code> with its <code>GtkSearchEntry</code>; the entry in a <code>GtkActionBar</code> at the page's foot</td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>10 ✅</td><td><code>&lt;input type="search"&gt;</code> at the end of the window's bar, or in the free room of a strip</td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Menus/ToolbarSearchFieldContract.swift`.

## ToolbarSearchField's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `collapses` | `.collapses(_:)` | `SearchCollapse`: `.always`, `.automatic` | When it stands as its magnifier alone. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>collapses</code></td><td>property</td><td><code>SearchCollapse</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">WinUI 3: only through the host's own: read the bar a search stands on: the search the host's bar holds and the actions it drew, WinUI saying only that its box is loaded</td></tr></tbody>
</table>

## From [AutomationElement](tiers/AutomationElement.md)

What an element the platform's automation meets has - a drawn element, a menu's entry or a bar's item, an arrangement of pages: the name automation finds it by.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityIdentifier</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">GTK 4: GTK 4 tells assistive technology no identifier before 4.22, and from 4.22 only a GtkBuilder file's id, which no public call sets on a widget made in code.</td></tr></tbody>
</table>

## From [PlaceholderElement](tiers/PlaceholderElement.md)

The words an element shows while it holds nothing: a field while it is empty, a picker while nothing is selected.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>placeholder</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>

## From [TextElement](tiers/TextElement.md)

The words an element shows: a control's caption, a text's or a field's words, a menu's caption and its items', a bar's label.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>text</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>

## From [EnabledElement](tiers/EnabledElement.md)

Whether the user's hand reaches an element: a view, a menu, an entry in one, a toolbar's group.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>isEnabled</code></td><td>property</td><td><code>Bool</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>

## From [SubmitElement](tiers/SubmitElement.md)

What a field the user submits holds and reports: the word its key shows, and the submission.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>onSubmitted</code> (<code>submitted</code>)</td><td>event</td><td></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>submitLabel</code></td><td>property</td><td><code>SubmitLabel</code></td><td>adaptive</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: A Mac has no keyboard on the screen whose return key says anything, and the bar's search hands it to no next field.<br>WinUI 3: WinUI gives a search box no word for the return key of the keyboard on the screen, and the bar's search hands it to no next field.<br>GTK 4: GTK gives an entry no word for the return key of a keyboard on the screen, and the bar's search hands it to no next field.</td></tr></tbody>
</table>

## From [FocusElement](tiers/FocusElement.md)

An element that takes the keyboard focus itself - a field, a button, a list - and so holds the keyboard.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td><code>focus</code></td><td>act</td><td><code>() -&gt; Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>isFocusedChanged</code></td><td>event</td><td><code>Bool</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
<tbody><tr></tr><tr><td><code>unfocus</code></td><td>act</td><td><code>() -&gt; Void</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr></tbody>
</table>
