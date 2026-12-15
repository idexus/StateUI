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
| [Button](Button.md) | 120 | 70 ✅ · 3 ☑️ · 41 ✓ · 4 – | 69 ✅ · 2 ☑️ · 43 ✓ · 5 – | 89 ✅ · 8 ☑️ · 15 ✓ · 5 – | 79 ✅ · 3 ☑️ · 32 ✓ · 6 – | 81 ✅ · 3 ☑️ · 29 ✓ · 7 – | 92 ✅ · 2 ☑️ · 23 ✓ · 3 – |
| [Canvas](Canvas.md) | 85 | 43 ✅ · 3 ☑️ · 38 ✓ · 1 – | 43 ✅ · 3 ☑️ · 38 ✓ · 1 – | 65 ✅ · 5 ☑️ · 11 ✓ · 3 – | 45 ✅ · 3 ☑️ · 30 ✓ · 6 – | 52 ✅ · 3 ☑️ · 23 ✓ · 7 – | 58 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Capsule](Capsule.md) | 92 | 50 ✅ · 3 ☑️ · 38 ✓ · 1 – | 49 ✅ · 4 ☑️ · 38 ✓ · 1 – | 72 ✅ · 6 ☑️ · 11 ✓ · 2 – | 51 ✅ · 3 ☑️ · 31 ✓ · 7 – | 58 ✅ · 4 ☑️ · 23 ✓ · 7 – | 64 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [ColorPicker](ColorPicker.md) | 92 | 49 ✅ · 3 ☑️ · 38 ✓ · 2 – | 44 ✅ · 3 ☑️ · 40 ✓ · 5 – | 92 – | 54 ✅ · 3 ☑️ · 29 ✓ · 6 – | 57 ✅ · 3 ☑️ · 25 ✓ · 7 – | 64 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [DatePicker](DatePicker.md) | 104 | 54 ✅ · 3 ☑️ · 39 ✓ · 8 – | 45 ✅ · 2 ☑️ · 40 ✓ · 13 – | 76 ✅ · 6 ☑️ · 16 ✓ · 4 – | 64 ✅ · 5 ☑️ · 29 ✓ · 6 – | 66 ✅ · 6 ☑️ · 25 ✓ · 7 – | 72 ✅ · 2 ☑️ · 22 ✓ · 7 – |
| [Ellipse](Ellipse.md) | 92 | 50 ✅ · 3 ☑️ · 38 ✓ · 1 – | 49 ✅ · 4 ☑️ · 38 ✓ · 1 – | 72 ✅ · 6 ☑️ · 11 ✓ · 2 – | 51 ✅ · 3 ☑️ · 31 ✓ · 7 – | 58 ✅ · 4 ☑️ · 23 ✓ · 7 – | 64 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Grid](Grid.md) | 101 | 59 ✅ · 2 ☑️ · 38 ✓ · 1 – | 56 ✅ · 3 ☑️ · 40 ✓ · 1 – | 81 ✅ · 5 ☑️ · 13 ✓ · 2 – | 63 ✅ · 3 ☑️ · 29 ✓ · 4 – | 66 ✅ · 2 ☑️ · 25 ✓ · 7 – | 74 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Image](Image.md) | 88 | 45 ✅ · 3 ☑️ · 38 ✓ · 1 – | 46 ✅ · 3 ☑️ · 38 ✓ · 1 – | 68 ✅ · 5 ☑️ · 11 ✓ · 2 – | 48 ✅ · 2 ☑️ · 31 ✓ · 7 – | 54 ✅ · 3 ☑️ · 23 ✓ · 7 – | 60 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [ItemsView](ItemsView.md) | 102 | 52 ✅ · 3 ☑️ · 42 ✓ · 5 – | 50 ✅ · 3 ☑️ · 44 ✓ · 5 – | 79 ✅ · 5 ☑️ · 14 ✓ · 3 – | 61 ✅ · 3 ☑️ · 29 ✓ · 9 – | 64 ✅ · 2 ☑️ · 25 ✓ · 10 – | 71 ✅ · 2 ☑️ · 23 ✓ · 6 – |
| [Line](Line.md) | 93 | 51 ✅ · 3 ☑️ · 38 ✓ · 1 – | 51 ✅ · 3 ☑️ · 38 ✓ · 1 – | 74 ✅ · 5 ☑️ · 11 ✓ · 2 – | 53 ✅ · 2 ☑️ · 31 ✓ · 7 – | 60 ✅ · 3 ☑️ · 23 ✓ · 7 – | 66 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Map](Map.md) | 92 | 48 ✅ · 3 ☑️ · 39 ✓ · 2 – | 48 ✅ · 3 ☑️ · 39 ✓ · 2 – | 92 🧩 | 92 🧩 | 92 🧩 | 92 🧩 |
| [Path](Path.md) | 95 | 53 ✅ · 3 ☑️ · 38 ✓ · 1 – | 52 ✅ · 4 ☑️ · 38 ✓ · 1 – | 75 ✅ · 6 ☑️ · 11 ✓ · 2 – | 54 ✅ · 3 ☑️ · 31 ✓ · 7 – | 61 ✅ · 4 ☑️ · 23 ✓ · 7 – | 67 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Picker](Picker.md) | 106 | 58 ✅ · 3 ☑️ · 39 ✓ · 3 – | 50 ✅ · 4 ☑️ · 44 ✓ · 5 – | 77 ✅ · 6 ☑️ · 13 ✓ · 5 – | 68 ✅ · 3 ☑️ · 29 ✓ · 6 – | 65 ✅ · 3 ☑️ · 25 ✓ · 13 – | 59 ✅ · 1 ☑️ · 21 ✓ · 16 – |
| [PlacementLayout](PlacementLayout.md) | 101 | 55 ✅ · 2 ☑️ · 38 ✓ · 2 – | 54 ✅ · 3 ☑️ · 40 ✓ · 2 – | 77 ✅ · 5 ☑️ · 13 ✓ · 3 – | 60 ✅ · 3 ☑️ · 29 ✓ · 7 – | 61 ✅ · 2 ☑️ · 25 ✓ · 8 – | 73 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [Polygon](Polygon.md) | 96 | 54 ✅ · 3 ☑️ · 38 ✓ · 1 – | 53 ✅ · 4 ☑️ · 38 ✓ · 1 – | 76 ✅ · 6 ☑️ · 11 ✓ · 2 – | 55 ✅ · 3 ☑️ · 31 ✓ · 7 – | 62 ✅ · 4 ☑️ · 23 ✓ · 7 – | 68 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Polyline](Polyline.md) | 96 | 54 ✅ · 3 ☑️ · 38 ✓ · 1 – | 53 ✅ · 4 ☑️ · 38 ✓ · 1 – | 76 ✅ · 6 ☑️ · 11 ✓ · 2 – | 55 ✅ · 3 ☑️ · 31 ✓ · 7 – | 62 ✅ · 4 ☑️ · 23 ✓ · 7 – | 68 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [ProgressBar](ProgressBar.md) | 86 | 42 ✅ · 3 ☑️ · 38 ✓ · 3 – | 43 ✅ · 3 ☑️ · 38 ✓ · 2 – | 67 ✅ · 5 ☑️ · 11 ✓ · 2 – | 48 ✅ · 2 ☑️ · 29 ✓ · 7 – | 52 ✅ · 3 ☑️ · 24 ✓ · 7 – | 59 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Rectangle](Rectangle.md) | 95 | 55 ✅ · 3 ☑️ · 36 ✓ · 1 – | 54 ✅ · 4 ☑️ · 36 ✓ · 1 – | 75 ✅ · 6 ☑️ · 11 ✓ · 2 – | 54 ✅ · 3 ☑️ · 31 ✓ · 7 – | 63 ✅ · 4 ☑️ · 21 ✓ · 7 – | 69 ✅ · 3 ☑️ · 20 ✓ · 3 – |
| [ScrollView](ScrollView.md) | 101 | 50 ✅ · 4 ☑️ · 39 ✓ · 8 – | 52 ✅ · 3 ☑️ · 40 ✓ · 4 – | 75 ✅ · 5 ☑️ · 14 ✓ · 6 – | 60 ✅ · 3 ☑️ · 29 ✓ · 9 – | 64 ✅ · 2 ☑️ · 25 ✓ · 10 – | 68 ✅ · 2 ☑️ · 22 ✓ · 9 – |
| [SearchField](SearchField.md) | 115 | 64 ✅ · 5 ☑️ · 38 ✓ · 6 – | 70 ✅ · 3 ☑️ · 40 ✓ · 2 – | 91 ✅ · 6 ☑️ · 13 ✓ · 3 – | 70 ✅ · 7 ☑️ · 29 ✓ · 9 – | 73 ✅ · 5 ☑️ · 29 ✓ · 8 – | 87 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Separator](Separator.md) | 84 | 41 ✅ · 3 ☑️ · 38 ✓ · 2 – | 41 ✅ · 3 ☑️ · 38 ✓ · 2 – | 65 ✅ · 5 ☑️ · 11 ✓ · 2 – | 44 ✅ · 3 ☑️ · 30 ✓ · 6 – | 51 ✅ · 3 ☑️ · 23 ✓ · 7 – | 57 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Slider](Slider.md) | 96 | 50 ✅ · 3 ☑️ · 38 ✓ · 3 – | 46 ✅ · 3 ☑️ · 42 ✓ · 5 – | 71 ✅ · 5 ☑️ · 13 ✓ · 6 – | 56 ✅ · 3 ☑️ · 29 ✓ · 6 – | 58 ✅ · 3 ☑️ · 26 ✓ · 9 – | 69 ✅ · 1 ☑️ · 22 ✓ · 4 – |
| [Spacer](Spacer.md) | 89 | 48 ✅ · 2 ☑️ · 38 ✓ · 1 – | 47 ✅ · 3 ☑️ · 38 ✓ · 1 – | 71 ✅ · 5 ☑️ · 11 ✓ · 2 – | 51 ✅ · 3 ☑️ · 31 ✓ · 4 – | 57 ✅ · 2 ☑️ · 23 ✓ · 7 – | 62 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Spinner](Spinner.md) | 86 | 41 ✅ · 3 ☑️ · 39 ✓ · 3 – | 43 ✅ · 3 ☑️ · 38 ✓ · 2 – | 67 ✅ · 5 ☑️ · 11 ✓ · 2 – | 45 ✅ · 3 ☑️ · 30 ✓ · 7 – | 53 ✅ · 3 ☑️ · 23 ✓ · 7 – | 59 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [SplitView](SplitView.md) | 100 | 54 ✅ · 2 ☑️ · 38 ✓ · 1 – | 53 ✅ · 3 ☑️ · 40 ✓ · 1 – | 77 ✅ · 5 ☑️ · 13 ✓ · 2 – | 59 ✅ · 3 ☑️ · 30 ✓ · 6 – | 61 ✅ · 2 ☑️ · 25 ✓ · 7 – | 73 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Stack](Stack.md) | 100 | 59 ✅ · 2 ☑️ · 37 ✓ · 1 – | 56 ✅ · 3 ☑️ · 39 ✓ · 1 – | 81 ✅ · 5 ☑️ · 12 ✓ · 2 – | 63 ✅ · 3 ☑️ · 28 ✓ · 4 – | 66 ✅ · 2 ☑️ · 24 ✓ · 7 – | 73 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Stepper](Stepper.md) | 94 | 51 ✅ · 3 ☑️ · 38 ✓ · 2 – | 46 ✅ · 3 ☑️ · 40 ✓ · 5 – | 69 ✅ · 5 ☑️ · 13 ✓ · 6 – | 55 ✅ · 4 ☑️ · 29 ✓ · 6 – | 59 ✅ · 3 ☑️ · 25 ✓ · 7 – | 67 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Surface](Surface.md) | 87 | 46 ✅ · 2 ☑️ · 38 ✓ · 1 – | 45 ✅ · 3 ☑️ · 38 ✓ · 1 – | 69 ✅ · 5 ☑️ · 11 ✓ · 2 – | 49 ✅ · 3 ☑️ · 31 ✓ · 4 – | 55 ✅ · 2 ☑️ · 23 ✓ · 7 – | 60 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Text](Text.md) | 102 | 58 ✅ · 4 ☑️ · 38 ✓ · 1 – | 60 ✅ · 2 ☑️ · 38 ✓ · 1 – | 83 ✅ · 6 ☑️ · 11 ✓ · 1 – | 63 ✅ · 3 ☑️ · 30 ✓ · 6 – | 68 ✅ · 4 ☑️ · 24 ✓ · 6 – | 75 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TextEditor](TextEditor.md) | 113 | 68 ✅ · 4 ☑️ · 38 ✓ · 3 – | 68 ✅ · 3 ☑️ · 40 ✓ · 2 – | 90 ✅ · 6 ☑️ · 13 ✓ · 2 – | 74 ✅ · 4 ☑️ · 29 ✓ · 6 – | 72 ✅ · 5 ☑️ · 29 ✓ · 7 – | 86 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TextField](TextField.md) | 116 | 67 ✅ · 5 ☑️ · 38 ✓ · 4 – | 71 ✅ · 3 ☑️ · 40 ✓ · 2 – | 92 ✅ · 6 ☑️ · 13 ✓ · 3 – | 74 ✅ · 6 ☑️ · 29 ✓ · 6 – | 74 ✅ · 5 ☑️ · 29 ✓ · 8 – | 88 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TimePicker](TimePicker.md) | 102 | 52 ✅ · 3 ☑️ · 39 ✓ · 8 – | 46 ✅ · 2 ☑️ · 40 ✓ · 10 – | 76 ✅ · 6 ☑️ · 14 ✓ · 4 – | 59 ✅ · 4 ☑️ · 29 ✓ · 6 – | 65 ✅ · 3 ☑️ · 26 ✓ · 7 – | 70 ✅ · 2 ☑️ · 22 ✓ · 7 – |
| [Toggle](Toggle.md) | 114 | 60 ✅ · 11 ☑️ · 38 ✓ · 4 – | 56 ✅ · 12 ☑️ · 41 ✓ · 5 – | 77 ✅ · 17 ☑️ · 14 ✓ · 4 – | 67 ✅ · 12 ☑️ · 29 ✓ · 6 – | 68 ✅ · 12 ☑️ · 27 ✓ · 7 – | 78 ✅ · 11 ☑️ · 22 ✓ · 3 – |
| [Toolbar](Toolbar.md) | 88 | 41 ✅ · 4 ☑️ · 38 ✓ · 5 – | 43 ✅ · 4 ☑️ · 38 ✓ · 3 – | 64 ✅ · 6 ☑️ · 11 ✓ · 6 – | 46 ✅ · 4 ☑️ · 29 ✓ · 8 – | 52 ✅ · 4 ☑️ · 23 ✓ · 9 – | 60 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [WebView](WebView.md) | 100 | 56 ✅ · 3 ☑️ · 39 ✓ · 2 – | 54 ✅ · 3 ☑️ · 41 ✓ · 2 – | 76 ✅ · 5 ☑️ · 13 ✓ · 5 – | 60 ✅ · 14 ✓ · 23 – | 65 ✅ · 3 ☑️ · 25 ✓ · 7 – | 67 ✅ · 2 ☑️ · 22 ✓ · 6 – |
| [ZStack](ZStack.md) | 97 | 53 ✅ · 2 ☑️ · 40 ✓ · 1 – | 50 ✅ · 3 ☑️ · 42 ✓ · 1 – | 75 ✅ · 5 ☑️ · 15 ✓ · 2 – | 57 ✅ · 3 ☑️ · 31 ✓ · 4 – | 60 ✅ · 2 ☑️ · 27 ✓ · 7 – | 68 ✅ · 2 ☑️ · 24 ✓ · 3 – |
| ✅ |  | 1901 | 1856 | 2568 | 2015 | 2163 | 2415 |
| ✓ |  | 1381 | 1421 | 420 | 1029 | 864 | 771 |
| – |  | 95 | 99 | 195 | 239 | 263 | 141 |
| **Met** | 3520 | **3377** | **3376** | **3183** | **3283** | **3290** | **3327** |
| 🧩 |  | 0 | 0 | 92 | 92 | 92 | 92 |
| ❌ |  | 0 | 0 | 0 | 0 | 0 | 0 |
<!-- controls:end -->

