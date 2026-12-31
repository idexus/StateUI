<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ColorPicker

A well showing a color, which the user opens to choose another in the platform's own picker.

```swift
@State var tint = Color.steelBlue

ColorPicker($tint)
```

## The color

The well shows a color and opens the platform's own picker. One state takes what the user chooses and paints whatever
wears it, with nothing built again:

```swift
@State var accent = Color.steelBlue

VStack {
    ColorPicker($accent)
        .accessibilityLabel("Accent")
    Rectangle()
        .fill($accent)
        .cornerRadius(8)
        .height(60)
}
.spacing(12)
```

`.choosesOpacity(true)` lets the user choose how clear it is; without it every color is opaque.

## Hearing the user

`.onColorChanged` hears each change made in the picker, as a slider's drag is heard, and nothing the application writes:

```swift
@State var ink = Color.black
@State var recent: [Color] = []

VStack {
    ColorPicker($ink)
        .onColorChanged { color in recent = Array(([color] + recent).prefix(5)) }
    HStack {
        ForEach(0..<recent.count) { index in
            Rectangle().fill(recent[index]).width(24).height(24)
        }
    }
    .spacing(4)
}
```

## Where platforms differ

- Android has no color picker: a `ColorPicker` shows *Android: unsupported ColorPicker* in red there. Offer named
  colors instead, on Android or everywhere:

```swift
enum Ink: String, CaseIterable {
    case black = "Black", blue = "Blue", red = "Red"

    var color: Color {
        switch self {
        case .black: .black
        case .blue: .steelBlue
        case .red: .firebrick
        }
    }
}

@State var ink = Ink.black

HStack {
    Picker(Ink.allCases, selection: $ink) { $0.rawValue }
    Rectangle().fill(ink.color).width(24).height(24)
}
.spacing(8)
```

- A browser's picker chooses no opacity: every color is opaque there.

## On each host

Layer: `native`. Every base host presents it with its native toolkit.

Inherits: [AutomationElement](tiers/AutomationElement.md) · [VisualElement](tiers/VisualElement.md) · [View](tiers/View.md) · [StyledElement](tiers/StyledElement.md) · [BackgroundElement](tiers/BackgroundElement.md) · [EnabledElement](tiers/EnabledElement.md) · [HoverElement](tiers/HoverElement.md) · [LanguageElement](tiers/LanguageElement.md) · [FocusElement](tiers/FocusElement.md)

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
<thead><tr><th>Host</th><th>Created</th><th>Members (89)</th><th>Realization</th></tr></thead>
<tbody><tr></tr><tr><td>AppKit</td><td align="center">✅</td><td>45 ✅ · 3 ☑️ · 39 ✓ · 2 –</td><td><code>NSColorWell</code> opening the color panel</td></tr></tbody>
<tbody><tr></tr><tr><td>UIKit</td><td align="center">✅</td><td>42 ✅ · 3 ☑️ · 38 ✓ · 6 –</td><td><code>UIColorWell</code> opening <code>UIColorPickerViewController</code></td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2">Android Views</td><td align="center">–</td><td>89 –</td><td>no honest native counterpart</td></tr>
<tr><td colspan="3">Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td>WinUI 3</td><td align="center">✅</td><td>50 ✅ · 2 ☑️ · 31 ✓ · 6 –</td><td><code>DropDownButton</code> showing the color, its <code>Flyout</code> a <code>ColorPicker</code></td></tr></tbody>
<tbody><tr></tr><tr><td>GTK 4</td><td align="center">✅</td><td>56 ✅ · 3 ☑️ · 23 ✓ · 7 –</td><td><code>GtkColorDialogButton</code> opening a <code>GtkColorDialog</code></td></tr></tbody>
<tbody><tr></tr><tr><td>Web</td><td align="center">✅</td><td>61 ✅ · 2 ☑️ · 22 ✓ · 4 –</td><td><code>&lt;input type=color&gt;</code></td></tr></tbody>
</table>

Declared in `lib/StateUI/Core/Sources/Contracts/Elements/Controls/ColorPickerContract.swift`.

