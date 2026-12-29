# Control dictionary

A page for every element you can write - each control, each layout, each part of an application, its windows, its pages and its menus - and for every capability many of them share. A page says first how the element is used, with examples, what goes wrong and where platforms differ. Then it lists every member the element has, how it is written, the values it takes, and what each platform does with it.

## Start from what you want

| You want | Write |
| --- | --- |
| words; words with a picture | [Text](Text.md); [Label](Label.md) |
| a word in a text of its own color or font | [TextSpan](TextSpan.md) |
| a picture, an icon | [Image](Image.md) |
| something to press; to open an address | [Button](Button.md); [Link](Link.md) |
| a card that is pressed whole | [ControlContent](ControlContent.md) |
| on or off | [Toggle](Toggle.md) |
| one of several | [Picker](Picker.md) |
| a number | [Slider](Slider.md) by hand, [Stepper](Stepper.md) by steps |
| words from the user | [TextField](TextField.md), [TextEditor](TextEditor.md) for several lines, [SearchField](SearchField.md) |
| a day, a time, a color | [DatePicker](DatePicker.md), [TimePicker](TimePicker.md), [ColorPicker](ColorPicker.md) |
| work under way | [Spinner](Spinner.md), or [ProgressBar](ProgressBar.md) where its length is known |
| the place in a short sequence | [PositionDots](PositionDots.md) |
| views in a row or a column; in columns that line up; over one another | [Stack](Stack.md); [Grid](Grid.md); [ZStack](ZStack.md) |
| room between them, a line | [Spacer](Spacer.md), [Separator](Separator.md) |
| more than fits | [ScrollView](ScrollView.md); [ItemsView](ItemsView.md) for rows of data |
| cards swiped one by one | [CarouselView](CarouselView.md) |
| panels the user resizes | [SplitView](SplitView.md), and its [divider](SplitDivider.md) |
| an arrangement of your own | [Layout](Layout.md) |
| a header, a field at the foot over the keyboard | [SafeAreaInset](SafeAreaInset.md), and [how rows pass under it](ScrollEdge.md) |
| a figure | [Rectangle](Rectangle.md), [Capsule](Capsule.md), [Ellipse](Ellipse.md), [Line](Line.md), [Polygon](Polygon.md), [Polyline](Polyline.md), [Path](Path.md) |
| a drawing | [Canvas](Canvas.md) |
| a ground of blur or glass | [Surface](Surface.md) |
| to go to another page | [NavigationStack](NavigationStack.md) |
| the parts of an application | [TabView](TabView.md), [SidebarView](SidebarView.md) |
| a page over the window, something small by a button | [Sheet](Sheet.md), [Popover](Popover.md) |
| a message over every page | [Overlay](Overlay.md) |
| a page's title and actions | [Page](Page.md), [Toolbar](Toolbar.md) |
| commands | [Menu](ButtonMenu.md) on a button, [ContextMenu](ContextMenu.md), [MenuBar](MenuBar.md) |
| a web page, a map | [WebView](WebView.md), [Map](Map.md) and its [markers](MapMarker.md) |
| an application, and more windows | [Application](Application.md), [Scene](Scene.md), [Window](Window.md) |

## Or from what it should do

What many elements can do stands once, on a page of its own:

| You want | On the page |
| --- | --- |
| a size, a place, a margin; to hide, move, turn | [VisualElement](tiers/VisualElement.md), [View](tiers/View.md) |
| to hear a tap, a press, a drag; to drag and drop | [View](tiers/View.md) |
| words for a screen reader; a name for a test | [VisualElement](tiers/VisualElement.md), [AutomationElement](tiers/AutomationElement.md) |
| a font; a color of words; words that are too long | [FontElement](tiers/FontElement.md); [TextColorElement](tiers/TextColorElement.md); [LineBreakElement](tiers/LineBreakElement.md) |
| a background; a shape and an outline; room inside | [BackgroundElement](tiers/BackgroundElement.md); [BorderElement](tiers/BorderElement.md); [PaddingElement](tiers/PaddingElement.md) |
| one look for many controls | [StyledElement](tiers/StyledElement.md) |
| what a field takes, its caret and selection | [TextInput](tiers/TextInput.md) |
| Return, and the next field | [SubmitElement](tiers/SubmitElement.md) |
| the keyboard on a control; keys while typing; keys for a command | [FocusElement](tiers/FocusElement.md); [KeyboardElement](tiers/KeyboardElement.md); [ShortcutElement](tiers/ShortcutElement.md) |
| a control turned off | [EnabledElement](tiers/EnabledElement.md) |
| the words, the picture, or both | [TextAndIconElement](tiers/TextAndIconElement.md) |
| a pull that refreshes | [RefreshElement](tiers/RefreshElement.md) |
| content under the bars | [SafeAreaElement](tiers/SafeAreaElement.md) |
| the look of a bar | [BarElement](tiers/BarElement.md) |

