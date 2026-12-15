# Tiers

A tier is a set of members several elements share, and in Swift it is a
protocol. Each property is declared once, on the tier whose controls all carry
it, and every control wearing that tier inherits the modifier: opacity from
`VisualElementProperties`, margin from `ViewProperties`, padding from
`PaddingElement`, the font size from `FontElement`. A modifier is therefore
offered on exactly the controls that carry the property - `.spacing()` on a
stack, `.placeholder()` on a text field, and nothing on a Text that a Text
does not carry. Each Swift tier that declares properties has a tier contract
under `Contracts/Tiers` or `Contracts/Mixins`, which declares its members for
the hosts.

## Two halves

The hierarchy is two parallel halves. The split is what makes "only what is
allowed can be written" a compiler rule rather than a convention.

```text
  property side: holds values              element side: is in the tree
  (a control, a Style, a TextSpan)         (a control; a TextSpan up to
                                            ModifiableElement)

  PropertyContainer                        Element
  ├── VisualElementProperties              └── ModifiableElement      events, lifetime
  │   └── ViewProperties                       └── VisualElement      key, samples,
  │       ├── LayoutProperties                     │                  environment
  │       │   └── StackProperties                  ├── StyleTarget    style
  │       ├── ShapeProperties                      └── View           gestures, pan, frame,
  │       │   ├── FilledShapeProperties                │              context menu, handle
  │       │   └── CorneredShapeProperties              ├── LayoutElement  a composed Layout too
  │       └── TextInputProperties                      │   └── StackElement
  └── the mixins, one file each:                       └── ElementView
      TextColorElement  TextualElement  FontElement        ├── Shape
      TextAlignmentElement  LetterSpacingElement           │   ├── FilledShape
      LineHeightElement  LineBreakElement                  │   └── CorneredShape
      TextDecorationsElement  PlaceholderElement           └── TextInput
      PaddingElement  BorderElement  DividedElement  TintElement
      ContentModeElement  PointsShape  BarElement
      BarScrollEdgeElement
      BarItemElement  TextAndIconElement  ButtonMenuElement
      RangeElement  SubmitElement

  the element side's mixins: AutomationElement (refined by VisualElement,
  ActionElement and ItemElement), KeyboardElement, FocusElement,
  RefreshElement, PopupElement, PressElement, ClickElement, ToggleElement,
  ShortcutElement - a style names no element and takes no key
```

A control conforms on the element side - `ElementView` (a view that is its own
node), or `Shape`, `TextInput`, which refine it, or `LayoutElement`, which asks
only that a view's modifiers give the view back, so a composed custom `Layout`
wears it and the library's layouts wear it beside `ElementView` - which brings the
matching property side with it, plus the mixins it carries and its own
`…Properties` protocol. A `Style<Target>` conforms to the property side alone,
one conditional conformance per tier its target wears, so a style offers
exactly the setters its target can carry, and an event, a gesture or an
`.id()` written on a style does not compile.