## Application structure

The scene, the window and the page an application is made of, the arrangements a page can be, the entries of its toolbar and menus, and the slots and parts the others hold.

<!-- structure:begin -->
| Part | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Anchor](Anchor.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Application](Application.md) | 23 | 11 ✅ · 11 ✓ · 1 – | 13 ✅ · 10 ✓ | 10 ✅ · 1 ☑️ · 11 ✓ · 1 – | 18 ✅ · 4 ✓ · 1 – | 15 ✅ · 6 ✓ · 1 – | 16 ✅ · 1 ☑️ · 6 ✓ |
| [BottomView](BottomView.md) | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ☑️ | 1 ✅ |
| [ButtonMenu](ButtonMenu.md) | 0 | ✅ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ContextMenu](ContextMenu.md) | 0 | ◐ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ControlContent](ControlContent.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MapMarker](MapMarker.md) | 6 | 6 ✅ | 4 ✅ · 2 ✓ | 6 🧩 | 6 🧩 | 6 🧩 | 6 🧩 |
| [Menu](Menu.md) | 3 | 3 ✅ | 2 ✅ · 1 ☑️ | 2 ✅ · 1 – | 3 ✅ | 2 ✅ · 1 – | 3 ✅ |
| [MenuBar](MenuBar.md) | 1 | 1 ✓ | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [MenuHeading](MenuHeading.md) | 1 | 1 ✅ | 1 ☑️ | 1 – | 1 – | 1 ✅ | 1 ✅ |
| [MenuItem](MenuItem.md) | 7 | 6 ✅ · 1 ☑️ | 6 ✅ · 1 ☑️ | 5 ✅ · 2 – | 7 ✅ | 4 ✅ · 3 – | 7 ✅ |
| [MenuPicker](MenuPicker.md) | 6 | 5 ✅ · 1 – | 5 ✅ · 1 – | 5 ✅ · 1 – | 5 ✅ · 1 – | 5 ✅ · 1 – | 6 ✅ |
| [MenuSeparator](MenuSeparator.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuToggle](MenuToggle.md) | 8 | 7 ✅ · 1 ☑️ | 7 ✅ · 1 ☑️ | 5 ✅ · 3 – | 8 ✅ | 5 ✅ · 3 – | 8 ✅ |
| [NavigationStack](NavigationStack.md) | 12 | 4 ✅ · 3 ☑️ · 2 ✓ · 2 – | 9 ✅ · 1 ✓ · 2 – | 7 ✅ · 2 ☑️ · 1 ✓ · 2 – | 7 ✅ · 1 ☑️ · 2 ✓ · 2 – | 4 ✅ · 2 ☑️ · 1 ✓ · 4 – | 10 ✅ · 1 ☑️ · 1 ✓ |
| [Overlay](Overlay.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Page](Page.md) | 16 | 12 ✅ · 1 ✓ | 15 ✅ · 1 ✓ | 14 ✅ · 1 ✓ · 1 – | 14 ✅ · 1 ✓ · 1 – | 13 ✅ · 1 ✓ · 2 – | 14 ✅ · 1 ✓ |
| [Popover](Popover.md) | 2 | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 2 ✅ |
| [Scene](Scene.md) | 4 | 4 ✅ | 3 ✅ | 3 ✅ | 4 ✅ | 4 ✅ | 3 ✅ · 1 – |
| [Sheet](Sheet.md) | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [SidebarView](SidebarView.md) | 15 | 8 ✅ · 3 ☑️ · 1 ✓ · 3 – | 10 ✅ · 3 ✓ · 2 – | 5 ✅ · 4 ☑️ · 4 ✓ · 2 – | 8 ✅ · 3 ☑️ · 2 ✓ · 2 – | 6 ✅ · 4 ☑️ · 1 ✓ · 3 – | 11 ✅ · 3 ☑️ · 1 ✓ |
| [SplitDivider](SplitDivider.md) | 7 | 6 ✅ · 1 ✓ | 4 ✅ · 3 ✓ | 5 ✅ · 2 ✓ | 6 ✅ · 1 ✓ | 5 ✅ · 2 ✓ | 7 ✅ |
| [TabView](TabView.md) | 14 | 6 ✅ · 3 ☑️ · 2 ✓ · 2 – | 11 ✅ · 1 ✓ · 2 – | 9 ✅ · 2 ☑️ · 1 ✓ · 2 – | 10 ✅ · 1 ☑️ · 1 ✓ · 2 – | 6 ✅ · 2 ☑️ · 1 ✓ · 4 – | 12 ✅ · 1 ☑️ · 1 ✓ |
| [TextSpan](TextSpan.md) | 12 | 11 ✅ · 1 – | 12 ✅ | 11 ✅ · 1 – | 11 ✅ · 1 – | 12 ✅ | 12 ✅ |
| [TextSpans](TextSpans.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [TitleView](TitleView.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ToolbarButton](ToolbarButton.md) | 27 | 5 ✅ · 1 ☑️ · 2 ✓ · 17 – | 6 ✅ · 1 ☑️ · 1 ✓ · 18 – | 6 ✅ · 2 ☑️ · 19 – | 8 ✅ · 2 ✓ · 17 – | 8 ✅ · 1 ✓ · 18 – | 27 ✅ |
| [ToolbarGroup](ToolbarGroup.md) | 16 | 6 ✅ · 10 – | 6 ✅ · 10 – | 5 ✅ · 1 ☑️ · 10 – | 7 ✅ · 9 – | 7 ✅ · 9 – | 15 ✅ · 1 – |
| [ToolbarLabel](ToolbarLabel.md) | 16 | 2 ✅ · 13 – | 3 ✅ · 13 – | 2 ✅ · 14 – | 3 ✅ · 13 – | 2 ✅ · 14 – | 16 ✅ |
| [ToolbarSearchField](ToolbarSearchField.md) | 6 | 5 ✅ · 1 – | 6 ✅ | 6 ✅ | 5 ✅ · 1 – | 4 ✅ · 2 – | 6 ✅ |
| [ToolbarSpacer](ToolbarSpacer.md) | 1 | 1 ☑️ | 1 ☑️ | 1 – | 1 – | 1 – | 1 ☑️ |
| [ToolbarToggle](ToolbarToggle.md) | 26 | 7 ✅ · 1 ☑️ · 17 – | 8 ✅ · 1 ☑️ · 17 – | 6 ✅ · 2 ☑️ · 18 – | 7 ✅ · 2 ✓ · 17 – | 8 ✅ · 18 – | 26 ✅ |
| [Window](Window.md) | 24 | 15 ✅ · 2 ☑️ · 5 ✓ · 1 – | 4 ✅ · 1 ☑️ · 4 ✓ · 9 – | 3 ✅ · 2 ☑️ · 5 ✓ · 12 – | 17 ✅ · 1 ☑️ · 5 ✓ · 1 – | 9 ✅ · 3 ☑️ · 4 ✓ · 8 – | 4 ✅ · 1 ☑️ · 4 ✓ · 15 – |
| ✅ |  | 134 | 138 | 114 | 153 | 124 | 210 |
| ✓ |  | 27 | 28 | 26 | 21 | 18 | 14 |
| – |  | 69 | 74 | 91 | 70 | 92 | 17 |
| **Met** | 256 | **230** | **240** | **231** | **244** | **234** | **241** |
| 🧩 |  | 0 | 0 | 6 | 6 | 6 | 6 |
| ❌ |  | 0 | 0 | 0 | 0 | 0 | 0 |
<!-- structure:end -->

## Tiers

Members many elements share, declared once.

<!-- tiers:begin -->
- [AutomationElement](tiers/AutomationElement.md) - What an element the platform's automation meets has - a drawn element, a menu's entry or a bar's item, an arrangement of pages: the name automation finds it by.
- [VisualElement](tiers/VisualElement.md) - What every drawn element has: its size and its bounds, how it is shown and turned, whether it answers input, the control states it enters, and what a screen reader says about it.
- [View](tiers/View.md) - What every view a layout positions has: where it sits in its layout, the space kept around it, and the gestures, drags and frame reports it answers.
- [Layout](tiers/Layout.md) - What every layout has: the edges it runs under what stands over its page on, whether its children are clipped or let input through, and how its children come onto the places it gives them.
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
- [DividedElement](tiers/DividedElement.md) - What divides its room into panels the user resizes: the room each divider takes between neighboring panels.
- [ContentModeElement](tiers/ContentModeElement.md) - How what an element draws fills the room it was given: a picture, a shape.
- [TintElement](tiers/TintElement.md) - A control's one accent color.
- [LanguageElement](tiers/LanguageElement.md) - The language a branch of the interface is written in: the one a screen reader speaks its words in, and whose rules set them - where they break, how they hyphenate.
- [KeyboardElement](tiers/KeyboardElement.md) - An element that can hold the keyboard - a control taking the focus, or a layout holding the view that does - and so hear the keys it takes.
- [FocusElement](tiers/FocusElement.md) - An element that takes the keyboard focus itself - a field, a button, a list - and so holds the keyboard.
- [RefreshElement](tiers/RefreshElement.md) - An element the user pulls to refresh what it shows - a scroller, a list.
- [BarElement](tiers/BarElement.md) - What an arrangement declares of the bar while it stands on the visible path: its look.
- [BarScrollEdgeElement](tiers/BarScrollEdgeElement.md) - What an arrangement of pages says of its bar's edge: how what scrolls under the bar shows there.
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