## ColorPicker's own members

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `choosesOpacity` | `.choosesOpacity(_:)` | `Bool` | Whether the user chooses the color's opacity too; an opaque color only where false, the default. |
| `color` | in the initializer | `Color` | The color the well shows. |
| `colorChanged` | `.onColorChanged` | `Color` | The user chose another color, which it carries. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.

How far each platform takes them:

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>choosesOpacity</code></td><td>property</td><td><code>Bool</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>Web: The browser's color input chooses no opacity: every color it gives is opaque.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>color</code></td><td>property</td><td><code>Color</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onColorChanged</code> (<code>colorChanged</code>)</td><td>event</td><td><code>Color</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
</table>

## From [AutomationElement](tiers/AutomationElement.md)

What an element the platform's automation meets has - a drawn element, a menu's entry or a bar's item, an arrangement of pages: the name automation finds it by.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityIdentifier</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: GTK 4 tells assistive technology no identifier before 4.22, and from 4.22 only a GtkBuilder file's id, which no public call sets on a widget made in code.</td></tr></tbody>
</table>

## From [VisualElement](tiers/VisualElement.md)

What every drawn element has: its size and its bounds, how it is shown and turned, whether it answers input, the control states it enters, and what a screen reader says about it.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityActionPerformed</code></td><td>event</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: UI Automation offers no action of an application's own words.<br>GTK 4: GTK's accessibility offers no action of an application's own words.<br>Web: ARIA offers no action of an application's own words.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityActions</code></td><td>property</td><td><code>[String]</code></td><td>structure</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: UI Automation offers no action of an application's own words.<br>GTK 4: GTK's accessibility offers no action of an application's own words.<br>Web: ARIA offers no action of an application's own words.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onAccessibilityAdjusted</code> (<code>accessibilityAdjusted</code>)</td><td>event</td><td><code>AccessibilityAdjustment</code></td><td>native</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">–</td></tr>
<tr><td colspan="9">AppKit: VoiceOver meets AppKit's own view here - a control, a box, a scroller, a map, a page - which steps as its own kind does, or not at all; a view StateUI draws takes a reader's steps.<br>UIKit: VoiceOver meets UIKit's own view here - a control, a list, a map, a page - which steps as its own kind does, or not at all; a view StateUI draws takes a reader's steps.<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: UI Automation steps a range by its numbers, which a view made of parts does not say.<br>GTK 4: GTK steps only a range, a role a widget takes as it is made.<br>Web: A browser's screen reader steps a slider by the keys it sends the page, not by a step of its own.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityHeading</code></td><td>property</td><td><code>AccessibilityHeadingLevel</code></td><td>native</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: AppKit marks a heading, not its level: every level is a heading.<br>UIKit: UIKit marks a heading, not its level: every level is a heading.<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityHint</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityLabel</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityPresence</code></td><td>property</td><td><code>AccessibilityPresence</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">☑️</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: GTK leaves an accessible out with everything in it: <code>.hidden</code> leaves what the view holds out too.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityRole</code></td><td>property</td><td><code>AccessibilityRole</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: A WinUI control is its own kind to assistive technology; a stack or a grid StateUI draws says another.<br>GTK 4: GTK fixes a widget's role as it is made, and a widget is the kind its class says.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>accessibilityValue</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: A WinUI control says its own value to assistive technology; a stack or a grid StateUI draws says another.<br>GTK 4: GTK says a value only of a range, a role a widget takes as it is made.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>height</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>ignoresInput</code></td><td>property</td><td><code>Bool</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>isVisible</code></td><td>property</td><td><code>Bool</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>layoutDirection</code></td><td>property</td><td><code>LayoutDirection</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>maximumHeight</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>maximumWidth</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>minimumHeight</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>minimumWidth</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>opacity</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>pivotX</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read pivotX of ColorPicker: the host's own transform, checked against the layer it composed itself<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: only through the host's own: read pivotX of ColorPicker: the host's own transform: GTK reads back no part of one<br>Web: only through the host's own: read pivotX of ColorPicker: the host's own transform: the page holds one matrix of it, its parts no longer told apart</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>pivotY</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read pivotY of ColorPicker: the host's own transform, checked against the layer it composed itself<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: only through the host's own: read pivotY of ColorPicker: the host's own transform: GTK reads back no part of one<br>Web: only through the host's own: read pivotY of ColorPicker: the host's own transform: the page holds one matrix of it, its parts no longer told apart</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>rotation</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read rotation of ColorPicker: the host's own transform, checked against the layer it composed itself<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: only through the host's own: read rotation of ColorPicker: the host's own transform: GTK reads back no part of one<br>Web: only through the host's own: read rotation of ColorPicker: the host's own transform: the page holds one matrix of it, its parts no longer told apart</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>rotationX</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read rotationX of ColorPicker: the host's own transform, checked against the layer it composed itself<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: read rotationX of ColorPicker: the host's own tip, checked against the projection it laid on the element<br>GTK 4: only through the host's own: read rotationX of ColorPicker: the host's own transform: GTK reads back no part of one<br>Web: only through the host's own: read rotationX of ColorPicker: the host's own transform: the page holds one matrix of it, its parts no longer told apart</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>rotationY</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read rotationY of ColorPicker: the host's own transform, checked against the layer it composed itself<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: read rotationY of ColorPicker: the host's own tip, checked against the projection it laid on the element<br>GTK 4: only through the host's own: read rotationY of ColorPicker: the host's own transform: GTK reads back no part of one<br>Web: only through the host's own: read rotationY of ColorPicker: the host's own transform: the page holds one matrix of it, its parts no longer told apart</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>scale</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read scale of ColorPicker: the host's own transform, checked against the layer it composed itself<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: only through the host's own: read scale of ColorPicker: the host's own transform: GTK reads back no part of one<br>Web: only through the host's own: read scale of ColorPicker: the host's own transform: the page holds one matrix of it, its parts no longer told apart</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>scaleX</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read scaleX of ColorPicker: the host's own transform, checked against the layer it composed itself<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: only through the host's own: read scaleX of ColorPicker: the host's own transform: GTK reads back no part of one<br>Web: only through the host's own: read scaleX of ColorPicker: the host's own transform: the page holds one matrix of it, its parts no longer told apart</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>scaleY</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read scaleY of ColorPicker: the host's own transform, checked against the layer it composed itself<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: only through the host's own: read scaleY of ColorPicker: the host's own transform: GTK reads back no part of one<br>Web: only through the host's own: read scaleY of ColorPicker: the host's own transform: the page holds one matrix of it, its parts no longer told apart</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>tooltip</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">UIKit: UIKit shows a tool tip on the Mac and on visionOS only: an iPhone and an iPad show none.<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>translationX</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read translationX of ColorPicker: the host's own transform, checked against the layer it composed itself<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: only through the host's own: read translationX of ColorPicker: the host's own transform: GTK reads back no part of one<br>Web: only through the host's own: read translationX of ColorPicker: the host's own transform: the page holds one matrix of it, its parts no longer told apart</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>translationY</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✅</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit, UIKit: only through the host's own: read translationY of ColorPicker: the host's own transform, checked against the layer it composed itself<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: only through the host's own: read translationY of ColorPicker: the host's own transform: GTK reads back no part of one<br>Web: only through the host's own: read translationY of ColorPicker: the host's own transform: the page holds one matrix of it, its parts no longer told apart</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>width</code></td><td>property</td><td><code>Double</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>zIndex</code></td><td>property</td><td><code>Int</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
</table>