A setter written on a styled control itself, in its own file, is out of
every style, and is so on purpose: the control's form (`kind`), what it is
for (`Button.role`), its structure and behavior, or a road closed by decision
(a toggle's picture). `StyleTests` names each with its reason, and a new one
is red until it is decided where it stands - on the control's property
surface, where a style takes it, or on the list.

Every modifier returns a modified copy. Nothing mutates in place, so a view is
a value all the way down and a chain reads in one direction:
`Text("Total").font(.size(20)).textColor(.gray).margin(horizontal: 0, vertical: 8)`.

## Why events live on the element side

Events are declared on `ModifiableElement`, a `PropertyContainer` that is also
an `Element`: what can hold a handler is something that exists on screen,
never a bag of values. The typed event modifiers live on this tier, so a style
is offered none after the dot; a style keeps only its values and states
(`AnyStyle`), so nothing else written into its node reaches a control. Menu
items, which are not views, and a link take `onClicked` through `ClickElement`;
a `Button`'s action stands in its initializer. The
key and the read-only bindings live on `VisualElement` and the handle on
`View`, where only a control can reach them, and lifetime on
`ModifiableElement`, where a control and a text run can.

## The shared view tier

The shared tier, in `Tiers`, is the hierarchy every view wears - property
container, modifiable element, visual element, view, element view, layout,
stack, shape and input view - a file for each, and one more for each larger
group of a tier's modifiers: a visual element's properties, a view's gestures,
where it sits, what it says about itself. `testTheSharedTierIsCoveredOnce`
checks the properties declared in those files against one case, built from a
stack holding a shape, a label and a text field, so those properties are
covered once rather than in every control's case.

## One file per mixin tier

A tier worn by some controls and not others - text, font, alignment, padding,
line height, decoration, border, image, tint, bar and menu item - has a file
of its own in `Mixins` rather than a block in a shared tier's file. Its
properties are then not part of the shared tier the case checks, and a
control that does not wear the tier is never offered its modifiers.

## Tiers a text run wears

`PropertyContainer` sits below `VisualElement` because not everything that
carries properties is a view. A `TextSpan`, one run of text inside a Text,
carries a text color, a font size and a background color, and has no
opacity, margin or size, no line of its own and no name automation finds it
by. The text and font mixins are therefore written against
`PropertyContainer`, where a `TextSpan` and a `Style` - which is not in the
tree at all - can both wear them; a line's height is a paragraph's, so
`LineHeightElement` is worn by `Text` alone.

There are two text tiers because some controls color text they do not own. A
Picker shows the selected option, and a DatePicker and a TimePicker format a value:
each carries `textColor` through `TextColorElement`, and
only a control that says something of its own wears `TextualElement`, which adds
the text and its case. Changing the case of a formatted picker value would be
a different, platform-specific promise, so `textCase` is on `TextualElement`.

`PaddingElement` and `TextAlignmentElement` stop at `VisualElementProperties`:
each names a set of properties rather than a kind of control, and asks for
nothing a positioned view adds.

## The properties of each control

A control's own properties are a protocol beside it, such as
`ButtonProperties`. The control conforms on the element side and its style on
the property side (`extension Styling: ButtonProperties where Target ==
Button`), which is what makes the same modifiers compile on both. The modifiers
are written once and serve the control and the style alike.

## Input views

`TextInputProperties` is a `ViewProperties`: it stands for a kind of control, a
positioned view the user types into. `TextInput` is its element half, as
`LayoutElement` and `Shape` are theirs, and the element half is what a style is told
apart by: the conditional conformances in `Styling+Properties.swift` name the
element protocol, so a tier with only a property half could not be given to a
style without also giving it the modifiers of `View`.

## Shapes

Rectangle, Capsule, Ellipse, Line, Path, Polygon and Polyline share one drawing
vocabulary, the shape tier, checked once by the shared case rather than once
per shape. `geometryTransform` transforms the path each shape makes, so one
modifier means one thing on all of them and the stroke follows the transformed
path; `.transform` moves what was drawn, after layout.

A layout's outline, `BorderElement`'s `stroke` and `lineWidth`, carries the
same properties as a shape's rather than wearing the shape tier, because that
tier also carries `fill`, `geometryTransform`, `contentMode` and the dash
pattern, a drawn figure's properties and none of them a layout's. In the patch
they are the same properties.

## Borders

`BorderElement` is what an element draws of its own box: `shape` - a
rectangle, a rounded rectangle or an ellipse - which its background fills,
and `stroke` and `lineWidth`, its outline on it, one wide where no width is
said. A stack, a grid and a ZStack wear it through the layout tier, their
`clipsContent` cutting what they hold to the shape; a scroller wears it and
always cuts what it shows to it (on AppKit an oval scroller draws no outline);
a Button wears it for the outline around itself. A
dashed outline is a shape's, laid over the element in a ZStack.

## Menu items

A toolbar item and a menu entry share `ItemElement`: words, icon,
whether it can be chosen, and its shortcut - each the member of a tier of its
own the items wear, `TextElement`, `IconElement`, `EnabledElement` and
`ShortcutElement` - and an action adds `ActionElement`: a destructive look and
`onClicked`. They are not views - none of the view tiers applies to them, and
none of these applies to a view but where a control has the same capability.
`Menu` stays outside the protocol: a menu has words, a picture and entries
and is never clicked, so it wears `TextElement`, `IconElement` and
`EnabledElement` alone, and a destructive look on it would describe a
capability the host contract does not apply.