All of them are under [Tiers](#tiers).

## Reading the tables

<!-- legend:begin -->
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
<!-- legend:end -->

A platform's column says what the tests found when they ran on it, so a mark is a fact and not a promise. ✅, ☑️, ✓ and – all mean you can rely on the page: – says the platform's own way is to have none. What a platform does otherwise stands in the row under the member, with the platform's name before it. To leave out what a platform does not have, ask it as the application runs: `device.honors(…)` ([what the platform honors](../concepts/environment.md#what-the-platform-honors)).

The same member can do more on one element than on another, a blur behind a layout and a plain color behind a button. So look at the element's own page and not at the capability's.

### Reading a member's table

| Column | Says |
| --- | --- |
| Member | the name in the element's contract, which `device.honors`, a test's `value(_:)` and a control of your own ask by |
| Written | the modifier, the handler or the argument you write |
| Contract value | what StateUI and the platform hand each other for it |

**The contract value is not always your type.** An `ItemsView` of an array of `Int` tells the platform its rows by strings, so the table says `String` at `itemActivated`, while your `.onItemActivated` is given the `Int`. `application.clock.utcOffset` answers a `Duration`, and its row says `Int`. For the types you write, read the example above the table, or ask `stateui explain ItemsView.onItemActivated`.

## Controls

The elements a layout positions - every one wears [View](tiers/View.md).

[Label](Label.md), [PositionDots](PositionDots.md) and [CarouselView](CarouselView.md) are not in the table: StateUI makes them of the others, so they are alike on every platform. A [Link](Link.md) is the platform's own, and what [Button](Button.md) says of a platform holds for it.

<!-- controls:begin -->
| Control | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Button](Button.md) | 117 | 67 ✅ · 3 ☑️ · 42 ✓ · 3 – | 67 ✅ · 2 ☑️ · 41 ✓ · 6 – | 87 ✅ · 8 ☑️ · 13 ✓ · 6 – | 75 ✅ · 3 ☑️ · 33 ✓ · 6 – | 80 ✅ · 3 ☑️ · 27 ✓ · 7 – | 89 ✅ · 2 ☑️ · 23 ✓ · 3 – |
| [Canvas](Canvas.md) | 86 | 43 ✅ · 3 ☑️ · 39 ✓ · 1 – | 43 ✅ · 3 ☑️ · 38 ✓ · 2 – | 65 ✅ · 5 ☑️ · 11 ✓ · 4 – | 45 ✅ · 3 ☑️ · 31 ✓ · 6 – | 53 ✅ · 3 ☑️ · 23 ✓ · 7 – | 59 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Capsule](Capsule.md) | 91 | 48 ✅ · 3 ☑️ · 39 ✓ · 1 – | 47 ✅ · 4 ☑️ · 38 ✓ · 2 – | 70 ✅ · 6 ☑️ · 11 ✓ · 3 – | 49 ✅ · 3 ☑️ · 32 ✓ · 7 – | 57 ✅ · 4 ☑️ · 23 ✓ · 7 – | 63 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [ColorPicker](ColorPicker.md) | 89 | 45 ✅ · 3 ☑️ · 39 ✓ · 2 – | 42 ✅ · 3 ☑️ · 38 ✓ · 6 – | 89 – | 50 ✅ · 3 ☑️ · 30 ✓ · 6 – | 56 ✅ · 3 ☑️ · 23 ✓ · 7 – | 61 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [DatePicker](DatePicker.md) | 101 | 50 ✅ · 3 ☑️ · 40 ✓ · 8 – | 43 ✅ · 2 ☑️ · 38 ✓ · 14 – | 75 ✅ · 6 ☑️ · 13 ✓ · 5 – | 60 ✅ · 5 ☑️ · 30 ✓ · 6 – | 65 ✅ · 6 ☑️ · 23 ✓ · 7 – | 69 ✅ · 2 ☑️ · 22 ✓ · 7 – |
| [Ellipse](Ellipse.md) | 91 | 48 ✅ · 3 ☑️ · 39 ✓ · 1 – | 47 ✅ · 4 ☑️ · 38 ✓ · 2 – | 70 ✅ · 6 ☑️ · 11 ✓ · 3 – | 49 ✅ · 3 ☑️ · 32 ✓ · 7 – | 57 ✅ · 4 ☑️ · 23 ✓ · 7 – | 63 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Grid](Grid.md) | 96 | 53 ✅ · 2 ☑️ · 39 ✓ · 1 – | 52 ✅ · 3 ☑️ · 38 ✓ · 2 – | 77 ✅ · 5 ☑️ · 11 ✓ · 3 – | 59 ✅ · 3 ☑️ · 30 ✓ · 4 – | 64 ✅ · 2 ☑️ · 23 ✓ · 7 – | 69 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Image](Image.md) | 87 | 43 ✅ · 3 ☑️ · 39 ✓ · 1 – | 44 ✅ · 3 ☑️ · 38 ✓ · 2 – | 66 ✅ · 5 ☑️ · 11 ✓ · 3 – | 46 ✅ · 2 ☑️ · 32 ✓ · 7 – | 53 ✅ · 3 ☑️ · 23 ✓ · 7 – | 59 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [ItemsView](ItemsView.md) | 100 | 50 ✅ · 3 ☑️ · 42 ✓ · 5 – | 49 ✅ · 3 ☑️ · 42 ✓ · 6 – | 78 ✅ · 5 ☑️ · 12 ✓ · 4 – | 58 ✅ · 3 ☑️ · 30 ✓ · 9 – | 64 ✅ · 2 ☑️ · 23 ✓ · 10 – | 69 ✅ · 2 ☑️ · 23 ✓ · 6 – |
| [Layout](Layout.md) | 97 | 51 ✅ · 2 ☑️ · 39 ✓ · 1 – | 52 ✅ · 3 ☑️ · 38 ✓ · 2 – | 75 ✅ · 5 ☑️ · 11 ✓ · 3 – | 58 ✅ · 3 ☑️ · 30 ✓ · 6 – | 61 ✅ · 2 ☑️ · 23 ✓ · 7 – | 70 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Line](Line.md) | 92 | 49 ✅ · 3 ☑️ · 39 ✓ · 1 – | 49 ✅ · 3 ☑️ · 38 ✓ · 2 – | 72 ✅ · 5 ☑️ · 11 ✓ · 3 – | 51 ✅ · 2 ☑️ · 32 ✓ · 7 – | 59 ✅ · 3 ☑️ · 23 ✓ · 7 – | 65 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Map](Map.md) | 91 | 46 ✅ · 3 ☑️ · 40 ✓ · 2 – | 46 ✅ · 3 ☑️ · 39 ✓ · 3 – | 91 🧩 | 91 🧩 | 91 🧩 | 91 🧩 |
| [Path](Path.md) | 94 | 51 ✅ · 3 ☑️ · 39 ✓ · 1 – | 50 ✅ · 4 ☑️ · 38 ✓ · 2 – | 73 ✅ · 6 ☑️ · 11 ✓ · 3 – | 52 ✅ · 3 ☑️ · 32 ✓ · 7 – | 60 ✅ · 4 ☑️ · 23 ✓ · 7 – | 66 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Picker](Picker.md) | 107 | 55 ✅ · 4 ☑️ · 42 ✓ · 3 – | 48 ✅ · 6 ☑️ · 44 ✓ · 6 – | 79 ✅ · 6 ☑️ · 11 ✓ · 6 – | 67 ✅ · 4 ☑️ · 30 ✓ · 6 – | 68 ✅ · 3 ☑️ · 23 ✓ · 13 – | 56 ✅ · 4 ☑️ · 21 ✓ · 16 – |
| [Polygon](Polygon.md) | 95 | 52 ✅ · 3 ☑️ · 39 ✓ · 1 – | 51 ✅ · 4 ☑️ · 38 ✓ · 2 – | 74 ✅ · 6 ☑️ · 11 ✓ · 3 – | 53 ✅ · 3 ☑️ · 32 ✓ · 7 – | 61 ✅ · 4 ☑️ · 23 ✓ · 7 – | 67 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Polyline](Polyline.md) | 95 | 52 ✅ · 3 ☑️ · 39 ✓ · 1 – | 51 ✅ · 4 ☑️ · 38 ✓ · 2 – | 74 ✅ · 6 ☑️ · 11 ✓ · 3 – | 53 ✅ · 3 ☑️ · 32 ✓ · 7 – | 61 ✅ · 4 ☑️ · 23 ✓ · 7 – | 67 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [ProgressBar](ProgressBar.md) | 85 | 40 ✅ · 3 ☑️ · 39 ✓ · 3 – | 41 ✅ · 3 ☑️ · 38 ✓ · 3 – | 65 ✅ · 5 ☑️ · 11 ✓ · 3 – | 46 ✅ · 2 ☑️ · 30 ✓ · 7 – | 51 ✅ · 3 ☑️ · 24 ✓ · 7 – | 58 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Rectangle](Rectangle.md) | 94 | 53 ✅ · 3 ☑️ · 37 ✓ · 1 – | 52 ✅ · 4 ☑️ · 36 ✓ · 2 – | 73 ✅ · 6 ☑️ · 11 ✓ · 3 – | 52 ✅ · 3 ☑️ · 32 ✓ · 7 – | 62 ✅ · 4 ☑️ · 21 ✓ · 7 – | 68 ✅ · 3 ☑️ · 20 ✓ · 3 – |
| [SafeAreaInset](SafeAreaInset.md) | 85 | 41 ✅ · 3 ☑️ · 39 ✓ · 2 – | 41 ✅ · 3 ☑️ · 38 ✓ · 3 – | 65 ✅ · 5 ☑️ · 11 ✓ · 4 – | 43 ✅ · 3 ☑️ · 31 ✓ · 7 – | 51 ✅ · 2 ☑️ · 23 ✓ · 8 – | 57 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [ScrollView](ScrollView.md) | 99 | 47 ✅ · 4 ☑️ · 40 ✓ · 8 – | 51 ✅ · 3 ☑️ · 38 ✓ · 5 – | 74 ✅ · 5 ☑️ · 12 ✓ · 7 – | 57 ✅ · 3 ☑️ · 30 ✓ · 9 – | 64 ✅ · 2 ☑️ · 23 ✓ · 10 – | 66 ✅ · 2 ☑️ · 22 ✓ · 9 – |
| [SearchField](SearchField.md) | 114 | 62 ✅ · 5 ☑️ · 39 ✓ · 6 – | 68 ✅ · 3 ☑️ · 40 ✓ · 3 – | 89 ✅ · 6 ☑️ · 13 ✓ · 4 – | 68 ✅ · 7 ☑️ · 30 ✓ · 9 – | 72 ✅ · 5 ☑️ · 29 ✓ · 8 – | 87 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Separator](Separator.md) | 83 | 39 ✅ · 3 ☑️ · 39 ✓ · 2 – | 39 ✅ · 3 ☑️ · 38 ✓ · 3 – | 63 ✅ · 5 ☑️ · 11 ✓ · 3 – | 42 ✅ · 3 ☑️ · 31 ✓ · 6 – | 50 ✅ · 3 ☑️ · 23 ✓ · 7 – | 56 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Slider](Slider.md) | 93 | 46 ✅ · 3 ☑️ · 39 ✓ · 3 – | 44 ✅ · 3 ☑️ · 40 ✓ · 6 – | 69 ✅ · 5 ☑️ · 11 ✓ · 7 – | 52 ✅ · 3 ☑️ · 30 ✓ · 6 – | 57 ✅ · 3 ☑️ · 24 ✓ · 9 – | 66 ✅ · 1 ☑️ · 22 ✓ · 4 – |
| [Spacer](Spacer.md) | 88 | 46 ✅ · 2 ☑️ · 39 ✓ · 1 – | 45 ✅ · 3 ☑️ · 38 ✓ · 2 – | 69 ✅ · 5 ☑️ · 11 ✓ · 3 – | 49 ✅ · 3 ☑️ · 32 ✓ · 4 – | 56 ✅ · 2 ☑️ · 23 ✓ · 7 – | 61 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Spinner](Spinner.md) | 85 | 39 ✅ · 3 ☑️ · 40 ✓ · 3 – | 41 ✅ · 3 ☑️ · 38 ✓ · 3 – | 65 ✅ · 5 ☑️ · 11 ✓ · 3 – | 43 ✅ · 3 ☑️ · 31 ✓ · 7 – | 52 ✅ · 3 ☑️ · 23 ✓ · 7 – | 58 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [SplitView](SplitView.md) | 97 | 50 ✅ · 2 ☑️ · 39 ✓ · 1 – | 51 ✅ · 3 ☑️ · 38 ✓ · 2 – | 75 ✅ · 5 ☑️ · 11 ✓ · 3 – | 57 ✅ · 3 ☑️ · 31 ✓ · 6 – | 61 ✅ · 2 ☑️ · 23 ✓ · 7 – | 70 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Stack](Stack.md) | 97 | 55 ✅ · 2 ☑️ · 38 ✓ · 1 – | 53 ✅ · 3 ☑️ · 38 ✓ · 2 – | 78 ✅ · 5 ☑️ · 11 ✓ · 3 – | 61 ✅ · 3 ☑️ · 29 ✓ · 4 – | 65 ✅ · 2 ☑️ · 23 ✓ · 7 – | 70 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Stepper](Stepper.md) | 91 | 47 ✅ · 3 ☑️ · 39 ✓ · 2 – | 44 ✅ · 3 ☑️ · 38 ✓ · 6 – | 67 ✅ · 5 ☑️ · 11 ✓ · 7 – | 51 ✅ · 4 ☑️ · 30 ✓ · 6 – | 58 ✅ · 3 ☑️ · 23 ✓ · 7 – | 64 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Surface](Surface.md) | 86 | 44 ✅ · 2 ☑️ · 39 ✓ · 1 – | 43 ✅ · 3 ☑️ · 38 ✓ · 2 – | 67 ✅ · 5 ☑️ · 11 ✓ · 3 – | 47 ✅ · 3 ☑️ · 32 ✓ · 4 – | 54 ✅ · 2 ☑️ · 23 ✓ · 7 – | 59 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Text](Text.md) | 101 | 56 ✅ · 4 ☑️ · 39 ✓ · 1 – | 58 ✅ · 2 ☑️ · 38 ✓ · 2 – | 81 ✅ · 6 ☑️ · 11 ✓ · 2 – | 61 ✅ · 3 ☑️ · 31 ✓ · 6 – | 67 ✅ · 4 ☑️ · 24 ✓ · 6 – | 74 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TextEditor](TextEditor.md) | 112 | 65 ✅ · 4 ☑️ · 39 ✓ · 3 – | 66 ✅ · 3 ☑️ · 40 ✓ · 3 – | 88 ✅ · 6 ☑️ · 13 ✓ · 3 – | 72 ✅ · 4 ☑️ · 30 ✓ · 6 – | 71 ✅ · 5 ☑️ · 29 ✓ · 7 – | 85 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TextField](TextField.md) | 115 | 64 ✅ · 5 ☑️ · 39 ✓ · 4 – | 69 ✅ · 3 ☑️ · 40 ✓ · 3 – | 90 ✅ · 6 ☑️ · 13 ✓ · 4 – | 72 ✅ · 6 ☑️ · 30 ✓ · 7 – | 73 ✅ · 5 ☑️ · 29 ✓ · 8 – | 87 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [TimePicker](TimePicker.md) | 99 | 48 ✅ · 3 ☑️ · 40 ✓ · 8 – | 44 ✅ · 2 ☑️ · 38 ✓ · 11 – | 74 ✅ · 6 ☑️ · 12 ✓ · 5 – | 55 ✅ · 4 ☑️ · 30 ✓ · 6 – | 64 ✅ · 3 ☑️ · 24 ✓ · 7 – | 67 ✅ · 2 ☑️ · 22 ✓ · 7 – |
| [Toggle](Toggle.md) | 110 | 56 ✅ · 11 ☑️ · 39 ✓ · 3 – | 54 ✅ · 11 ☑️ · 39 ✓ · 6 – | 75 ✅ · 16 ☑️ · 12 ✓ · 5 – | 63 ✅ · 11 ☑️ · 30 ✓ · 6 – | 67 ✅ · 11 ☑️ · 25 ✓ · 7 – | 75 ✅ · 10 ☑️ · 22 ✓ · 3 – |
| [Toolbar](Toolbar.md) | 87 | 40 ✅ · 4 ☑️ · 39 ✓ · 4 – | 41 ✅ · 4 ☑️ · 38 ✓ · 4 – | 62 ✅ · 6 ☑️ · 11 ✓ · 7 – | 44 ✅ · 4 ☑️ · 30 ✓ · 8 – | 51 ✅ · 4 ☑️ · 23 ✓ · 9 – | 59 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [WebView](WebView.md) | 97 | 52 ✅ · 3 ☑️ · 40 ✓ · 2 – | 52 ✅ · 3 ☑️ · 39 ✓ · 3 – | 74 ✅ · 5 ☑️ · 11 ✓ · 6 – | 56 ✅ · 14 ✓ · 24 – | 64 ✅ · 3 ☑️ · 23 ✓ · 7 – | 64 ✅ · 2 ☑️ · 22 ✓ · 6 – |
| [ZStack](ZStack.md) | 95 | 49 ✅ · 2 ☑️ · 42 ✓ · 1 – | 48 ✅ · 3 ☑️ · 41 ✓ · 2 – | 73 ✅ · 5 ☑️ · 13 ✓ · 4 – | 55 ✅ · 3 ☑️ · 33 ✓ · 4 – | 60 ✅ · 2 ☑️ · 26 ✓ · 7 – | 65 ✅ · 2 ☑️ · 25 ✓ · 3 – |
| ✅ |  | 1842 | 1826 | 2571 | 1971 | 2189 | 2408 |
| ✓ |  | 1458 | 1431 | 401 | 1095 | 857 | 794 |
| – |  | 93 | 137 | 230 | 247 | 270 | 145 |
| **Met** | 3542 | **3393** | **3394** | **3202** | **3313** | **3316** | **3347** |
| 🧩 |  | 0 | 0 | 91 | 91 | 91 | 91 |
| ❌ |  | 0 | 0 | 0 | 0 | 0 | 0 |
<!-- controls:end -->