## From [View](tiers/View.md)

What every view a layout positions has: where it sits in its layout, the space kept around it, and the gestures, drags and frame reports it answers.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>allowsDrop</code></td><td>property</td><td><code>Bool</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: dragAndDrop on Rectangle: the drag source and the window's drop routing told by the driver, no dragging session<br>UIKit: only through the host's own: dragAndDrop on Rectangle: the drag and drop interactions' handlers called, no drag session<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: dragAndDrop on Rectangle: the relay's drag reports told by the driver, no drag WinUI began<br>GTK 4: only through the host's own: dragAndDrop on Rectangle: the drag source's and the drop targets' signals told by the driver, no drag GTK began<br>Web: only through the host's own: dragAndDrop on Rectangle: the DOM's drag events dispatched by the driver, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>area</code></td><td>property</td><td><code>Area</code></td><td>structure</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onDragEntered</code> (<code>dragEntered</code>)</td><td>event</td><td></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: dragAndDrop on Rectangle: the drag source and the window's drop routing told by the driver, no dragging session<br>UIKit: only through the host's own: dragAndDrop on Rectangle: the drag and drop interactions' handlers called, no drag session<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: dragAndDrop on Rectangle: the relay's drag reports told by the driver, no drag WinUI began<br>GTK 4: only through the host's own: dragAndDrop on Rectangle: the drag source's and the drop targets' signals told by the driver, no drag GTK began<br>Web: only through the host's own: dragAndDrop on Rectangle: the DOM's drag events dispatched by the driver, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onDragExited</code> (<code>dragExited</code>)</td><td>event</td><td></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: dragAndDrop on Rectangle: the drag source and the window's drop routing told by the driver, no dragging session<br>UIKit: only through the host's own: dragAndDrop on Rectangle: the drag and drop interactions' handlers called, no drag session<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: dragAndDrop on Rectangle: the relay's drag reports told by the driver, no drag WinUI began<br>GTK 4: only through the host's own: dragAndDrop on Rectangle: the drag source's and the drop targets' signals told by the driver, no drag GTK began<br>Web: only through the host's own: dragAndDrop on Rectangle: the DOM's drag events dispatched by the driver, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onDragStarting</code> (<code>dragStarting</code>)</td><td>event</td><td></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: dragAndDrop on ColorPicker: the drag source and the window's drop routing told by the driver, no dragging session<br>UIKit: only through the host's own: dragAndDrop on ColorPicker: the drag and drop interactions' handlers called, no drag session<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: dragAndDrop on ColorPicker: the relay's drag reports told by the driver, no drag WinUI began<br>GTK 4: only through the host's own: dragAndDrop on ColorPicker: the drag source's and the drop targets' signals told by the driver, no drag GTK began<br>Web: only through the host's own: dragAndDrop on ColorPicker: the DOM's drag events dispatched by the driver, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>dragText</code></td><td>property</td><td><code>String</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: dragAndDrop on ColorPicker: the drag source and the window's drop routing told by the driver, no dragging session<br>UIKit: only through the host's own: dragAndDrop on ColorPicker: the drag and drop interactions' handlers called, no drag session<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: dragAndDrop on ColorPicker: the relay's drag reports told by the driver, no drag WinUI began<br>GTK 4: only through the host's own: dragAndDrop on ColorPicker: the drag source's and the drop targets' signals told by the driver, no drag GTK began<br>Web: only through the host's own: dragAndDrop on ColorPicker: the DOM's drag events dispatched by the driver, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onDropped</code> (<code>textDropped</code>)</td><td>event</td><td><code>String</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: dragAndDrop on Rectangle: the drag source and the window's drop routing told by the driver, no dragging session<br>UIKit: only through the host's own: dragAndDrop on Rectangle: the drag and drop interactions' handlers called, no drag session<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: dragAndDrop on Rectangle: the relay's drag reports told by the driver, no drag WinUI began<br>GTK 4: only through the host's own: dragAndDrop on Rectangle: the drag source's and the drop targets' signals told by the driver, no drag GTK began<br>Web: only through the host's own: dragAndDrop on Rectangle: the DOM's drag events dispatched by the driver, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>droppedFileTypes</code></td><td>property</td><td><code>[FileType]</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: dropFiles on ColorPicker: the window's drop routing told the driver's files, no dragging session<br>UIKit: only through the host's own: dropFiles on ColorPicker: the drop interaction's handler told the driver's files, no drag session<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: dropFiles on ColorPicker: the relay's drop report told the driver's files, no drag WinUI began<br>GTK 4: only through the host's own: dropFiles on ColorPicker: the drop target's signal told the driver's files, no drag GTK began<br>Web: only through the host's own: dropFiles on ColorPicker: the DOM's drag events dispatched by the driver with its files, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onDragEnded</code> (<code>dragEnded</code>)</td><td>event</td><td></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: dragAndDrop on ColorPicker: the drag source and the window's drop routing told by the driver, no dragging session<br>UIKit: only through the host's own: dragAndDrop on ColorPicker: the drag and drop interactions' handlers called, no drag session<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: dragAndDrop on ColorPicker: the relay's drag reports told by the driver, no drag WinUI began<br>GTK 4: only through the host's own: dragAndDrop on ColorPicker: the drag source's and the drop targets' signals told by the driver, no drag GTK began<br>Web: only through the host's own: dragAndDrop on ColorPicker: the DOM's drag events dispatched by the driver, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onDismissed</code> (<code>dismissed</code>)</td><td>event</td><td><code>(ScreenDirection, Point)</code></td><td>stateUI</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pressDown on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pressDown on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: pressDown on ColorPicker: the relay's report of the press handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onDropped</code> (<code>filesDropped</code>)</td><td>event</td><td><code>[ChosenFile]</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: dropFiles on ColorPicker: the window's drop routing told the driver's files, no dragging session<br>UIKit: only through the host's own: dropFiles on ColorPicker: the drop interaction's handler told the driver's files, no drag session<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: dropFiles on ColorPicker: the relay's drop report told the driver's files, no drag WinUI began<br>GTK 4: only through the host's own: dropFiles on ColorPicker: the drop target's signal told the driver's files, no drag GTK began<br>Web: only through the host's own: dropFiles on ColorPicker: the DOM's drag events dispatched by the driver with its files, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>heldChanged</code></td><td>event</td><td><code>Bool</code></td><td>stateUI</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pressDown on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pressDown on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: pressDown on ColorPicker: the relay's report of the press handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>gridColumn</code></td><td>property</td><td><code>Thresholds&lt;Int&gt;</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>gridColumnSpan</code></td><td>property</td><td><code>Thresholds&lt;Int&gt;</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>gridRow</code></td><td>property</td><td><code>Thresholds&lt;Int&gt;</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>gridRowSpan</code></td><td>property</td><td><code>Thresholds&lt;Int&gt;</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onLongPressed</code> (<code>longPressed</code>)</td><td>event</td><td></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: longPress on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: longPress on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: longPress on ColorPicker: the relay's report of the long press handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>longPressDuration</code></td><td>property</td><td><code>Double</code></td><td>structure</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">☑️</td><td align="center">✓</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: WinUI's long press comes after the system's own time: a view keeps no time of its own.<br>GTK 4: GTK waits from half to twice its long-press time: a time beyond either stands at that end.<br>Web: only through the host's own: read longPressDuration of ColorPicker: the relay's own wait: a page hears no long press of the browser's</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>horizontalAlignment</code></td><td>property</td><td><code>HorizontalAlignment</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>interaction</code></td><td>program</td><td></td><td>stateUI</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">☑️</td><td align="center">✅</td><td align="center">☑️</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pressDown on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pressDown on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: A wheel's notch steps nothing: a wheel reaches the layout as WinUI's own scroller takes it, its tracker's - a notch goes as far as the platform scrolls for it, and the tracker tells no notch.<br>Web: Chrome and Firefox tell no trackpad's rotation: two fingers turn a layout on a touch screen, and on a trackpad in Safari.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>isDraggable</code></td><td>property</td><td><code>Bool</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: dragAndDrop on ColorPicker: the drag source and the window's drop routing told by the driver, no dragging session<br>UIKit: only through the host's own: dragAndDrop on ColorPicker: the drag and drop interactions' handlers called, no drag session<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: dragAndDrop on ColorPicker: the relay's drag reports told by the driver, no drag WinUI began<br>GTK 4: only through the host's own: dragAndDrop on ColorPicker: the drag source's and the drop targets' signals told by the driver, no drag GTK began<br>Web: only through the host's own: dragAndDrop on ColorPicker: the DOM's drag events dispatched by the driver, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>localDragScope</code></td><td>property</td><td><code>Int</code></td><td>structure</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✓</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pressDown on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pressDown on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: pressDown on ColorPicker: the relay's report of the press handed to the host, no pointer sent<br>GTK 4: only through the host's own: pressDown on a private drag source: the drag source's and the drop target's signals told by the driver, no drag GTK began<br>Web: only through the host's own: pressDown on a private drag source: the DOM's drag events told by the driver, no drag the browser began</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>margin</code></td><td>property</td><td><code>Insets</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>panTouchCount</code></td><td>property</td><td><code>Int</code></td><td>structure</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit, UIKit: The host layer hears a one-finger pan only; any other <code>panTouchCount</code> turns the pan off.<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: pan on ColorPicker: the relay's report of the press dragged handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onPanUpdated</code> (<code>panUpdated</code>)</td><td>event</td><td><code>(GesturePhase, Point, Point, Point)</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pan on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pan on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: pan on ColorPicker: the relay's report of the press dragged handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>layoutBody</code></td><td>property</td><td><code>LayoutBody</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>layoutFrame</code></td><td>property</td><td><code>[Double]</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onPinchUpdated</code> (<code>pinchUpdated</code>)</td><td>event</td><td><code>(GesturePhase, Double, Point, Double)</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pinch on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pinch on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: pinch on ColorPicker: the relay's report of the manipulation handed to the host, no touch sent<br>GTK 4: only through the host's own: pinch on ColorPicker: the fingers' place handed to the host's recognizer as GTK's zoom would: GTK takes no touch a driver puts down</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onPointerMoved</code> (<code>pointerMoved</code>)</td><td>event</td><td><code>Point?</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: hover on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: hover on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: hover on ColorPicker: the relay's report of the pointer handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onPointerPressed</code> (<code>pointerPressed</code>)</td><td>event</td><td><code>Point?</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: hover on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: hover on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: hover on ColorPicker: the relay's report of the pointer handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onPointerReleased</code> (<code>pointerReleased</code>)</td><td>event</td><td><code>Point?</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: hover on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: hover on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: hover on ColorPicker: the relay's report of the pointer handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>presentationFrame</code></td><td>property</td><td><code>[Double]</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>presentationSample</code></td><td>act</td><td><code>() -&gt; PresentationSample</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onRotationUpdated</code> (<code>rotationUpdated</code>)</td><td>event</td><td><code>(GesturePhase, Double, Double)</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✓</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: rotate on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: rotate on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: rotate on ColorPicker: the relay's report of the manipulation handed to the host, no touch sent<br>GTK 4: only through the host's own: rotate on ColorPicker: the fingers' turn handed to the host's recognizer as GTK's rotate would: GTK takes no touch a driver puts down</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>swipeDirections</code></td><td>property</td><td><code>ScreenDirections</code></td><td>structure</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pan on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pan on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: pan on ColorPicker: the relay's report of the press dragged handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>swipeThreshold</code></td><td>property</td><td><code>Double</code></td><td>structure</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pan on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pan on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: pan on ColorPicker: the relay's report of the press dragged handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onSwiped</code> (<code>swiped</code>)</td><td>event</td><td><code>ScreenDirection</code></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pan on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pan on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: pan on ColorPicker: the relay's report of the press dragged handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>splitLength</code></td><td>property</td><td><code>GridLength</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>takesOneTapPerRun</code></td><td>property</td><td><code>Bool</code></td><td>structure</td><td align="center">✓</td><td align="center">–</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: tap on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: A touch's tap starts its own run: every tap on the view is one, as UIKit performs a list item's action on every tap.<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: tap on ColorPicker: the relay's report of the tap handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>tapCount</code></td><td>property</td><td><code>Int</code></td><td>structure</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: tap on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: tap on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: tap on ColorPicker: the relay's report of the tap handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onTapped</code> (<code>tapped</code>)</td><td>event</td><td></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: pressDown on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: pressDown on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: pressDown on ColorPicker: the relay's report of the press handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>transition</code></td><td>property</td><td><code>Transition</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>transitionID</code></td><td>property</td><td><code>Int</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>transitionScope</code></td><td>property</td><td><code>Int</code></td><td>stateUI</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>verticalAlignment</code></td><td>property</td><td><code>VerticalAlignment</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
</table>

