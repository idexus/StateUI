# Control dictionary

Every element StateUI declares - each control, and each part an application, its windows and its pages are made of - member by member, with what each target host's tests proved of it.

A page is its element's contract rendered: the members it declares itself, then one section per tier it wears, each linking that tier's page. Every member shows its kind - a property, an event or an act - its value, the layer that realizes it, and a mark for each platform, because a host realizes the same inherited member differently on different elements: a background is a layer color on a label and a drawn fill on an outlined layout.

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

A host's column is its tests' verdicts: each host's suite runs the conformance families - one for each contract, a case for every cell of every page - and writes what each said under `exports/marks/<host>/`, one line a member of an element, read here. A host's register - its records, what its runtime registers, what it never has - decides whether a case runs and what its verdict says, and nothing it declares marks a cell by itself. A tier's member is marked on every element wearing the tier, each by its own case. What the hosts note of a member stands in a row beneath it, across every cell but its name, a line for each thing noted, the hosts noting it named before it: `AppKit, UIKit: …`. Nothing on a page is written by hand: `ControlDictionaryTests` fails when a page or a table below differs from the contracts and the verdicts, or when a verdict names what no contract declares, and `STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests` writes them again.

## Controls

The elements a layout positions - every one wears [View](tiers/View.md).

<!-- controls:begin -->
| Control | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Button](Button.md) | 114 | 66 ✅ · 3 ☑️ · 39 ✓ · 4 – | 63 ✅ · 2 ☑️ · 41 ✓ · 5 – | 82 ✅ · 6 ☑️ · 13 ✓ · 5 – | 74 ✅ · 2 ☑️ · 30 ✓ · 6 – | 76 ✅ · 3 ☑️ · 27 ✓ · 6 – | 87 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Canvas](Canvas.md) | 83 | 42 ✅ · 3 ☑️ · 37 ✓ · 1 – | 41 ✅ · 2 ☑️ · 37 ✓ · 1 – | 63 ✅ · 4 ☑️ · 10 ✓ · 3 – | 43 ✅ · 2 ☑️ · 29 ✓ · 6 – | 50 ✅ · 3 ☑️ · 22 ✓ · 6 – | 56 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Capsule](Capsule.md) | 90 | 49 ✅ · 3 ☑️ · 37 ✓ · 1 – | 47 ✅ · 3 ☑️ · 37 ✓ · 1 – | 70 ✅ · 5 ☑️ · 10 ✓ · 2 – | 49 ✅ · 3 ☑️ · 30 ✓ · 6 – | 56 ✅ · 4 ☑️ · 22 ✓ · 6 – | 62 ✅ · 2 ☑️ · 21 ✓ · 3 – |
| [CheckBox](CheckBox.md) | 93 | 51 ✅ · 3 ☑️ · 37 ✓ · 2 – | 44 ✅ · 2 ☑️ · 40 ✓ · 5 – | 69 ✅ · 5 ☑️ · 12 ✓ · 4 – | 55 ✅ · 2 ☑️ · 28 ✓ · 6 – | 57 ✅ · 3 ☑️ · 25 ✓ · 6 – | 66 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [ColorPicker](ColorPicker.md) | 90 | 48 ✅ · 3 ☑️ · 37 ✓ · 2 – | 42 ✅ · 2 ☑️ · 39 ✓ · 5 – | 88 – | 52 ✅ · 2 ☑️ · 28 ✓ · 6 – | 55 ✅ · 3 ☑️ · 24 ✓ · 6 – | 62 ✅ · 1 ☑️ · 21 ✓ · 4 – |
| [DatePicker](DatePicker.md) | 102 | 53 ✅ · 3 ☑️ · 38 ✓ · 8 – | 43 ✅ · 2 ☑️ · 39 ✓ · 12 – | 74 ✅ · 5 ☑️ · 15 ✓ · 4 – | 62 ✅ · 4 ☑️ · 28 ✓ · 6 – | 64 ✅ · 6 ☑️ · 24 ✓ · 6 – | 70 ✅ · 1 ☑️ · 21 ✓ · 7 – |
| [Ellipse](Ellipse.md) | 90 | 49 ✅ · 3 ☑️ · 37 ✓ · 1 – | 47 ✅ · 3 ☑️ · 37 ✓ · 1 – | 70 ✅ · 5 ☑️ · 10 ✓ · 2 – | 49 ✅ · 3 ☑️ · 30 ✓ · 6 – | 56 ✅ · 4 ☑️ · 22 ✓ · 6 – | 62 ✅ · 2 ☑️ · 21 ✓ · 3 – |
| [Grid](Grid.md) | 96 | 55 ✅ · 2 ☑️ · 37 ✓ · 1 – | 51 ✅ · 2 ☑️ · 39 ✓ · 1 – | 76 ✅ · 4 ☑️ · 12 ✓ · 2 – | 58 ✅ · 2 ☑️ · 28 ✓ · 5 – | 60 ✅ · 3 ☑️ · 24 ✓ · 7 – | 69 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [HStack](HStack.md) | 96 | 56 ✅ · 2 ☑️ · 36 ✓ · 1 – | 51 ✅ · 2 ☑️ · 39 ✓ · 1 – | 76 ✅ · 4 ☑️ · 12 ✓ · 2 – | 59 ✅ · 2 ☑️ · 27 ✓ · 5 – | 60 ✅ · 3 ☑️ · 24 ✓ · 7 – | 69 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Image](Image.md) | 85 | 43 ✅ · 3 ☑️ · 37 ✓ · 1 – | 42 ✅ · 2 ☑️ · 37 ✓ · 1 – | 64 ✅ · 4 ☑️ · 10 ✓ · 2 – | 44 ✅ · 2 ☑️ · 30 ✓ · 6 – | 51 ✅ · 3 ☑️ · 22 ✓ · 6 – | 57 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [ItemsView](ItemsView.md) | 100 | 51 ✅ · 3 ☑️ · 41 ✓ · 5 – | 48 ✅ · 2 ☑️ · 43 ✓ · 5 – | 77 ✅ · 4 ☑️ · 13 ✓ · 3 – | 59 ✅ · 2 ☑️ · 28 ✓ · 9 – | 62 ✅ · 3 ☑️ · 24 ✓ · 9 – | 69 ✅ · 1 ☑️ · 22 ✓ · 6 – |
| [Line](Line.md) | 91 | 50 ✅ · 3 ☑️ · 37 ✓ · 1 – | 49 ✅ · 2 ☑️ · 37 ✓ · 1 – | 72 ✅ · 4 ☑️ · 10 ✓ · 2 – | 51 ✅ · 2 ☑️ · 30 ✓ · 6 – | 58 ✅ · 3 ☑️ · 22 ✓ · 6 – | 64 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Link](Link.md) | 92 | 49 ✅ · 3 ☑️ · 38 ✓ · 2 – | 43 ✅ · 2 ☑️ · 40 ✓ · 5 – | 67 ✅ · 5 ☑️ · 13 ✓ · 4 – | 53 ✅ · 2 ☑️ · 29 ✓ · 6 – | 56 ✅ · 3 ☑️ · 25 ✓ · 6 – | 64 ✅ · 1 ☑️ · 22 ✓ · 3 – |
| [Map](Map.md) | 90 | 47 ✅ · 3 ☑️ · 38 ✓ · 2 – | 46 ✅ · 2 ☑️ · 38 ✓ · 2 – | 88 🧩 | 88 🧩 | 88 🧩 | 88 🧩 |
| [MotionLayout](MotionLayout.md) | 98 | 53 ✅ · 2 ☑️ · 37 ✓ · 2 – | 51 ✅ · 2 ☑️ · 39 ✓ · 2 – | 74 ✅ · 4 ☑️ · 12 ✓ · 3 – | 57 ✅ · 2 ☑️ · 28 ✓ · 8 – | 58 ✅ · 3 ☑️ · 24 ✓ · 8 – | 70 ✅ · 1 ☑️ · 21 ✓ · 4 – |
| [Path](Path.md) | 93 | 52 ✅ · 3 ☑️ · 37 ✓ · 1 – | 50 ✅ · 3 ☑️ · 37 ✓ · 1 – | 73 ✅ · 5 ☑️ · 10 ✓ · 2 – | 52 ✅ · 3 ☑️ · 30 ✓ · 6 – | 59 ✅ · 4 ☑️ · 22 ✓ · 6 – | 65 ✅ · 2 ☑️ · 21 ✓ · 3 – |
| [Picker](Picker.md) | 104 | 57 ✅ · 3 ☑️ · 38 ✓ · 3 – | 48 ✅ · 3 ☑️ · 43 ✓ · 5 – | 75 ✅ · 5 ☑️ · 12 ✓ · 5 – | 66 ✅ · 2 ☑️ · 28 ✓ · 6 – | 63 ✅ · 3 ☑️ · 24 ✓ · 12 – | 57 ✅ · 20 ✓ · 16 – |
| [Polygon](Polygon.md) | 94 | 53 ✅ · 3 ☑️ · 37 ✓ · 1 – | 51 ✅ · 3 ☑️ · 37 ✓ · 1 – | 74 ✅ · 5 ☑️ · 10 ✓ · 2 – | 53 ✅ · 3 ☑️ · 30 ✓ · 6 – | 60 ✅ · 4 ☑️ · 22 ✓ · 6 – | 66 ✅ · 2 ☑️ · 21 ✓ · 3 – |
| [Polyline](Polyline.md) | 94 | 53 ✅ · 3 ☑️ · 37 ✓ · 1 – | 51 ✅ · 3 ☑️ · 37 ✓ · 1 – | 74 ✅ · 5 ☑️ · 10 ✓ · 2 – | 53 ✅ · 3 ☑️ · 30 ✓ · 6 – | 60 ✅ · 4 ☑️ · 22 ✓ · 6 – | 66 ✅ · 2 ☑️ · 21 ✓ · 3 – |
| [ProgressBar](ProgressBar.md) | 84 | 41 ✅ · 3 ☑️ · 37 ✓ · 3 – | 41 ✅ · 2 ☑️ · 37 ✓ · 2 – | 65 ✅ · 4 ☑️ · 10 ✓ · 2 – | 46 ✅ · 2 ☑️ · 28 ✓ · 6 – | 50 ✅ · 3 ☑️ · 23 ✓ · 6 – | 57 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Rectangle](Rectangle.md) | 93 | 54 ✅ · 3 ☑️ · 35 ✓ · 1 – | 52 ✅ · 3 ☑️ · 35 ✓ · 1 – | 73 ✅ · 5 ☑️ · 10 ✓ · 2 – | 52 ✅ · 3 ☑️ · 30 ✓ · 6 – | 61 ✅ · 4 ☑️ · 20 ✓ · 6 – | 67 ✅ · 2 ☑️ · 19 ✓ · 3 – |
| [ScrollView](ScrollView.md) | 99 | 49 ✅ · 4 ☑️ · 38 ✓ · 8 – | 50 ✅ · 2 ☑️ · 39 ✓ · 4 – | 73 ✅ · 4 ☑️ · 13 ✓ · 6 – | 58 ✅ · 2 ☑️ · 28 ✓ · 9 – | 61 ✅ · 3 ☑️ · 24 ✓ · 9 – | 66 ✅ · 1 ☑️ · 21 ✓ · 9 – |
| [SearchField](SearchField.md) | 112 | 61 ✅ · 5 ☑️ · 37 ✓ · 6 – | 67 ✅ · 2 ☑️ · 39 ✓ · 2 – | 89 ✅ · 5 ☑️ · 12 ✓ · 2 – | 68 ✅ · 6 ☑️ · 28 ✓ · 8 – | 71 ✅ · 5 ☑️ · 28 ✓ · 6 – | 85 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Separator](Separator.md) | 82 | 40 ✅ · 3 ☑️ · 37 ✓ · 2 – | 39 ✅ · 2 ☑️ · 37 ✓ · 2 – | 63 ✅ · 4 ☑️ · 10 ✓ · 2 – | 42 ✅ · 2 ☑️ · 29 ✓ · 6 – | 49 ✅ · 3 ☑️ · 22 ✓ · 6 – | 55 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Slider](Slider.md) | 94 | 49 ✅ · 3 ☑️ · 37 ✓ · 3 – | 44 ✅ · 2 ☑️ · 41 ✓ · 5 – | 69 ✅ · 4 ☑️ · 12 ✓ · 6 – | 54 ✅ · 2 ☑️ · 28 ✓ · 6 – | 56 ✅ · 3 ☑️ · 25 ✓ · 8 – | 67 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Spacer](Spacer.md) | 85 | 45 ✅ · 2 ☑️ · 37 ✓ · 1 – | 43 ✅ · 2 ☑️ · 37 ✓ · 1 – | 67 ✅ · 4 ☑️ · 10 ✓ · 2 – | 47 ✅ · 2 ☑️ · 30 ✓ · 4 – | 52 ✅ · 3 ☑️ · 22 ✓ · 6 – | 58 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Spinner](Spinner.md) | 84 | 40 ✅ · 3 ☑️ · 38 ✓ · 3 – | 41 ✅ · 2 ☑️ · 37 ✓ · 2 – | 65 ✅ · 4 ☑️ · 10 ✓ · 2 – | 43 ✅ · 3 ☑️ · 29 ✓ · 6 – | 51 ✅ · 3 ☑️ · 22 ✓ · 6 – | 57 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Stepper](Stepper.md) | 92 | 50 ✅ · 3 ☑️ · 37 ✓ · 2 – | 44 ✅ · 2 ☑️ · 39 ✓ · 5 – | 67 ✅ · 4 ☑️ · 12 ✓ · 6 – | 53 ✅ · 3 ☑️ · 28 ✓ · 6 – | 57 ✅ · 3 ☑️ · 24 ✓ · 6 – | 65 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Surface](Surface.md) | 85 | 45 ✅ · 2 ☑️ · 37 ✓ · 1 – | 43 ✅ · 2 ☑️ · 37 ✓ · 1 – | 67 ✅ · 4 ☑️ · 10 ✓ · 2 – | 47 ✅ · 2 ☑️ · 30 ✓ · 4 – | 52 ✅ · 3 ☑️ · 22 ✓ · 6 – | 58 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Switch](Switch.md) | 93 | 50 ✅ · 3 ☑️ · 37 ✓ · 3 – | 45 ✅ · 2 ☑️ · 39 ✓ · 5 – | 68 ✅ · 5 ☑️ · 12 ✓ · 4 – | 55 ✅ · 2 ☑️ · 28 ✓ · 6 – | 57 ✅ · 3 ☑️ · 25 ✓ · 6 – | 66 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [Text](Text.md) | 100 | 57 ✅ · 4 ☑️ · 37 ✓ · 1 – | 57 ✅ · 2 ☑️ · 37 ✓ · 1 – | 80 ✅ · 5 ☑️ · 10 ✓ · 1 – | 61 ✅ · 2 ☑️ · 29 ✓ · 6 – | 66 ✅ · 4 ☑️ · 23 ✓ · 5 – | 73 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [TextEditor](TextEditor.md) | 111 | 67 ✅ · 4 ☑️ · 37 ✓ · 3 – | 66 ✅ · 2 ☑️ · 39 ✓ · 2 – | 88 ✅ · 5 ☑️ · 12 ✓ · 2 – | 72 ✅ · 3 ☑️ · 28 ✓ · 6 – | 70 ✅ · 5 ☑️ · 28 ✓ · 6 – | 84 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [TextField](TextField.md) | 114 | 65 ✅ · 5 ☑️ · 37 ✓ · 4 – | 69 ✅ · 2 ☑️ · 39 ✓ · 2 – | 90 ✅ · 5 ☑️ · 12 ✓ · 3 – | 72 ✅ · 5 ☑️ · 28 ✓ · 6 – | 72 ✅ · 5 ☑️ · 28 ✓ · 7 – | 86 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [TimePicker](TimePicker.md) | 100 | 51 ✅ · 3 ☑️ · 38 ✓ · 8 – | 44 ✅ · 2 ☑️ · 39 ✓ · 9 – | 74 ✅ · 5 ☑️ · 13 ✓ · 4 – | 57 ✅ · 3 ☑️ · 28 ✓ · 6 – | 63 ✅ · 3 ☑️ · 25 ✓ · 6 – | 68 ✅ · 1 ☑️ · 21 ✓ · 7 – |
| [VStack](VStack.md) | 93 | 52 ✅ · 2 ☑️ · 37 ✓ · 1 – | 49 ✅ · 2 ☑️ · 38 ✓ · 1 – | 74 ✅ · 4 ☑️ · 11 ✓ · 2 – | 55 ✅ · 2 ☑️ · 28 ✓ · 5 – | 58 ✅ · 3 ☑️ · 23 ✓ · 7 – | 66 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| [WebView](WebView.md) | 98 | 55 ✅ · 3 ☑️ · 38 ✓ · 2 – | 52 ✅ · 2 ☑️ · 40 ✓ · 2 – | 74 ✅ · 4 ☑️ · 12 ✓ · 5 – | 55 ✅ · 13 ✓ · 26 – | 63 ✅ · 3 ☑️ · 24 ✓ · 6 – | 65 ✅ · 1 ☑️ · 21 ✓ · 6 – |
| [ZStack](ZStack.md) | 92 | 51 ✅ · 2 ☑️ · 37 ✓ · 1 – | 47 ✅ · 2 ☑️ · 39 ✓ · 1 – | 72 ✅ · 4 ☑️ · 12 ✓ · 2 – | 54 ✅ · 2 ☑️ · 28 ✓ · 5 – | 56 ✅ · 3 ☑️ · 24 ✓ · 7 – | 65 ✅ · 1 ☑️ · 21 ✓ · 3 – |
| ✅ |  | 1899 | 1801 | 2548 | 1980 | 2126 | 2389 |
| ✓ |  | 1380 | 1424 | 397 | 1019 | 853 | 755 |
| – |  | 93 | 104 | 192 | 238 | 236 | 143 |
| **Met** | 3506 | **3372** | **3329** | **3137** | **3237** | **3215** | **3287** |
| 🧩 |  | 0 | 0 | 88 | 88 | 88 | 88 |
<!-- controls:end -->