## Application structure

The scene, the window and the page an application is made of, the arrangements a page can be, the entries of its toolbar and menus, and the slots and parts the others hold.

<!-- structure:begin -->
| Part | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Anchor](Anchor.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Application](Application.md) | 24 | 11 ✅ · 12 ✓ · 1 – | 13 ✅ · 11 ✓ | 10 ✅ · 1 ☑️ · 12 ✓ · 1 – | 19 ✅ · 4 ✓ · 1 – | 15 ✅ · 7 ✓ · 1 – | 16 ✅ · 1 ☑️ · 6 ✓ · 1 – |
| [ButtonMenu](ButtonMenu.md) | 0 | ✅ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ContextMenu](ContextMenu.md) | 0 | ◐ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ControlContent](ControlContent.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MapMarker](MapMarker.md) | 6 | 6 ✅ | 4 ✅ · 2 ✓ | 6 🧩 | 6 🧩 | 6 🧩 | 6 🧩 |
| [Menu](Menu.md) | 3 | 3 ✅ | 2 ✅ · 1 ☑️ | 2 ✅ · 1 – | 3 ✅ | 2 ✅ · 1 – | 3 ✅ |
| [MenuBar](MenuBar.md) | 1 | 1 ✓ | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [MenuHeading](MenuHeading.md) | 1 | 1 ✅ | 1 ☑️ | 1 – | 1 – | 1 ✅ | 1 ✅ |
| [MenuItem](MenuItem.md) | 7 | 6 ✅ · 1 ☑️ | 6 ✅ · 1 ☑️ | 5 ✅ · 2 – | 7 ✅ | 4 ✅ · 3 – | 7 ✅ |
| [MenuPicker](MenuPicker.md) | 7 | 6 ✅ · 1 – | 6 ✅ · 1 – | 5 ✅ · 2 – | 6 ✅ · 1 – | 5 ✅ · 2 – | 7 ✅ |
| [MenuSeparator](MenuSeparator.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuToggle](MenuToggle.md) | 7 | 6 ✅ · 1 ☑️ | 6 ✅ · 1 ☑️ | 5 ✅ · 2 – | 7 ✅ | 5 ✅ · 2 – | 7 ✅ |
| [NavigationStack](NavigationStack.md) | 13 | 4 ✅ · 2 ☑️ · 2 ✓ · 4 – | 8 ✅ · 1 ✓ · 4 – | 6 ✅ · 2 ☑️ · 1 ✓ · 4 – | 6 ✅ · 1 ☑️ · 2 ✓ · 4 – | 5 ✅ · 1 ☑️ · 1 ✓ · 5 – | 11 ✅ · 1 ☑️ · 1 ✓ |
| [Overlay](Overlay.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Page](Page.md) | 15 | 11 ✅ · 1 ✓ | 14 ✅ · 1 ✓ | 13 ✅ · 1 ✓ · 1 – | 13 ✅ · 1 ✓ · 1 – | 13 ✅ · 1 ✓ · 1 – | 13 ✅ · 1 ✓ |
| [Popover](Popover.md) | 2 | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 2 ✅ |
| [Scene](Scene.md) | 4 | 4 ✅ | 3 ✅ | 3 ✅ | 4 ✅ | 4 ✅ | 3 ✅ · 1 – |
| [ScrollEdge](ScrollEdge.md) | 2 | 1 ✅ · 1 ☑️ | 2 ✅ | 2 ✅ | 2 ✅ | 1 ☑️ · 1 ✓ | 2 ✅ |
| [Sheet](Sheet.md) | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [SidebarView](SidebarView.md) | 16 | 8 ✅ · 2 ☑️ · 1 ✓ · 5 – | 9 ✅ · 3 ✓ · 4 – | 4 ✅ · 4 ☑️ · 4 ✓ · 4 – | 7 ✅ · 3 ☑️ · 2 ✓ · 4 – | 6 ✅ · 3 ☑️ · 1 ✓ · 5 – | 12 ✅ · 3 ☑️ · 1 ✓ |
| [SplitDivider](SplitDivider.md) | 7 | 6 ✅ · 1 ✓ | 4 ✅ · 3 ✓ | 5 ✅ · 2 ✓ | 6 ✅ · 1 ✓ | 5 ✅ · 2 ✓ | 7 ✅ |
| [TabView](TabView.md) | 15 | 6 ✅ · 2 ☑️ · 2 ✓ · 4 – | 10 ✅ · 1 ✓ · 4 – | 8 ✅ · 2 ☑️ · 1 ✓ · 4 – | 9 ✅ · 1 ☑️ · 1 ✓ · 4 – | 7 ✅ · 1 ☑️ · 1 ✓ · 5 – | 13 ✅ · 1 ☑️ · 1 ✓ |
| [TextSpan](TextSpan.md) | 12 | 11 ✅ · 1 – | 12 ✅ | 11 ✅ · 1 – | 11 ✅ · 1 – | 12 ✅ | 12 ✅ |
| [TextSpans](TextSpans.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ToolbarButton](ToolbarButton.md) | 27 | 5 ✅ · 1 ☑️ · 2 ✓ · 17 – | 6 ✅ · 1 ☑️ · 1 ✓ · 18 – | 6 ✅ · 2 ☑️ · 19 – | 8 ✅ · 2 ✓ · 17 – | 8 ✅ · 1 ✓ · 18 – | 27 ✅ |
| [ToolbarGroup](ToolbarGroup.md) | 16 | 6 ✅ · 10 – | 6 ✅ · 10 – | 5 ✅ · 1 ☑️ · 10 – | 7 ✅ · 9 – | 7 ✅ · 9 – | 15 ✅ · 1 – |
| [ToolbarLabel](ToolbarLabel.md) | 16 | 2 ✅ · 13 – | 3 ✅ · 13 – | 2 ✅ · 14 – | 3 ✅ · 13 – | 2 ✅ · 14 – | 16 ✅ |
| [ToolbarSearchField](ToolbarSearchField.md) | 10 | 9 ✅ · 1 – | 10 ✅ | 10 ✅ | 8 ✅ · 1 ✓ · 1 – | 8 ✅ · 2 – | 10 ✅ |
| [ToolbarSpacer](ToolbarSpacer.md) | 1 | 1 ☑️ | 1 ☑️ | 1 – | 1 – | 1 – | 1 ☑️ |
| [ToolbarToggle](ToolbarToggle.md) | 25 | 6 ✅ · 1 ☑️ · 17 – | 7 ✅ · 1 ☑️ · 17 – | 5 ✅ · 2 ☑️ · 18 – | 6 ✅ · 2 ✓ · 17 – | 7 ✅ · 18 – | 25 ✅ |
| [Window](Window.md) | 24 | 15 ✅ · 2 ☑️ · 5 ✓ · 1 – | 4 ✅ · 1 ☑️ · 4 ✓ · 9 – | 3 ✅ · 2 ☑️ · 5 ✓ · 12 – | 17 ✅ · 1 ☑️ · 5 ✓ · 1 – | 9 ✅ · 3 ☑️ · 4 ✓ · 8 – | 4 ✅ · 1 ☑️ · 4 ✓ · 15 – |
| ✅ |  | 136 | 138 | 114 | 153 | 129 | 216 |
| ✓ |  | 28 | 29 | 27 | 22 | 20 | 14 |
| – |  | 75 | 80 | 97 | 76 | 95 | 18 |
| **Met** | 263 | **239** | **247** | **238** | **251** | **244** | **248** |
| 🧩 |  | 0 | 0 | 6 | 6 | 6 | 6 |
| ❌ |  | 0 | 0 | 0 | 0 | 0 | 0 |
<!-- structure:end -->