## From [StyledElement](tiers/StyledElement.md)

The keyed style an element wears from the application's style sheet: a view's, a bar item's.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>style</code></td><td>property</td><td><code>Name</code></td><td>structure</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
</table>

## From [BackgroundElement](tiers/BackgroundElement.md)

What an element is painted on: a view's, a page's, a window's, a bar item's and a run of text's background.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>background</code></td><td>property</td><td><code>Material</code></td><td>adaptive</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">–</td><td align="center">☑️</td><td align="center">☑️</td><td align="center">☑️</td></tr>
<tr><td colspan="9">AppKit: AppKit paints a color on this view; a brush, a blur and glass are drawn only by a layout, and elsewhere a blur's color stands in.<br>UIKit: UIKit paints a color on this view; a brush, a blur and glass are drawn only by a layout, and elsewhere a blur's color stands in.<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: An element's acrylic is not drawn yet: a blur or glass shows the theme's color standing in, its tint over it.<br>GTK 4: A brush fills the view with its first color alone; GTK blurs nothing behind a widget, so a blur or glass shows the theme's color standing in, its tint over it.<br>Web: A brush fills the view with its first color alone; a blur and glass are drawn by a layout, and elsewhere a blur's color stands in.</td></tr></tbody>
</table>

## From [EnabledElement](tiers/EnabledElement.md)