## Application structure

The scene, the window and the page an application is made of, the arrangements a page can be, the entries of its toolbar and menus, and the slots and parts the others hold.

<!-- structure:begin -->
| Part | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Anchor](Anchor.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Application](Application.md) | 23 | 11 ✅ · 11 ✓ · 1 – | 13 ✅ · 10 ✓ | 10 ✅ · 1 ☑️ · 11 ✓ · 1 – | 18 ✅ · 4 ✓ · 1 – | 15 ✅ · 6 ✓ · 1 – | 16 ✅ · 1 ☑️ · 6 ✓ |
| [BottomView](BottomView.md) | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ☑️ | 1 ✅ |
| [ButtonMenu](ButtonMenu.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ContextMenu](ContextMenu.md) | 0 | ◐ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [MapMarker](MapMarker.md) | 6 | 6 ✅ | 4 ✅ · 2 ✓ | 6 🧩 | 6 🧩 | 6 🧩 | 6 🧩 |
| [Menu](Menu.md) | 2 | 2 ✅ | 1 ✅ · 1 ☑️ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [MenuBar](MenuBar.md) | 1 | 1 ✓ | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [MenuItem](MenuItem.md) | 7 | 6 ✅ · 1 ☑️ | 5 ✅ · 1 ☑️ | 5 ✅ · 1 – | 6 ✅ | 4 ✅ · 2 – | 6 ✅ |
| [MenuSeparator](MenuSeparator.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuToggle](MenuToggle.md) | 7 | 6 ✅ · 1 ☑️ | 5 ✅ · 1 ☑️ | 5 ✅ · 1 – | 6 ✅ | 5 ✅ · 1 – | 6 ✅ |
| [NavigationStack](NavigationStack.md) | 11 | 3 ✅ · 3 ☑️ · 2 ✓ · 2 – | 3 ✅ | 3 ✅ | 2 ✅ · 1 ✓ | 2 ✅ · 1 – | 3 ✅ |
| [Overlay](Overlay.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Page](Page.md) | 14 | 10 ✅ · 1 ✓ | 12 ✅ | 11 ✅ · 1 – | 11 ✅ · 1 – | 10 ✅ · 2 – | 11 ✅ |
| [Popover](Popover.md) | 2 | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 2 ✅ |
| [Scene](Scene.md) | 4 | 4 ✅ | 3 ✅ | 3 ✅ | 4 ✅ | 4 ✅ | 3 ✅ · 1 – |
| [Sheet](Sheet.md) | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [SidebarView](SidebarView.md) | 14 | 7 ✅ · 3 ☑️ · 1 ✓ · 3 – |  |  |  |  |  |
| [TabView](TabView.md) | 12 | 4 ✅ · 3 ☑️ · 2 ✓ · 2 – | 4 ✅ | 4 ✅ | 4 ✅ | 3 ✅ · 1 – | 4 ✅ |
| [TextSpan](TextSpan.md) | 12 | 11 ✅ · 1 – | 11 ✅ | 9 ✅ · 1 – | 10 ✅ · 1 – | 11 ✅ | 11 ✅ |
| [TextSpans](TextSpans.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [TitleView](TitleView.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ToolbarButton](ToolbarButton.md) | 27 | 5 ✅ · 2 ✓ · 18 – | 5 ✅ · 1 ☑️ · 1 ✓ · 18 – | 6 ✅ · 1 ☑️ · 17 – | 7 ✅ · 2 ✓ · 16 – | 8 ✅ · 1 ✓ · 16 – | 25 ✅ |
| [ToolbarGroup](ToolbarGroup.md) | 16 | 6 ✅ · 10 – | 6 ✅ · 9 – | 5 ✅ · 1 ☑️ · 9 – | 7 ✅ · 8 – | 6 ✅ · 9 – | 14 ✅ · 1 – |
| [ToolbarLabel](ToolbarLabel.md) | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [ToolbarToggle](ToolbarToggle.md) | 26 | 7 ✅ · 18 – | 7 ✅ · 17 – | 6 ✅ · 1 ☑️ · 16 – | 6 ✅ · 2 ✓ · 16 – | 8 ✅ · 16 – | 24 ✅ |
| [Window](Window.md) | 22 | 14 ✅ · 2 ☑️ · 5 ✓ | 3 ✅ · 4 ✓ · 8 – | 2 ✅ · 1 ☑️ · 4 ✓ · 12 – | 16 ✅ · 5 ✓ | 8 ✅ · 2 ☑️ · 4 ✓ · 7 – | 3 ✅ · 4 ✓ · 14 – |
| ✅ |  | 108 | 88 | 78 | 106 | 92 | 136 |
| ✓ |  | 26 | 19 | 16 | 15 | 12 | 10 |
| – |  | 55 | 52 | 59 | 43 | 56 | 16 |
| **Met** | 211 | **189** | **159** | **153** | **164** | **160** | **162** |
| 🧩 |  | 0 | 0 | 6 | 6 | 6 | 6 |
<!-- structure:end -->

## Tiers

Members many elements share, declared once.

<!-- tiers:begin -->
- [AutomationElement](tiers/AutomationElement.md) - What an element the platform's automation meets has - a drawn element, a menu's entry or a bar's item, an arrangement of pages: the name automation finds it by.
- [VisualElement](tiers/VisualElement.md) - What every drawn element has: its size and its bounds, how it is shown and turned, whether it answers input, the control states it enters, and what a screen reader says about it.
- [View](tiers/View.md) - What every view a layout positions has: where it sits in its layout, the space kept around it, and the gestures, drags and frame reports it answers.
- [Layout](tiers/Layout.md) - What every layout has: the edges it runs under what stands over its page on, whether its children are clipped or let input through, and how its children come onto the places it gives them.
- [Stack](tiers/Stack.md) - What both stacks have: the space between their children.
- [TextInput](tiers/TextInput.md) - What every field a user types into has: the text's limits and caret, the keyboard it asks for, and the placeholder shown while it is empty.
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
- [SessionElement](tiers/SessionElement.md) - What a scene and a window report of the user's attention: coming to the front, leaving it, going out of sight.
- [HoverElement](tiers/HoverElement.md) - What an element the pointer comes over and leaves reports: a view, an item on a bar.
- [PressElement](tiers/PressElement.md) - What a control held down and let go of reports: a button, a slider, a bar's button.
- [PresentedElement](tiers/PresentedElement.md) - What a page shown over the one beneath it holds and reports: a sheet, a popover.
- [PopupElement](tiers/PopupElement.md) - What a control whose choices open over the page holds and reports - a picker, a date's and a time's: whether they show, and their opening and closing.
- [ToggleElement](tiers/ToggleElement.md) - What a control turned on and off holds and reports: a check box, a switch, a menu's and a toolbar's toggle.
- [TextColorElement](tiers/TextColorElement.md) - The color of text, wherever it is drawn.
- [FontElement](tiers/FontElement.md) - The font text is drawn in: its step of the platform's type ramp, its family, its size, its weight and slant, and whether it follows the user's text-size setting.
- [TextAlignmentElement](tiers/TextAlignmentElement.md) - Where text sits across the space its own element was given.
- [LineHeightElement](tiers/LineHeightElement.md) - How far apart the lines of text are.
- [LetterSpacingElement](tiers/LetterSpacingElement.md) - The space between the letters of words an element draws as written - a text, a button's caption, a run.
- [TextDecorationsElement](tiers/TextDecorationsElement.md) - The lines drawn through or under text.
- [PaddingElement](tiers/PaddingElement.md) - The space kept inside an element, around what it holds.
- [BorderElement](tiers/BorderElement.md) - What an element draws of its own box: the shape its background, its outline and its cut follow, and the outline.
- [ContentModeElement](tiers/ContentModeElement.md) - How what an element draws fills the room it was given: a picture, a shape.
- [TintElement](tiers/TintElement.md) - A control's one accent color.
- [LanguageElement](tiers/LanguageElement.md) - The language a branch of the interface is written in: the one a screen reader speaks its words in, and whose rules set them - where they break, how they hyphenate.
- [KeyboardElement](tiers/KeyboardElement.md) - An element that can hold the keyboard - a control taking the focus, or a layout holding the view that does - and so hear the keys it takes.
- [FocusElement](tiers/FocusElement.md) - An element that takes the keyboard focus itself - a field, a button, a list - and so holds the keyboard.
- [RefreshElement](tiers/RefreshElement.md) - An element the user pulls to refresh what it shows - a scroller, a list.
- [BarElement](tiers/BarElement.md) - What an arrangement declares of the bar while it stands on the visible path: its look.
- [ActionElement](tiers/ActionElement.md) - What an item that acts has - a menu's entry, a toolbar's button: what choosing it does, and how the platform marks it.
- [ButtonMenuElement](tiers/ButtonMenuElement.md) - What a button that holds a menu has - a button's, a toolbar button's: how its menu opens, and whether the arrow saying so shows.
- [TextAndIconElement](tiers/TextAndIconElement.md) - What an element showing words and a picture has - a button, a bar's item: whether its words stand beside its picture.
- [PageElement](tiers/PageElement.md) - What a page shows about itself - a title and a picture where another container presents it as an item, and what it stands on - and the links its window is given.
- [OpenedLinkElement](tiers/OpenedLinkElement.md) - What hears the links its window is given: a link opened into the application - one chosen elsewhere, its scheme the application's - goes to the window it names, else the one the user came to last, and every page and arrangement there that hears links takes it.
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