## Tiers

Members many elements share, declared once.

<!-- tiers:begin -->
- [AutomationElement](tiers/AutomationElement.md) - What an element the platform's automation meets has - a drawn element, a menu's entry or a bar's item, an arrangement of pages: the name automation finds it by.
- [VisualElement](tiers/VisualElement.md) - What every drawn element has: its size and its bounds, how it is shown and turned, whether it answers input, the control states it enters, and what a screen reader says about it.
- [View](tiers/View.md) - What every view a layout positions has: where it sits in its layout, the space kept around it, and the gestures, drags and frame reports it answers.
- [LayoutElement](tiers/LayoutElement.md) - The layout tier for safe areas, clipping, input, focus and child motion.
- [StackElement](tiers/StackElement.md) - Placement along a stack's axis and across its wrapped lines.
- [TextInput](tiers/TextInput.md) - What every field a user types into has: the text's limits and selection, the keyboard it asks for, and the placeholder shown while it is empty.
- [Shape](tiers/Shape.md) - What every drawn shape has: the line along it, how it fits its room, and a transform of its own drawing.
- [FilledShape](tiers/FilledShape.md) - A shape enclosing an area its fill paints - every shape but a line.
- [CorneredShape](tiers/CorneredShape.md) - A shape whose outline turns corners - a rectangle, a polygon, a polyline, a path; neither a line nor an ellipse.
- [TextualElement](tiers/TextualElement.md) - What every element drawing its words itself has: the case they are drawn in, their color, and the words.
- [PointsShape](tiers/PointsShape.md) - What a shape drawn through a list of points has: the points, and which parts of a self-crossing outline count as inside it - a polygon's, joined last back to first, and a polyline's, left open.
- [LineBreakElement](tiers/LineBreakElement.md) - What happens to words too long for their room: they wrap, or they are cut and say so - a text's, a button's caption.
- [PlaceholderElement](tiers/PlaceholderElement.md) - The words an element shows while it holds nothing: a field while it is empty, a picker while nothing is selected.
- [StyledElement](tiers/StyledElement.md) - The keyed style an element wears from the application's style sheet: a view's, a bar item's.
- [TextElement](tiers/TextElement.md) - The words an element shows: a control's caption, a text's or a field's words, a menu's caption and its items', a bar's label.
- [ShortcutElement](tiers/ShortcutElement.md) - The keys that choose an element from the keyboard while its window is in front: a button, a menu's or a toolbar's item.
- [IconElement](tiers/IconElement.md) - The picture an element shows beside or for its words: a button's, a toolbar label's, a menu entry's, a page's.
- [BackgroundElement](tiers/BackgroundElement.md) - What an element is painted on: a view's, a page's, a window's, a bar item's and a run of text's background.
- [EnabledElement](tiers/EnabledElement.md) - Whether the user's hand reaches an element: a view, a menu, an entry in one, a toolbar's group.
- [ClickElement](tiers/ClickElement.md) - What a control the user chooses reports: a button, a link, a menu's entry, a toolbar's button.
- [RangeElement](tiers/RangeElement.md) - What a control choosing a number in a range holds and reports: a slider, a stepper.
- [SubmitElement](tiers/SubmitElement.md) - What a field the user submits holds and reports: the word its key shows, and the submission.
- [TextFieldElement](tiers/TextFieldElement.md) - What a field of one line holds beside its words, a text field and a search field alike: the button that empties it.
- [SessionElement](tiers/SessionElement.md) - What a scene and a window report of the user's attention: coming to the front, leaving it, going out of sight.
- [HoverElement](tiers/HoverElement.md) - What an element the pointer comes over and leaves reports: a view, an item on a bar.
- [PressElement](tiers/PressElement.md) - What a control held down and let go of reports: a button, a slider, a bar's button.
- [ControlContentElement](tiers/ControlContentElement.md) - What a control standing an author's views in place of its words and picture has - a button's, a toggle's, a link's.
- [PresentedElement](tiers/PresentedElement.md) - What a page shown over the one beneath it holds and reports: a sheet, a popover.
- [PopupElement](tiers/PopupElement.md) - What a control whose choices open over the page holds and reports - a picker, a date's and a time's: whether they show, and their opening and closing.
- [ToggleElement](tiers/ToggleElement.md) - What a control turned on and off holds and reports: a check box, a switch, a menu's and a toolbar's toggle.
- [ChoiceElement](tiers/ChoiceElement.md) - What one value chosen out of a list holds and reports: a picker's, and a picker's options in a menu.
- [TextColorElement](tiers/TextColorElement.md) - The color of text, wherever it is drawn.
- [FontElement](tiers/FontElement.md) - The font text is drawn in: its step of the platform's type ramp, its family, its size, its weight and slant, and whether it follows the user's text-size setting.
- [TextAlignmentElement](tiers/TextAlignmentElement.md) - Where text sits across the space its own element was given.
- [LineHeightElement](tiers/LineHeightElement.md) - How far apart the lines of text are.
- [LetterSpacingElement](tiers/LetterSpacingElement.md) - The space between the letters of words an element draws as written - a text, a button's caption, a run.
- [TextDecorationsElement](tiers/TextDecorationsElement.md) - The lines drawn through or under text.
- [PaddingElement](tiers/PaddingElement.md) - The space kept inside an element, around what it holds.
- [BorderElement](tiers/BorderElement.md) - What an element draws of its own box: the shape its background, its outline and its cut follow, and the outline.
- [SafeAreaElement](tiers/SafeAreaElement.md) - An element that may run under what stands over its page, as a page's own content: a layout, a scroller, a list.
- [DividedElement](tiers/DividedElement.md) - What divides its room into panels the user resizes: the room each divider takes between neighboring panels.
- [ContentModeElement](tiers/ContentModeElement.md) - How what an element draws fills the room it was given: a picture, a shape.
- [TintElement](tiers/TintElement.md) - A control's one accent color.
- [LanguageElement](tiers/LanguageElement.md) - The language a branch of the interface is written in: the one a screen reader speaks its words in, and whose rules set them - where they break, how they hyphenate.
- [KeyboardElement](tiers/KeyboardElement.md) - A field the user types into, which hears the keys it takes while it holds the keyboard.
- [FocusElement](tiers/FocusElement.md) - An element that takes the keyboard focus itself - a field, a button, a list - and so holds the keyboard.
- [RefreshElement](tiers/RefreshElement.md) - An element the user pulls to refresh what it shows - a scroller, a list.
- [BarElement](tiers/BarElement.md) - What an arrangement declares of the bar while it stands on the visible path: its look.
- [BottomBarElement](tiers/BottomBarElement.md) - What an arrangement declares of the bar at its pages' foot apart from the one at their top: `BarElementContract` is the top's, and a word said of both bars stands in each.
- [ActionElement](tiers/ActionElement.md) - What an item that acts has - a menu's entry, a toolbar's button: what choosing it does, and how the platform marks it.
- [ButtonMenuElement](tiers/ButtonMenuElement.md) - What a button that holds a menu has - a button's, a toolbar button's: how its menu opens, and whether the arrow saying so shows.
- [TextAndIconElement](tiers/TextAndIconElement.md) - What an element showing words and a picture has - a button, a bar's item: which of them show.
- [IconPlacementElement](tiers/IconPlacementElement.md) - Where an element's picture stands beside its words, and how large: the side, the gap and the square it stands in.
- [PageElement](tiers/PageElement.md) - What a page shows about itself - a title and a picture where another container presents it as an item, and what it stands on - the links its window is given and whether that window may close.
- [OpenedLinkElement](tiers/OpenedLinkElement.md) - What hears the links its window is given: a link opened into the application - one chosen elsewhere, its scheme the application's - goes to the window it names, else the one the user came to last, and every page and arrangement there that hears links takes it.
- [WindowCloseElement](tiers/WindowCloseElement.md) - What is asked before its window closes: a page, and an arrangement standing where a page stands, that answers whether the window it stands in may close - asked by its user's request and by a program's `close()` alike, once for every request made while it answers.
<!-- tiers:end -->

## Layers

Which layer realizes an element or a member - the word each page and each row uses.

<!-- layers:begin -->
- `native` - Every base host presents it with its native toolkit.
- `adaptive` - Every base host presents it by its platform's conventions, keeping StateUI's state contract.
- `stateUI` - StateUI decides its geometry, its arrangement or its composition - in the core or the shared host layer - and a host draws what was decided.
- `structure` - It carries structure or protocol data rather than configuring a visual platform object.
- `provider` - An optional provider supplies it: a package, or the application that registers it with its hosts.
<!-- layers:end -->