Whether the user's hand reaches an element: a view, a menu, an entry in one, a toolbar's group.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>isEnabled</code></td><td>property</td><td><code>Bool</code></td><td>native</td><td align="center">✅</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
</table>

## From [HoverElement](tiers/HoverElement.md)

What an element the pointer comes over and leaves reports: a view, an item on a bar.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>onPointerEntered</code> (<code>pointerEntered</code>)</td><td>event</td><td></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: hover on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: hover on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: hover on ColorPicker: the relay's report of the pointer handed to the host, no pointer sent</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>onPointerExited</code> (<code>pointerExited</code>)</td><td>event</td><td></td><td>native</td><td align="center">✓</td><td align="center">✓</td><td align="center">–</td><td align="center">✓</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: only through the host's own: hover on ColorPicker: handed to the host's recognizer or handler, no NSEvent sent<br>UIKit: only through the host's own: hover on ColorPicker: the view's listening handed the recognizer's states, no touch sent<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>WinUI 3: only through the host's own: hover on ColorPicker: the relay's report of the pointer handed to the host, no pointer sent</td></tr></tbody>
</table>

## From [LanguageElement](tiers/LanguageElement.md)

The language a branch of the interface is written in: the one a screen reader speaks its words in, and whose rules set them - where they break, how they hyphenate.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>language</code></td><td>property</td><td><code>LanguageTag</code></td><td>adaptive</td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td><td align="center">–</td><td align="center">✅</td></tr>
<tr><td colspan="9">AppKit: AppKit gives a view no language of its own: VoiceOver reads it in the system's.<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.<br>GTK 4: GTK gives a widget no language of its own: Orca reads it in the system's.</td></tr></tbody>
</table>

## From [FocusElement](tiers/FocusElement.md)

An element that takes the keyboard focus itself - a field, a button, a list - and so holds the keyboard.

<table>
<thead><tr><th>Member</th><th>Kind</th><th>Value</th><th>Layer</th><th>AppKit</th><th>UIKit</th><th>Android Views</th><th>WinUI 3</th><th>GTK 4</th><th>Web</th></tr></thead>
<tbody><tr></tr><tr><td rowspan="2"><code>focus</code></td><td>act</td><td><code>() -&gt; Bool</code></td><td>adaptive</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">UIKit: ColorPicker takes no keyboard focus here: it refuses it, and nothing is heard<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>isFocusedChanged</code></td><td>event</td><td><code>Bool</code></td><td>native</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">UIKit: ColorPicker takes no keyboard focus here: it refuses it, and nothing is heard<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
<tbody><tr></tr><tr><td rowspan="2"><code>unfocus</code></td><td>act</td><td><code>() -&gt; Void</code></td><td>native</td><td align="center">✅</td><td align="center">–</td><td align="center">–</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
<tr><td colspan="9">UIKit: ColorPicker takes no keyboard focus here: it refuses it, and nothing is heard<br>Android Views: Android has no color picker of its own: neither the platform nor its own libraries offer one.</td></tr></tbody>
</table>
