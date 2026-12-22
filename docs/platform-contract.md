# Platform contract

This document is the shared delivery contract for StateUI's hosts: AppKit,
UIKit, Android Views, WinUI 3, GTK 4, and Web DOM/CSS. It records the StateUI
surface and the implementation evidence for each host.

## Reading the matrix

Every mark is the verdict of a test: each host's suite runs the conformance
families - one a contract, a case for every cell - and writes what each said
under `lib/StateUI/exports/marks/<host>/`, which the tables are rendered from. A case says
what it proves apart from what it only needs - a button whose click makes the
change - and its outcome is the verdict of what it proves alone. Nothing a
host merely implements or declares by hand earns a mark.

| Mark | Meaning |
| :---: | --- |
| ✅ | Every test of the member that ran on that host passed. |
| ☑️ | The member is proven by its tests, but the host's register records what is still missing; the element's page in [the control dictionary](controls/README.md) names it. |
| ✓ | Its tests passed only through the host's own entry or record - an act the driver hands past the toolkit's input, a read of what the host keeps rather than what the toolkit holds - which the driver names. The member works and its effect is proven, by weaker evidence than ✅: it counts as met, in a row of its own in each total. |
| – | The member will never be met by that host's family - a phone with no menu bar, a desktop whose keyboard captions no return key, a view that takes no keyboard focus - and meets the contract there: the host's register, or the case that proved it absent, says why. |
| 🧩 | Left to the application: the platform ships no control for it - a map on Android Views, WinUI 3, GTK 4 and the Web, where each provider needs the application's own key - so the host makes none, and the application registers its own control with the host, as each host's page shows ([Android Views](hosts/android.md#controls-acts-and-events-registered-in-swift)). Shown in each total, it is not counted as met: what the user gets there is the application's. |
| ❌ | A test of the member failed on that host's last run; the note gives the first failure. |
| ◐ | Some of its tests proved it and another could not run or read; the note says which. |
| · | The driver cannot do or read what the test needs - not yet, or because the platform holds nothing the test reads; the note says which. |
| ⏸ | Its test waits on another member the host does not realize. |
| ⌛ | The verdict was written at another revision of its family than it stands at: each run writes its family's revision over its verdicts, and a change that changes what a family's cases prove raises the family's in `lib/StateUI/StateUI.Conformance/revisions.txt`, so a verdict of another is stale until the host's suite runs the family again. It carries no note: what that run said is no verdict of the family as it stands. |
| empty | Not realized on that host, or no run of it; the note says which. It is deliberately not an estimate of how difficult the work will be. |

A host's totals count its ✅, ✓ and –, a row each, and their sum is what it
meets; its 🧩 stand in a row of their own, apart from the sum. An element's ✅ under
[Control creation](#control-creation) means that host's own test proved it
makes the element. It does not imply that every member has been completed;
the member rows state that separately.

An element's row under [Contract members](#contract-members) counts its
members by mark. A tier's member and an act are marked only on the page of
each element that has it: one element may realize what another does not, so
no one mark says it for a host, and the tables naming them here carry none.

Member by member and element by element, the marks live in [the control
dictionary](controls/README.md). Every table of marks here that a contract can
say is rendered from the contracts and from each host's verdicts, as the
dictionary is. Run `stateui repo docs update` to render the tables and
`stateui repo docs check` to verify them. Raising a family's revision in
`revisions.txt` marks its previous verdicts ⌛. The capabilities, the
standard environment and the core view members name no contract member
and carry no mark.

The matrix describes observable StateUI semantics. Platform classes are
implementation details. A host may choose another native class when it
preserves the same state, event, accessibility, lifetime, and motion contract.

## Target hosts

| Platform | Runtime | Boundary | Native toolkit |
| --- | --- | --- | --- |
| macOS | Swift | typed `HostPatch` | AppKit |
| iOS and iPadOS | Swift | typed `HostPatch` | UIKit |
| Linux desktop | Swift with the C API | typed `HostPatch` | GTK 4 |
| Android | Swift with JNI | typed `HostPatch` | Android Views |
| Windows | Swift with C++/WinRT behind a C ABI | typed `HostPatch` | WinUI 3 |
| Browser | Swift compiled to WebAssembly, under a JavaScript relay | typed `HostPatch` | DOM and CSS |

Every host is Swift in the application's process. Code in a platform's own
language - Java, C++/WinRT, JavaScript - relays calls beneath it and holds no
StateUI logic.

Web is last in the implementation order. The native desktop and mobile hosts
settle the common semantics before they are mapped to the browser.

## Admission rule

A base control remains in StateUI only when it has one honest semantic contract
across the target toolkits or is derived once in StateUI from smaller accepted
primitives. An optional capability belongs to a provider package. A control,
property, or event that meets neither rule does not remain as an inert API.

A contract change is vertical. Public Swift API, host vocabulary, every
applicable host, tests, Gallery example, and documentation change together.
The core owns identity, state, diffing, and composition; the host is kept thin.

## Control creation

Every element contract, with the layer that realizes it and a ✅ for each
host whose own passing test proved it makes the element. An empty cell is not
proven there yet: the element's page says what it is on each host, how many
of its members each meets, and why a cell is empty.

<!-- creation:begin -->
| Element | Layer | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | --- | :---: | :---: | :---: | :---: | :---: | :---: |
| [Anchor](controls/Anchor.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Application](controls/Application.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [BottomView](controls/BottomView.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Button](controls/Button.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ButtonMenu](controls/ButtonMenu.md) | structure | ✅ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [Canvas](controls/Canvas.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Capsule](controls/Capsule.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ColorPicker](controls/ColorPicker.md) | native | ✅ | ✅ | – | ✅ | ✅ | ✅ |
| [ContextMenu](controls/ContextMenu.md) | structure | ◐ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ControlContent](controls/ControlContent.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [DatePicker](controls/DatePicker.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Ellipse](controls/Ellipse.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Grid](controls/Grid.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Image](controls/Image.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ItemsView](controls/ItemsView.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Layout](controls/Layout.md) | stateUI | ✅ | ◐ | ◐ | ✅ | ✅ | ✅ |
| [Line](controls/Line.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Map](controls/Map.md) | provider | ✅ | ✅ | 🧩 | 🧩 | 🧩 | 🧩 |
| [MapMarker](controls/MapMarker.md) | provider | ✅ | ✅ | 🧩 | 🧩 | 🧩 | 🧩 |
| [Menu](controls/Menu.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuBar](controls/MenuBar.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuHeading](controls/MenuHeading.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuItem](controls/MenuItem.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuPicker](controls/MenuPicker.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuSeparator](controls/MenuSeparator.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuToggle](controls/MenuToggle.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [NavigationStack](controls/NavigationStack.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Overlay](controls/Overlay.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Page](controls/Page.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Path](controls/Path.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Picker](controls/Picker.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Polygon](controls/Polygon.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Polyline](controls/Polyline.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Popover](controls/Popover.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ProgressBar](controls/ProgressBar.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Rectangle](controls/Rectangle.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [SafeAreaInset](controls/SafeAreaInset.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Scene](controls/Scene.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ScrollEdge](controls/ScrollEdge.md) | adaptive | ⏸ | ⏸ | ⏸ | ⏸ | ⏸ | ⏸ |
| [ScrollView](controls/ScrollView.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [SearchField](controls/SearchField.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Separator](controls/Separator.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Sheet](controls/Sheet.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [SidebarView](controls/SidebarView.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Slider](controls/Slider.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Spacer](controls/Spacer.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Spinner](controls/Spinner.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [SplitDivider](controls/SplitDivider.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [SplitView](controls/SplitView.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Stack](controls/Stack.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Stepper](controls/Stepper.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Surface](controls/Surface.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [TabView](controls/TabView.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Text](controls/Text.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [TextEditor](controls/TextEditor.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [TextField](controls/TextField.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [TextSpan](controls/TextSpan.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [TextSpans](controls/TextSpans.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [TimePicker](controls/TimePicker.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Toggle](controls/Toggle.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Toolbar](controls/Toolbar.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ToolbarButton](controls/ToolbarButton.md) | structure | ✓ | ✅ | ✅ | ✓ | ✅ | ✅ |
| [ToolbarGroup](controls/ToolbarGroup.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ToolbarLabel](controls/ToolbarLabel.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ToolbarSearchField](controls/ToolbarSearchField.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ToolbarSpacer](controls/ToolbarSpacer.md) | structure | ✅ | ✅ | – | – | – | ✅ |
| [ToolbarToggle](controls/ToolbarToggle.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [WebView](controls/WebView.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Window](controls/Window.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ZStack](controls/ZStack.md) | native | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
<!-- creation:end -->

The AppKit sidebar view uses `NSSplitViewController`.

Every arrangement exposes an optional `barBackground` - a color or a material -
and a `barForegroundColor` for its bar's title and native action affordances; a
page's bar takes each from the nearest arrangement around it that declares one. A sidebar view's bar is both its panes': a sidebar
with a bar of its own wears what its sidebar view declares, and nothing from
around the sidebar view. On AppKit and WinUI 3 a tab selector keeps the
toolkit's selected and unselected appearance; GTK 4 stands its switcher on a
bar painted as its header bar is, and UIKit, Android Views and Web paint
their tabs in the bar's colors. An unwritten background retains the native
material; StateUI does not ask a host to rasterize an arbitrary brush into
page chrome.

On AppKit a written bar color paints the bars alone: the band the title bar
and toolbar cover, the window's under a floating sidebar's glass and the
visible content's - a sidebar view's detail. The window's background is the one
written for the window; on a translucent window it tints the window's
material, which shows around the sidebar and under the page. Text on a painted
band - the page's title, and the application's name and line at the trailing
edge - is in the declared `barForegroundColor`, else white or black by the
band's lightness.
On the system's material both keep the system's colors.

`ItemsView` is the native virtualized collection. It presents identified
items as a list, a row or a grid, and StateUI builds an item as the
platform's collection comes near it. Its host adapters map to `NSCollectionView`,
`UICollectionView`, `RecyclerView`, WinUI `ItemsView`, `GtkListView` or
`GtkGridView`, and a semantic DOM list/grid; each member's mark is its case's
verdict on that host, as for every element.

`ForEach`, `GeometryReader` and `CarouselView` are StateUI compositions or
readers rather than additional platform controls. The core implements them
once; their platform behavior depends only on the rows they use.
`Layout` is an element of StateUI's own - its arithmetic, its parameters
and the hand that moves them are the core's - which every host stands on its ZStack,
and its row below says how far each host carries it.

## Native control mapping

The table names the native class or API that each host adapts for a StateUI
surface. It records no implementation status; the ✅ tables keep that. Each
column names the class its host creates. `custom` marks the host's own view
built on the class it names, `structure` a node that creates no native object
of its own, `the application's own, registered` an element the application
registers with that host, and `—` a toolkit without an honest native
counterpart. A host may still choose another class that preserves the same
contract.

| StateUI surface | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | --- | --- | --- | --- | --- | --- |
| `Application` / `Scene` | `NSApplication` / structure | `UIApplication` / structure, a `UIWindowScene` per window | structure / structure | `Application` / structure | `AdwApplication` / structure | `document` / structure |
| `Window` | `NSWindow` | `UIWindow` | `Activity` | `Window` | `AdwApplicationWindow` | fixed `<div>` over the browser window |
| `Page` | custom `NSView` | `UIViewController` | custom `ViewGroup` | custom `Panel` | custom `GtkWidget` in an `AdwToolbarView` | `<section>` |
| `NavigationStack` | custom `NSView` stack; title, back and actions in the window's `NSToolbar` | `UINavigationController` | custom `ViewGroup` stack + `Toolbar` | custom `Panel` stack; title, back and actions in the window's `TitleBar` | `AdwNavigationView` of `AdwNavigationPage`s | `<div>` stack; one History API entry to go back |
| `TabView` | `NSTabView`: tabless under a full-width select-one `NSSegmentedControl` beneath the toolbar - the sidebar view detail's `NSSplitViewItemAccessoryViewController` where the tabbed view stands in a sidebar view's detail, else the title bar's bottom accessory - with top tabs where no window serves it | `UITabBarController` | custom `ViewGroup` + `LinearLayout` tab row | custom `Panel` under a `SelectorBar` | `GtkStack` + `GtkStackSwitcher` | ARIA `tablist` of `<button>` tabs |
| `SidebarView` | `NSSplitViewController` | `UISplitViewController` | custom `ViewGroup`: a drawer where narrow, beside where wide | `SplitView`, the sidebar in its pane: beside the detail from 1008 DIPs, over it where narrower | `AdwOverlaySplitView` | `<aside>` in a CSS grid: beside the detail from 900px wide, a drawer over it where narrower |
| `Sheet` | sheet `NSWindow` | `present(_:animated:)` | `FrameLayout` sheet over the activity | sheets of `ContentDialog`'s look in a `Grid` layer over the window | `AdwDialog` | `<dialog>` with `showModal()` |
| `Anchor` | structure | structure | structure | structure | structure | structure |
| `Overlay` | pass-through `NSView` above the page | pass-through `UIView` above the page | top child of a `FrameLayout` | top layer of a root `Grid` | custom `GtkWidget` in the window's `GtkOverlay` | `<div>` layered over the page |
| `BottomView` | custom `NSView` over the page's foot | custom `UIView` over the page's foot, its edge `UIScrollEdgeElementContainerInteraction` | custom `ViewGroup` child of the page, beneath its content | custom `Panel` child of the page, beneath its content | `AdwToolbarView` bottom bar | `<div>` over the page's foot |
| `Popover` | `NSPopover` | `UIPopoverPresentationController`, a popover on a phone too | `PopupWindow` | `Flyout` | `GtkPopover` | `<div popover>` |
| `ContextMenu`, `MenuBar`, `Menu`, `MenuItem` | `NSMenu` / `NSMenuItem` | `UIMenu` / `UIAction`; `UIContextMenuInteraction`; `UIMenuBuilder` menu bar | `ContextMenu` / `SubMenu` / `MenuItem`; a menu bar's menus in the `Toolbar` overflow | `MenuFlyout` / `MenuBar` | `GMenu` in a `GtkPopoverMenu`; a menu bar as a `GtkMenuButton` main menu | ARIA `menu` in a `popover`; a menu bar's menus under the bar's More button |
| `MenuToggle` | an `NSMenuItem` whose `state` is on or off | a `UIAction` whose `state` is on or off | a checkable `MenuItem` | `ToggleMenuFlyoutItem` | a `GMenu` item of a stateful action | `role=menuitemcheckbox` with `aria-checked` in an ARIA `menu` |
| `MenuHeading` | an `NSMenuItem.sectionHeader` | the title of its section's inline `UIMenu` | none: the line parting its section | none: the line parting its section | the label of its `GMenu` section | a `role=group` labelled with its words, shown over its section |
| `MenuPicker` | `NSMenuItem`s, the selected one's `state` on | an inline `UIMenu` of `.singleSelection`, its `UIAction`s' `state` | a `MenuItem` group checkable as one, exclusive | `RadioMenuFlyoutItem`s of one `GroupName` | `GMenu` items of one stateful action, each its target | `role=menuitemradio` with `aria-checked` in a `role=group` of an ARIA `menu` |
| `ButtonMenu` | the host's `NSButton` popping its `NSMenu`, a split one's arrow a part of its own; on the bar at the page's foot `NSComboButton`, unified or split | `UIButton.menu`, opened by a tap or held | `PopupMenu` at the button, opened by a click or held | `DropDownButton`, `SplitButton` | `GtkMenuButton`, `AdwSplitButton` | `aria-haspopup` button opening an ARIA `menu`, or held for it |
| `Separator` | an `NSBox` separator | a hairline `UIView` in the separator color | a `View` in the theme's list divider | a line in `DividerStrokeColorDefaultBrush` | a `GtkSeparator` | `<hr>` |
| `MenuSeparator` | a separator `NSMenuItem` | a group break in a `UIMenu` | a group divider in a menu | `MenuFlyoutSeparator` | a section break in a `GMenu` | `role=separator` in an ARIA `menu` |
| `Toolbar` | custom `NSView`: the strip of native controls a page's foot stands, laid out in content | `UIToolbar` of its own | `Toolbar` of its own, as at a page's foot | custom `Panel` holding a row of two `CommandBar`s, as at a page's foot | `GtkActionBar` in a `GtkBox` | `<div>` with the ARIA role `toolbar` |
| `SafeAreaInset` | custom `NSView`, the layout's holder | custom `UIView`, the layout's holder | custom `ViewGroup`, the layout's holder | custom `Panel`, the layout's holder | custom `GtkWidget`, the layout's holder | CSS grid, one shared cell |
| `ScrollEdge` | structure | structure | structure | structure | structure | structure |
| `ToolbarGroup` / `ToolbarButton` | `NSToolbarItem`; `NSMenuToolbarItem` overflow; at the page's foot a strip of native controls | `UIBarButtonItemGroup` / `UIBarButtonItem`; at the page's foot the navigation controller's `UIToolbar` | `Toolbar` `MenuItem`; at the page's foot a `Toolbar` of its own | a `CommandBar`'s `AppBarElementContainer` in the `TitleBar`, a group's on a capsule; `AppBarButton` behind More; at the page's foot a `CommandBar` of its own | `GtkButton` in an `AdwHeaderBar`; at the page's foot in a `GtkActionBar`, `AdwToolbarView`'s bottom bar | `<button>` in an ARIA `toolbar`; at the page's foot a `toolbar` of its own |
| `ToolbarToggle` | an `NSToolbarItem` showing the picture of its state, prominent while on with one picture; a checked `NSMenuItem` in the overflow | a `UIBarButtonItem` with `changesSelectionAsPrimaryAction`, `isSelected` while on | a checkable `Toolbar` `MenuItem`, its state on the bar by its picture | a `ToggleButton` in a `CommandBar`'s `AppBarElementContainer` in the `TitleBar`; `AppBarToggleButton` behind More | `GtkToggleButton` in an `AdwHeaderBar` | `<button aria-pressed>` in an ARIA `toolbar` |
| `ToolbarLabel` | an `NSTextField` label as an `NSToolbarItem`'s view; a disabled `NSMenuItem` in the overflow | a `UIBarButtonItem` holding a label, off its shared background; a disabled `UIAction` in the overflow | a `TextView` as a `Toolbar` `MenuItem`'s action view | a `TextBlock` in a `CommandBar`'s `AppBarElementContainer` | a `GtkLabel` in an `AdwHeaderBar` or a `GtkActionBar` | `<span>` in an ARIA `toolbar` |
| `ToolbarSearchField` | `NSSearchToolbarItem` at the bar's end, which AppKit keeps in sight as the other items go behind its overflow | the navigation item's `UISearchController`, where the system stands a page's search | the search field as the `Toolbar`'s collapsible action view, behind a magnifier | `AutoSuggestBox` in the `TitleBar`'s content | a search `GtkToggleButton` in the `AdwHeaderBar` revealing a `GtkSearchBar` with its `GtkSearchEntry` | `<input type="search">` at the end of the window's bar |
| `ToolbarSpacer` | `NSToolbarItem.Identifier.flexibleSpace`, `.space`; a view on the strip at the page's foot | `UIBarButtonItem.flexibleSpace()`, `fixedSpace(_:)` in the `UIToolbar` at the page's foot | none | none | none | a `div` among the groups at the page's foot, flexible or as wide as it says; none on the window's bar |
| `ZStack` / `Layout` / `Surface` / `Spacer` | custom `NSView` | custom `UIView` | custom `ViewGroup` | custom `Panel` | custom `GtkWidget` | CSS grid, one shared cell |
| `Stack` | custom `NSView` | custom `UIView` | custom `ViewGroup` | custom `Panel` | custom `GtkWidget` | flexbox |
| `SplitView` | scrollable `NSView` layout | scrollable `UIView` layout | scrollable `ViewGroup` | scrollable `Panel` | scrollable GTK layout | scrollable DOM layout |
| `SplitDivider` | adjustable AppKit separator | adjustable UIKit view | adjustable Android view | adjustable WinUI control | adjustable GTK widget | ARIA separator |
| `Grid` | custom `NSView` | custom `UIView` | custom `ViewGroup` | custom `Panel` | custom `GtkWidget` | CSS grid |
| `ScrollView` | `NSScrollView` | `UIScrollView` | `ScrollView` / `HorizontalScrollView` | `ScrollViewer` | `GtkScrolledWindow` | `overflow: auto` |
| `Text` / `TextSpans` / `TextSpan` | `NSTextField` label; `NSAttributedString` runs | `UILabel`; `NSAttributedString` runs | `TextView`; `SpannableStringBuilder` spans | `TextBlock`; `Run` inlines | `GtkLabel`; `PangoAttrList` runs | `<span>`; `<span>` runs |
| `Button` | `NSButton`; in a link's form with no bezel, in the link color, the link role | `UIButton`; in a link's form plain, in the link color, the link trait | `Button`; in a link's form a `TextView` in the theme's link color, underlined | `Button`; in a link's form `HyperlinkButton` | `GtkButton`; in a link's form `GtkLinkButton` | `<button>`; holding an address `<a href>` |
| `Image` | `NSImageView` | `UIImageView` | `ImageView` | `Image` | custom `GtkWidget` drawing a `GdkTexture` | `<img>` |
| `TextField` | `NSTextField` / `NSSecureTextField` | `UITextField` | `EditText` | `TextBox` / `PasswordBox` | `GtkEntry` | `<input type=text>` / `<input type=password>` |
| `TextEditor` | `NSTextView` in an `NSScrollView` | `UITextView` | multi-line `EditText` | multi-line `TextBox` | `GtkTextView` in a `GtkScrolledWindow` | `<textarea>` |
| `SearchField` | `NSSearchField` | `UISearchTextField` | one-line `EditText` with a search key | `AutoSuggestBox` | `GtkSearchEntry` | `<input type=search>` |
| `Picker` | `NSPopUpButton` | pop-up `UIButton` menu | `android.widget.Spinner` | `ComboBox` | `GtkDropDown` | `<select>` |
| `DatePicker` | `NSDatePicker` | `UIDatePicker` | `TextView` opening a `DatePickerDialog` | `CalendarDatePicker` | `GtkCalendar` in a `GtkMenuButton`'s `GtkPopover` | `<input type=date>` |
| `TimePicker` | `NSDatePicker` showing hour and minute | `UIDatePicker` in time mode | `TextView` opening a `TimePickerDialog` | `TimePicker` | an hour's and a minute's `GtkSpinButton` in a `GtkMenuButton`'s `GtkPopover` | `<input type=time>` |
| `ColorPicker` | `NSColorWell` opening the color panel | `UIColorWell` opening `UIColorPickerViewController` | — | `DropDownButton` showing the color, its `Flyout` a `ColorPicker` | `GtkColorDialogButton` opening a `GtkColorDialog` | `<input type=color>` |
| `Toggle` | `NSButton` checkbox; `.switch`, `NSSwitch` beside an `NSTextField`; `.button`, `NSButton` push on push off | `UISwitch` beside a `UILabel`; `.checkbox`, `UIButton` with a box symbol; `.button`, `UIButton` changing its selection | `Switch`; `.checkbox`, `CheckBox`; `.button`, `ToggleButton` | `ToggleSwitch`; `.checkbox`, `CheckBox`; `.button`, `ToggleButton` | `GtkSwitch` beside a `GtkLabel`; `.checkbox`, `GtkCheckButton`; `.button`, `GtkToggleButton` | `<input type=checkbox>` in a `<label>`; `.switch`, with `role=switch`; `.button`, `<button aria-pressed>` |
| `Slider` | `NSSlider` | `UISlider` | `SeekBar` | `Slider` | `GtkScale` | `<input type=range>` |
| `Stepper` | `NSStepper` | `UIStepper` | custom `LinearLayout` of two `Button`s | `NumberBox` | `GtkSpinButton` | `<input role=spinbutton>` between two `<button>`s |
| `ProgressBar` | `NSProgressIndicator` bar | `UIProgressView` | horizontal `ProgressBar` | `ProgressBar` | `GtkProgressBar` | `<progress>` |
| `Spinner` | spinning `NSProgressIndicator` | `UIActivityIndicatorView` | indeterminate `ProgressBar` | `ProgressRing` | `GtkSpinner` | CSS ring with `role=progressbar` |
| `Canvas` | custom `NSView` drawing | custom `UIView` `draw(_:)` | custom `View` `onDraw(Canvas)` | custom `Panel` painting a Direct2D `SurfaceImageSource` | custom `GtkWidget` snapshot | `<canvas>` |
| `Rectangle` / `Capsule` / `Ellipse` | custom `NSView` drawing `NSBezierPath` | custom `UIView` masked by a `CAShapeLayer` | custom `View` drawing `Path` | `Shapes.Path` in a custom `Grid` | `GskPath` in a snapshot | inline SVG `<path>` |
| `Line` / `Path` / `Polygon` / `Polyline` | custom `NSView` drawing `NSBezierPath` | custom `UIView` masked by a `CAShapeLayer` | custom `View` drawing `Path` | `Shapes.Path` in a custom `Grid` | `GskPath` in a snapshot | inline SVG `<path>` |
| `Map` / `MapMarker` | `MKMapView` / `MKAnnotation` | `MKMapView` / `MKAnnotation` | the application's own, registered | the application's own, registered | the application's own, registered | the application's own, registered |
| `WebView` | `WKWebView` | `WKWebView` | `WebView` | `WebView2`, a backend | WebKitGTK `WebKitWebView`, a backend | `<iframe>` |
| `ItemsView` | `NSCollectionView` | `UICollectionView` | AndroidX `RecyclerView` | `ItemsView` | `GtkListView` / `GtkGridView` | ARIA `list` or `listbox` |
| `ControlContent` | structure: a layout inside the host's `NSButton` | structure: a layout inside `UIButton` | structure: a layout holding the `Button` and, over it, the content | structure: the `Button`'s own `Content` | structure: the button's own child | structure: a child of the `<button>` |

### Completeness

Every element contract appears exactly once in the first column; each
element's page in the control dictionary takes its native counterparts from
here, and `ControlDictionaryTests` holds the table to that.

These surfaces lack an honest native counterpart on at least one target:

- `NavigationStack`: Android Views has no page-stack control; GTK 4 has one only in libadwaita, which its host requires.
- `TabView`: Android Views has no framework tab bar; Web has no tab element.
- `SidebarView`: Android Views has no framework drawer or split pane, so its host lays out its own; Web has no native pane.
- `Sheet`: Android Views has no modal page presentation, so its host slides a sheet over the activity; WinUI 3 shows one `ContentDialog` at a time, so its host stacks sheets of a dialog's look over the window.
- The application's name and mark in the bar - its name from its manifest (`ApplicationInfo.name`) and its mark from `Resources/AppIcon`, beside each page's own `.pageTitle` and `.pageIcon` - a tab shows its page's icon, and a sidebar's page that gives no title shows the application's name: UIKit, Android Views and GTK 4 give each page a bar of its own that names that page; Web shows the sidebar page's `.pageIcon` as the mark before the application's name in its bar, none where the page gives none, and the browser's tab shows the site's icon.
- Menus: Android Views has no menu bar, so a menu bar's menus join the bar's overflow; Web has no native menu element.
- `Grid`: AppKit, UIKit, and GTK 4 have no container with star and auto tracks.
- `Toggle`: UIKit has no check box, so its host draws one with the system's symbol; Web has no switch element, so its host draws one over a checkbox; AppKit's, UIKit's and GTK 4's switch says no words, so their hosts set its words beside it.
- `Stepper`: Android Views has no stepper - `NumberPicker` is an integer wheel - so its host sets two buttons side by side.
- `DatePicker`: GTK 4 has `GtkCalendar` but no date field.
- `TimePicker`: GTK 4 has no time picker; its host sets a time as GNOME's applications do, with spin buttons.
- `Spinner`: Web has no spinner - an indeterminate `<progress>` draws a bar - so its host draws a ring.
- `Map` / `MapMarker`: Android Views, WinUI 3, GTK 4 and Web have no map of the platform's own - Google Play services, Azure Maps and libshumate each need a provider and its key, and the DOM has no map element - so the application registers its own with the host, the markers as the map's children.
- `ItemsView`: Android Views depends on AndroidX `RecyclerView`; Web has no native virtualized list.
- `WebView`: WinUI 3 and GTK 4 depend on an engine their toolkit does not ship - the WebView2 runtime, WebKitGTK - so their web view is a backend the application registers (`lib/Backends`); Web cannot observe navigation or set a user agent in a cross-origin `<iframe>`.

## Shared state, patch, and motion capabilities

What every host does with the renderer's patch and the motion it carries.
These carry no mark: no conformance case gives a verdict for a capability
as such, so none is claimed for any host.

- sparse `HostRender` / `HostPatch` application
- stable element identity and arranged children
- driven state modes and typed channel kinds
- native input committed before handler dispatch
- silent application writes
- host-driven channel interpolation with eased, spring and glide motion
- host-driven channel retargeting with standing velocity
- sparse property animations through `HostPatch.describedMotions`
- layout motion through `HostPatch.layoutMotion` and `MotionLanes`
- a movement's one result: arrival, supersession, a stop, detachment
- a channel's stop where it stands, and a put under `.none`
- StateUI display-cycle engines
- element teardown releases external native attachments

## Standard environment

The facts a host supplies and keeps current, read through the environment by
name - `\.device`, `\.locale`, `\.application` - but `device.info.architecture`,
compiled into the application, never a host's. These carry no mark: no
conformance case gives a verdict for a set of facts as a whole, so none is
claimed for any host.

- `device.accessibility`: `reducesMotion`, `prefersHigherContrast`, `isScreenReaderOn`, `textScale`
- `device.battery`: `chargeLevel`, `state`, `powerSource`, `energySaver`
- `device.connectivity`: `networkAccess`, `transports`
- `device.display`: `width`, `height`, `density`, `orientation`, `rotation`, `refreshRate`
- `device.info`: `formFactor`, `platform`, `model`, `manufacturer`, `name`, `platformVersion`, `isVirtual`, `architecture`
- `locale`: `language`, `languages`, `timeZone`, `uses24HourClock`, `firstDayOfWeek`, `isMetric`, `writingDirection`
- `application.info`: `name`, `packageName`, `version`, `build`, `libraryVersion`, `theme`, `accentColor`
- `application`: `phase`

The public provider and its fallback values exist whatever a host supplies.
[Environment](concepts/environment.md) defines that schema; the hosts' pages
say what each host supplies.

## Host acts

An act is what the application asks a host to do rather than describes: ask
the user a question or for a file, launch an address, read the clock or a
zone's offset, keep a value, take a web view back or move a map. An act of the
application's contract names no element; an element's act is called through a
handle, on the one element it is pinned on. Calendar values are
portable StateUI values; reading the clock or a zone's offset is a host act
because the host owns the clock and the zone database - `currentTime` is
`application.clock.now()` and `.today()`, and `utcOffset` is
`application.clock.utcOffset(of:on:)`. The table names each act; its marks are
on the page of its element - a tier's act on the page of each element wearing
the tier.

<!-- acts:begin -->
| Act | Contract |
| --- | --- |
| `presentationSample` | [View](controls/tiers/View.md) |
| `focus` | [FocusElement](controls/tiers/FocusElement.md) |
| `unfocus` | [FocusElement](controls/tiers/FocusElement.md) |
| `alert` | [Application](controls/Application.md) |
| `announce` | [Application](controls/Application.md) |
| `cancelCall` | [Application](controls/Application.md) |
| `chooseAction` | [Application](controls/Application.md) |
| `confirm` | [Application](controls/Application.md) |
| `currentTime` | [Application](controls/Application.md) |
| `handlerFailed` | [Application](controls/Application.md) |
| `hideOnScreenKeyboard` | [Application](controls/Application.md) |
| `launchAddress` | [Application](controls/Application.md) |
| `launchFile` | [Application](controls/Application.md) |
| `openFiles` | [Application](controls/Application.md) |
| `persistSceneValue` | [Application](controls/Application.md) |
| `persistValue` | [Application](controls/Application.md) |
| `prompt` | [Application](controls/Application.md) |
| `readClipboard` | [Application](controls/Application.md) |
| `readFile` | [Application](controls/Application.md) |
| `replaceFile` | [Application](controls/Application.md) |
| `saveFile` | [Application](controls/Application.md) |
| `sendRequest` | [Application](controls/Application.md) |
| `share` | [Application](controls/Application.md) |
| `useAccentColor` | [Application](controls/Application.md) |
| `useTheme` | [Application](controls/Application.md) |
| `utcOffset` | [Application](controls/Application.md) |
| `writeClipboard` | [Application](controls/Application.md) |
| `scrollTo` | [ItemsView](controls/ItemsView.md) |
| `moveToRegion` | [Map](controls/Map.md) |
| `evaluateJavaScript` | [WebView](controls/WebView.md) |
| `goBack` | [WebView](controls/WebView.md) |
| `goForward` | [WebView](controls/WebView.md) |
| `reload` | [WebView](controls/WebView.md) |
<!-- acts:end -->

## Shared view members

A property or event of the three tiers every view wears -
[AutomationElement](controls/tiers/AutomationElement.md),
[VisualElement](controls/tiers/VisualElement.md) and
[View](controls/tiers/View.md) - is named here and marked on the page of each
view: every view realizes it apart, and one may have what another lacks. The
core view members are StateUI's own API, which a host serves without a member
of its own; no case gives them a verdict of their own, so no page marks them:

- identity: `id`
- a control's handle, which its acts are called through: `control`
- core reactions: `onCreated`, `onDestroying`, `onChanged`, `samples`, `engine`
- motion selection: `motionLaw`, `MotionValues`
- focus feed: `isFocused`

<!-- shared:begin -->
| Member | Tier | Kind |
| --- | --- | --- |
| `accessibilityIdentifier` | [AutomationElement](controls/tiers/AutomationElement.md) | property |
| `accessibilityActionPerformed` | [VisualElement](controls/tiers/VisualElement.md) | event |
| `accessibilityActions` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `onAccessibilityAdjusted` (`accessibilityAdjusted`) | [VisualElement](controls/tiers/VisualElement.md) | event |
| `accessibilityHeading` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `accessibilityHint` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `accessibilityLabel` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `accessibilityPresence` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `accessibilityRole` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `accessibilityValue` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `layoutFrame` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `presentationFrame` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `height` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `ignoresInput` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `isVisible` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `layoutDirection` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `maximumHeight` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `maximumWidth` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `minimumHeight` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `minimumWidth` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `opacity` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `pivotX` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `pivotY` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `rotation` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `rotationX` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `rotationY` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `scale` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `scaleX` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `scaleY` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `tooltip` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `translationX` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `translationY` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `width` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `zIndex` | [VisualElement](controls/tiers/VisualElement.md) | property |
| `allowsDrop` | [View](controls/tiers/View.md) | property |
| `area` | [View](controls/tiers/View.md) | property |
| `onDragEntered` (`dragEntered`) | [View](controls/tiers/View.md) | event |
| `onDragExited` (`dragExited`) | [View](controls/tiers/View.md) | event |
| `onDragStarting` (`dragStarting`) | [View](controls/tiers/View.md) | event |
| `dragText` | [View](controls/tiers/View.md) | property |
| `onDropped` (`textDropped`) | [View](controls/tiers/View.md) | event |
| `droppedFileTypes` | [View](controls/tiers/View.md) | property |
| `onDragEnded` (`dragEnded`) | [View](controls/tiers/View.md) | event |
| `onDismissed` (`dismissed`) | [View](controls/tiers/View.md) | event |
| `onDropped` (`filesDropped`) | [View](controls/tiers/View.md) | event |
| `heldChanged` | [View](controls/tiers/View.md) | event |
| `layoutFrameChanged` | [View](controls/tiers/View.md) | event |
| `presentationFrameChanged` | [View](controls/tiers/View.md) | event |
| `gridColumn` | [View](controls/tiers/View.md) | property |
| `gridColumnSpan` | [View](controls/tiers/View.md) | property |
| `gridRow` | [View](controls/tiers/View.md) | property |
| `gridRowSpan` | [View](controls/tiers/View.md) | property |
| `onLongPressed` (`longPressed`) | [View](controls/tiers/View.md) | event |
| `longPressDuration` | [View](controls/tiers/View.md) | property |
| `horizontalAlignment` | [View](controls/tiers/View.md) | property |
| `interaction` | [View](controls/tiers/View.md) | program |
| `isDraggable` | [View](controls/tiers/View.md) | property |
| `localDragScope` | [View](controls/tiers/View.md) | property |
| `margin` | [View](controls/tiers/View.md) | property |
| `panTouchCount` | [View](controls/tiers/View.md) | property |
| `onPanUpdated` (`panUpdated`) | [View](controls/tiers/View.md) | event |
| `layoutBody` | [View](controls/tiers/View.md) | property |
| `onPinchUpdated` (`pinchUpdated`) | [View](controls/tiers/View.md) | event |
| `onPointerMoved` (`pointerMoved`) | [View](controls/tiers/View.md) | event |
| `onPointerPressed` (`pointerPressed`) | [View](controls/tiers/View.md) | event |
| `onPointerReleased` (`pointerReleased`) | [View](controls/tiers/View.md) | event |
| `onRotationUpdated` (`rotationUpdated`) | [View](controls/tiers/View.md) | event |
| `swipeDirections` | [View](controls/tiers/View.md) | property |
| `swipeThreshold` | [View](controls/tiers/View.md) | property |
| `onSwiped` (`swiped`) | [View](controls/tiers/View.md) | event |
| `splitLength` | [View](controls/tiers/View.md) | property |
| `takesOneTapPerRun` | [View](controls/tiers/View.md) | property |
| `tapCount` | [View](controls/tiers/View.md) | property |
| `onTapped` (`tapped`) | [View](controls/tiers/View.md) | event |
| `transition` | [View](controls/tiers/View.md) | property |
| `transitionID` | [View](controls/tiers/View.md) | property |
| `transitionScope` | [View](controls/tiers/View.md) | property |
| `verticalAlignment` | [View](controls/tiers/View.md) | property |
<!-- shared:end -->

## Control dictionary

Every control, and every part an application, its windows and its pages are made of, has its members in [the control dictionary](controls/README.md): one row per property, event and act, with a mark per platform. The counts below are rendered with it.

<!-- dictionary:begin -->
### Controls

| Control | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Button](controls/Button.md) | 119 | 68 ✅ · 3 ☑️ · 42 ✓ · 4 – | 69 ✅ · 2 ☑️ · 41 ✓ · 6 – | 89 ✅ · 8 ☑️ · 13 ✓ · 6 – | 77 ✅ · 3 ☑️ · 33 ✓ · 6 – | 82 ✅ · 3 ☑️ · 27 ✓ · 7 – | 91 ✅ · 2 ☑️ · 23 ✓ · 3 – |
| [Canvas](controls/Canvas.md) | 86 | 43 ✅ · 3 ☑️ · 39 ✓ · 1 – | 43 ✅ · 3 ☑️ · 38 ✓ · 2 – | 65 ✅ · 5 ☑️ · 11 ✓ · 4 – | 45 ✅ · 3 ☑️ · 31 ✓ · 6 – | 53 ✅ · 3 ☑️ · 23 ✓ · 7 – | 59 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Capsule](controls/Capsule.md) | 93 | 50 ✅ · 3 ☑️ · 39 ✓ · 1 – | 49 ✅ · 4 ☑️ · 38 ✓ · 2 – | 72 ✅ · 6 ☑️ · 11 ✓ · 3 – | 51 ✅ · 3 ☑️ · 32 ✓ · 7 – | 59 ✅ · 4 ☑️ · 23 ✓ · 7 – | 65 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [ColorPicker](controls/ColorPicker.md) | 91 | 47 ✅ · 3 ☑️ · 39 ✓ · 2 – | 44 ✅ · 3 ☑️ · 38 ✓ · 6 – | 91 – | 52 ✅ · 3 ☑️ · 30 ✓ · 6 – | 58 ✅ · 3 ☑️ · 23 ✓ · 7 – | 63 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [DatePicker](controls/DatePicker.md) | 103 | 52 ✅ · 3 ☑️ · 40 ✓ · 8 – | 45 ✅ · 2 ☑️ · 38 ✓ · 14 – | 76 ✅ · 6 ☑️ · 14 ✓ · 5 – | 62 ✅ · 5 ☑️ · 30 ✓ · 6 – | 67 ✅ · 6 ☑️ · 23 ✓ · 7 – | 71 ✅ · 2 ☑️ · 22 ✓ · 7 – |
| [Ellipse](controls/Ellipse.md) | 93 | 50 ✅ · 3 ☑️ · 39 ✓ · 1 – | 49 ✅ · 4 ☑️ · 38 ✓ · 2 – | 72 ✅ · 6 ☑️ · 11 ✓ · 3 – | 51 ✅ · 3 ☑️ · 32 ✓ · 7 – | 59 ✅ · 4 ☑️ · 23 ✓ · 7 – | 65 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Grid](controls/Grid.md) | 100 | 57 ✅ · 2 ☑️ · 39 ✓ · 1 – | 56 ✅ · 3 ☑️ · 38 ✓ · 2 – | 81 ✅ · 5 ☑️ · 11 ✓ · 3 – | 62 ✅ · 3 ☑️ · 30 ✓ · 4 – | 67 ✅ · 2 ☑️ · 23 ✓ · 7 – | 73 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Image](controls/Image.md) | 89 | 45 ✅ · 3 ☑️ · 39 ✓ · 1 – | 46 ✅ · 3 ☑️ · 38 ✓ · 2 – | 68 ✅ · 5 ☑️ · 11 ✓ · 3 – | 48 ✅ · 2 ☑️ · 32 ✓ · 7 – | 55 ✅ · 3 ☑️ · 23 ✓ · 7 – | 61 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [ItemsView](controls/ItemsView.md) | 101 | 51 ✅ · 3 ☑️ · 42 ✓ · 5 – | 50 ✅ · 3 ☑️ · 42 ✓ · 6 – | 79 ✅ · 5 ☑️ · 12 ✓ · 4 – | 59 ✅ · 3 ☑️ · 30 ✓ · 9 – | 65 ✅ · 2 ☑️ · 23 ✓ · 10 – | 70 ✅ · 2 ☑️ · 23 ✓ · 6 – |
| [Layout](controls/Layout.md) | 99 | 53 ✅ · 2 ☑️ · 39 ✓ · 1 – | 54 ✅ · 3 ☑️ · 38 ✓ · 2 – | 77 ✅ · 5 ☑️ · 11 ✓ · 3 – | 59 ✅ · 3 ☑️ · 30 ✓ · 6 – | 62 ✅ · 2 ☑️ · 23 ✓ · 7 – | 72 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Line](controls/Line.md) | 94 | 51 ✅ · 3 ☑️ · 39 ✓ · 1 – | 51 ✅ · 3 ☑️ · 38 ✓ · 2 – | 74 ✅ · 5 ☑️ · 11 ✓ · 3 – | 53 ✅ · 2 ☑️ · 32 ✓ · 7 – | 61 ✅ · 3 ☑️ · 23 ✓ · 7 – | 67 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Map](controls/Map.md) | 93 | 48 ✅ · 3 ☑️ · 40 ✓ · 2 – | 48 ✅ · 3 ☑️ · 39 ✓ · 3 – | 93 🧩 | 93 🧩 | 93 🧩 | 93 🧩 |
| [Path](controls/Path.md) | 96 | 53 ✅ · 3 ☑️ · 39 ✓ · 1 – | 52 ✅ · 4 ☑️ · 38 ✓ · 2 – | 75 ✅ · 6 ☑️ · 11 ✓ · 3 – | 54 ✅ · 3 ☑️ · 32 ✓ · 7 – | 62 ✅ · 4 ☑️ · 23 ✓ · 7 – | 68 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Picker](controls/Picker.md) | 105 | 56 ✅ · 3 ☑️ · 40 ✓ · 3 – | 50 ✅ · 4 ☑️ · 42 ✓ · 6 – | 77 ✅ · 6 ☑️ · 11 ✓ · 6 – | 66 ✅ · 3 ☑️ · 30 ✓ · 6 – | 66 ✅ · 3 ☑️ · 23 ✓ · 13 – | 57 ✅ · 1 ☑️ · 21 ✓ · 16 – |
| [Polygon](controls/Polygon.md) | 97 | 54 ✅ · 3 ☑️ · 39 ✓ · 1 – | 53 ✅ · 4 ☑️ · 38 ✓ · 2 – | 76 ✅ · 6 ☑️ · 11 ✓ · 3 – | 55 ✅ · 3 ☑️ · 32 ✓ · 7 – | 63 ✅ · 4 ☑️ · 23 ✓ · 7 – | 69 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Polyline](controls/Polyline.md) | 97 | 54 ✅ · 3 ☑️ · 39 ✓ · 1 – | 53 ✅ · 4 ☑️ · 38 ✓ · 2 – | 76 ✅ · 6 ☑️ · 11 ✓ · 3 – | 55 ✅ · 3 ☑️ · 32 ✓ · 7 – | 63 ✅ · 4 ☑️ · 23 ✓ · 7 – | 69 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [ProgressBar](controls/ProgressBar.md) | 87 | 42 ✅ · 3 ☑️ · 39 ✓ · 3 – | 43 ✅ · 3 ☑️ · 38 ✓ · 3 – | 67 ✅ · 5 ☑️ · 11 ✓ · 3 – | 48 ✅ · 2 ☑️ · 30 ✓ · 7 – | 53 ✅ · 3 ☑️ · 24 ✓ · 7 – | 60 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Rectangle](controls/Rectangle.md) | 96 | 55 ✅ · 3 ☑️ · 37 ✓ · 1 – | 54 ✅ · 4 ☑️ · 36 ✓ · 2 – | 75 ✅ · 6 ☑️ · 11 ✓ · 3 – | 54 ✅ · 3 ☑️ · 32 ✓ · 7 – | 64 ✅ · 4 ☑️ · 21 ✓ · 7 – | 70 ✅ · 3 ☑️ · 20 ✓ · 3 – |
| [SafeAreaInset](controls/SafeAreaInset.md) | 87 | 42 ✅ · 4 ☑️ · 39 ✓ · 2 – | 42 ✅ · 4 ☑️ · 38 ✓ · 3 – | 66 ✅ · 6 ☑️ · 11 ✓ · 4 – | 45 ✅ · 4 ☑️ · 30 ✓ · 7 – | 52 ✅ · 3 ☑️ · 23 ✓ · 8 – | 58 ✅ · 3 ☑️ · 22 ✓ · 4 – |
| [ScrollView](controls/ScrollView.md) | 100 | 48 ✅ · 4 ☑️ · 40 ✓ · 8 – | 52 ✅ · 3 ☑️ · 38 ✓ · 5 – | 75 ✅ · 5 ☑️ · 12 ✓ · 7 – | 58 ✅ · 3 ☑️ · 30 ✓ · 9 – | 65 ✅ · 2 ☑️ · 23 ✓ · 10 – | 67 ✅ · 2 ☑️ · 22 ✓ · 9 – |
| [SearchField](controls/SearchField.md) | 116 | 64 ✅ · 5 ☑️ · 39 ✓ · 6 – | 70 ✅ · 3 ☑️ · 40 ✓ · 3 – | 91 ✅ · 6 ☑️ · 13 ✓ · 4 – | 70 ✅ · 7 ☑️ · 30 ✓ · 9 – | 74 ✅ · 5 ☑️ · 29 ✓ · 8 – | 89 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Separator](controls/Separator.md) | 85 | 41 ✅ · 3 ☑️ · 39 ✓ · 2 – | 41 ✅ · 3 ☑️ · 38 ✓ · 3 – | 65 ✅ · 5 ☑️ · 11 ✓ · 3 – | 44 ✅ · 3 ☑️ · 31 ✓ · 6 – | 52 ✅ · 3 ☑️ · 23 ✓ · 7 – | 58 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Slider](controls/Slider.md) | 95 | 48 ✅ · 3 ☑️ · 39 ✓ · 3 – | 46 ✅ · 3 ☑️ · 40 ✓ · 6 – | 71 ✅ · 5 ☑️ · 11 ✓ · 7 – | 54 ✅ · 3 ☑️ · 30 ✓ · 6 – | 59 ✅ · 3 ☑️ · 24 ✓ · 9 – | 68 ✅ · 1 ☑️ · 22 ✓ · 4 – |
| [Spacer](controls/Spacer.md) | 90 | 48 ✅ · 2 ☑️ · 39 ✓ · 1 – | 47 ✅ · 3 ☑️ · 38 ✓ · 2 – | 71 ✅ · 5 ☑️ · 11 ✓ · 3 – | 51 ✅ · 3 ☑️ · 32 ✓ · 4 – | 58 ✅ · 2 ☑️ · 23 ✓ · 7 – | 63 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Spinner](controls/Spinner.md) | 87 | 41 ✅ · 3 ☑️ · 40 ✓ · 3 – | 43 ✅ · 3 ☑️ · 38 ✓ · 3 – | 67 ✅ · 5 ☑️ · 11 ✓ · 3 – | 45 ✅ · 3 ☑️ · 31 ✓ · 7 – | 54 ✅ · 3 ☑️ · 23 ✓ · 7 – | 60 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [SplitView](controls/SplitView.md) | 99 | 52 ✅ · 2 ☑️ · 39 ✓ · 1 – | 53 ✅ · 3 ☑️ · 38 ✓ · 2 – | 77 ✅ · 5 ☑️ · 11 ✓ · 3 – | 58 ✅ · 3 ☑️ · 31 ✓ · 6 – | 62 ✅ · 2 ☑️ · 23 ✓ · 7 – | 72 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Stack](controls/Stack.md) | 99 | 57 ✅ · 2 ☑️ · 38 ✓ · 1 – | 55 ✅ · 3 ☑️ · 38 ✓ · 2 – | 80 ✅ · 5 ☑️ · 11 ✓ · 3 – | 62 ✅ · 3 ☑️ · 29 ✓ · 4 – | 66 ✅ · 2 ☑️ · 23 ✓ · 7 – | 72 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Stepper](controls/Stepper.md) | 93 | 49 ✅ · 3 ☑️ · 39 ✓ · 2 – | 46 ✅ · 3 ☑️ · 38 ✓ · 6 – | 69 ✅ · 5 ☑️ · 11 ✓ · 7 – | 53 ✅ · 4 ☑️ · 30 ✓ · 6 – | 60 ✅ · 3 ☑️ · 23 ✓ · 7 – | 66 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Surface](controls/Surface.md) | 88 | 46 ✅ · 2 ☑️ · 39 ✓ · 1 – | 45 ✅ · 3 ☑️ · 38 ✓ · 2 – | 69 ✅ · 5 ☑️ · 11 ✓ · 3 – | 49 ✅ · 3 ☑️ · 32 ✓ · 4 – | 56 ✅ · 2 ☑️ · 23 ✓ · 7 – | 61 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Text](controls/Text.md) | 103 | 58 ✅ · 4 ☑️ · 39 ✓ · 1 – | 60 ✅ · 2 ☑️ · 38 ✓ · 2 – | 83 ✅ · 6 ☑️ · 11 ✓ · 2 – | 63 ✅ · 3 ☑️ · 31 ✓ · 6 – | 69 ✅ · 4 ☑️ · 24 ✓ · 6 – | 76 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TextEditor](controls/TextEditor.md) | 114 | 67 ✅ · 4 ☑️ · 39 ✓ · 3 – | 68 ✅ · 3 ☑️ · 40 ✓ · 3 – | 90 ✅ · 6 ☑️ · 13 ✓ · 3 – | 74 ✅ · 4 ☑️ · 30 ✓ · 6 – | 73 ✅ · 5 ☑️ · 29 ✓ · 7 – | 87 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TextField](controls/TextField.md) | 117 | 66 ✅ · 5 ☑️ · 39 ✓ · 4 – | 71 ✅ · 3 ☑️ · 40 ✓ · 3 – | 92 ✅ · 6 ☑️ · 13 ✓ · 4 – | 74 ✅ · 6 ☑️ · 30 ✓ · 6 – | 75 ✅ · 5 ☑️ · 29 ✓ · 8 – | 89 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [TimePicker](controls/TimePicker.md) | 101 | 50 ✅ · 3 ☑️ · 40 ✓ · 8 – | 46 ✅ · 2 ☑️ · 38 ✓ · 11 – | 76 ✅ · 6 ☑️ · 12 ✓ · 5 – | 57 ✅ · 4 ☑️ · 30 ✓ · 6 – | 66 ✅ · 3 ☑️ · 24 ✓ · 7 – | 69 ✅ · 2 ☑️ · 22 ✓ · 7 – |
| [Toggle](controls/Toggle.md) | 113 | 58 ✅ · 11 ☑️ · 39 ✓ · 4 – | 56 ✅ · 12 ☑️ · 39 ✓ · 6 – | 77 ✅ · 17 ☑️ · 12 ✓ · 5 – | 65 ✅ · 12 ☑️ · 30 ✓ · 6 – | 69 ✅ · 12 ☑️ · 25 ✓ · 7 – | 77 ✅ · 11 ☑️ · 22 ✓ · 3 – |
| [Toolbar](controls/Toolbar.md) | 89 | 41 ✅ · 4 ☑️ · 39 ✓ · 5 – | 43 ✅ · 4 ☑️ · 38 ✓ · 4 – | 64 ✅ · 6 ☑️ · 11 ✓ · 7 – | 46 ✅ · 4 ☑️ · 30 ✓ · 8 – | 53 ✅ · 4 ☑️ · 23 ✓ · 9 – | 61 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [WebView](controls/WebView.md) | 99 | 54 ✅ · 3 ☑️ · 40 ✓ · 2 – | 54 ✅ · 3 ☑️ · 39 ✓ · 3 – | 76 ✅ · 5 ☑️ · 11 ✓ · 6 – | 58 ✅ · 14 ✓ · 24 – | 66 ✅ · 3 ☑️ · 23 ✓ · 7 – | 66 ✅ · 2 ☑️ · 22 ✓ · 6 – |
| [ZStack](controls/ZStack.md) | 97 | 51 ✅ · 2 ☑️ · 42 ✓ · 1 – | 50 ✅ · 3 ☑️ · 41 ✓ · 2 – | 75 ✅ · 5 ☑️ · 13 ✓ · 4 – | 56 ✅ · 3 ☑️ · 33 ✓ · 4 – | 61 ✅ · 2 ☑️ · 26 ✓ · 7 – | 67 ✅ · 2 ☑️ · 25 ✓ · 3 – |
| ✅ |  | 1910 | 1897 | 2633 | 2033 | 2249 | 2476 |
| ✓ |  | 1456 | 1429 | 402 | 1094 | 857 | 794 |
| – |  | 96 | 137 | 232 | 246 | 270 | 145 |
| **Met** | 3611 | **3462** | **3463** | **3267** | **3373** | **3376** | **3415** |
| 🧩 |  | 0 | 0 | 93 | 93 | 93 | 93 |
| ❌ |  | 0 | 0 | 0 | 0 | 0 | 0 |

### Application structure

| Part | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Anchor](controls/Anchor.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Application](controls/Application.md) | 24 | 11 ✅ · 12 ✓ · 1 – | 13 ✅ · 11 ✓ | 10 ✅ · 1 ☑️ · 12 ✓ · 1 – | 19 ✅ · 4 ✓ · 1 – | 15 ✅ · 7 ✓ · 1 – | 16 ✅ · 1 ☑️ · 6 ✓ · 1 – |
| [BottomView](controls/BottomView.md) | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ☑️ | 1 ✅ |
| [ButtonMenu](controls/ButtonMenu.md) | 0 | ✅ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ContextMenu](controls/ContextMenu.md) | 0 | ◐ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ControlContent](controls/ControlContent.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MapMarker](controls/MapMarker.md) | 6 | 6 ✅ | 4 ✅ · 2 ✓ | 6 🧩 | 6 🧩 | 6 🧩 | 6 🧩 |
| [Menu](controls/Menu.md) | 3 | 3 ✅ | 2 ✅ · 1 ☑️ | 2 ✅ · 1 – | 3 ✅ | 2 ✅ · 1 – | 3 ✅ |
| [MenuBar](controls/MenuBar.md) | 1 | 1 ✓ | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [MenuHeading](controls/MenuHeading.md) | 1 | 1 ✅ | 1 ☑️ | 1 – | 1 – | 1 ✅ | 1 ✅ |
| [MenuItem](controls/MenuItem.md) | 7 | 6 ✅ · 1 ☑️ | 6 ✅ · 1 ☑️ | 5 ✅ · 2 – | 7 ✅ | 4 ✅ · 3 – | 7 ✅ |
| [MenuPicker](controls/MenuPicker.md) | 6 | 5 ✅ · 1 – | 5 ✅ · 1 – | 5 ✅ · 1 – | 5 ✅ · 1 – | 5 ✅ · 1 – | 6 ✅ |
| [MenuSeparator](controls/MenuSeparator.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuToggle](controls/MenuToggle.md) | 8 | 7 ✅ · 1 ☑️ | 7 ✅ · 1 ☑️ | 5 ✅ · 3 – | 8 ✅ | 5 ✅ · 3 – | 8 ✅ |
| [NavigationStack](controls/NavigationStack.md) | 12 | 4 ✅ · 3 ☑️ · 2 ✓ · 2 – | 9 ✅ · 1 ✓ · 2 – | 7 ✅ · 2 ☑️ · 1 ✓ · 2 – | 7 ✅ · 1 ☑️ · 2 ✓ · 2 – | 4 ✅ · 2 ☑️ · 1 ✓ · 4 – | 10 ✅ · 1 ☑️ · 1 ✓ |
| [Overlay](controls/Overlay.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Page](controls/Page.md) | 16 | 12 ✅ · 1 ✓ | 15 ✅ · 1 ✓ | 14 ✅ · 1 ✓ · 1 – | 14 ✅ · 1 ✓ · 1 – | 13 ✅ · 1 ✓ · 2 – | 14 ✅ · 1 ✓ |
| [Popover](controls/Popover.md) | 2 | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 2 ✅ |
| [Scene](controls/Scene.md) | 4 | 4 ✅ | 3 ✅ | 3 ✅ | 4 ✅ | 4 ✅ | 3 ✅ · 1 – |
| [ScrollEdge](controls/ScrollEdge.md) | 2 |  |  |  |  |  |  |
| [Sheet](controls/Sheet.md) | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [SidebarView](controls/SidebarView.md) | 15 | 8 ✅ · 3 ☑️ · 1 ✓ · 3 – | 10 ✅ · 3 ✓ · 2 – | 5 ✅ · 4 ☑️ · 4 ✓ · 2 – | 8 ✅ · 3 ☑️ · 2 ✓ · 2 – | 6 ✅ · 4 ☑️ · 1 ✓ · 3 – | 11 ✅ · 3 ☑️ · 1 ✓ |
| [SplitDivider](controls/SplitDivider.md) | 7 | 6 ✅ · 1 ✓ | 4 ✅ · 3 ✓ | 5 ✅ · 2 ✓ | 6 ✅ · 1 ✓ | 5 ✅ · 2 ✓ | 7 ✅ |
| [TabView](controls/TabView.md) | 14 | 6 ✅ · 3 ☑️ · 2 ✓ · 2 – | 11 ✅ · 1 ✓ · 2 – | 9 ✅ · 2 ☑️ · 1 ✓ · 2 – | 10 ✅ · 1 ☑️ · 1 ✓ · 2 – | 6 ✅ · 2 ☑️ · 1 ✓ · 4 – | 12 ✅ · 1 ☑️ · 1 ✓ |
| [TextSpan](controls/TextSpan.md) | 12 | 11 ✅ · 1 – | 12 ✅ | 11 ✅ · 1 – | 11 ✅ · 1 – | 12 ✅ | 12 ✅ |
| [TextSpans](controls/TextSpans.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ToolbarButton](controls/ToolbarButton.md) | 27 | 5 ✅ · 1 ☑️ · 2 ✓ · 17 – | 6 ✅ · 1 ☑️ · 1 ✓ · 18 – | 6 ✅ · 2 ☑️ · 19 – | 8 ✅ · 2 ✓ · 17 – | 8 ✅ · 1 ✓ · 18 – | 27 ✅ |
| [ToolbarGroup](controls/ToolbarGroup.md) | 16 | 6 ✅ · 10 – | 6 ✅ · 10 – | 5 ✅ · 1 ☑️ · 10 – | 7 ✅ · 9 – | 7 ✅ · 9 – | 15 ✅ · 1 – |
| [ToolbarLabel](controls/ToolbarLabel.md) | 16 | 2 ✅ · 13 – | 3 ✅ · 13 – | 2 ✅ · 14 – | 3 ✅ · 13 – | 2 ✅ · 14 – | 16 ✅ |
| [ToolbarSearchField](controls/ToolbarSearchField.md) | 6 | 5 ✅ · 1 – | 6 ✅ | 6 ✅ | 5 ✅ · 1 – | 4 ✅ · 2 – | 6 ✅ |
| [ToolbarSpacer](controls/ToolbarSpacer.md) | 1 | 1 ☑️ | 1 ☑️ | 1 – | 1 – | 1 – | 1 ☑️ |
| [ToolbarToggle](controls/ToolbarToggle.md) | 26 | 7 ✅ · 1 ☑️ · 17 – | 8 ✅ · 1 ☑️ · 17 – | 6 ✅ · 2 ☑️ · 18 – | 7 ✅ · 2 ✓ · 17 – | 8 ✅ · 18 – | 26 ✅ |
| [Window](controls/Window.md) | 24 | 15 ✅ · 2 ☑️ · 5 ✓ · 1 – | 4 ✅ · 1 ☑️ · 4 ✓ · 9 – | 3 ✅ · 2 ☑️ · 5 ✓ · 12 – | 17 ✅ · 1 ☑️ · 5 ✓ · 1 – | 9 ✅ · 3 ☑️ · 4 ✓ · 8 – | 4 ✅ · 1 ☑️ · 4 ✓ · 15 – |
| ✅ |  | 134 | 138 | 114 | 154 | 124 | 210 |
| ✓ |  | 28 | 29 | 27 | 21 | 19 | 14 |
| – |  | 69 | 74 | 91 | 70 | 92 | 18 |
| **Met** | 259 | **231** | **241** | **232** | **245** | **235** | **242** |
| 🧩 |  | 0 | 0 | 6 | 6 | 6 | 6 |
| ❌ |  | 0 | 0 | 0 | 0 | 0 | 0 |
<!-- dictionary:end -->

## Contract members

A row per contract with properties or events - the tiers, then the elements -
naming them: a property by its modifier's name, an event with the `on…`
modifier it is heard through beside it. "Count" is how many members the row
names. An element's row counts them by mark on each host; a tier's carries no
mark, its members marked on the page of each element wearing it. A contract's
acts are under [Host acts](#host-acts); each member's own mark, its value and
its layer are on the element's page in [the control dictionary](controls/README.md).

<!-- members:begin -->
### Tiers

| Tier | Members | Count |
| --- | --- | --- |
| [AutomationElement](controls/tiers/AutomationElement.md) | `accessibilityIdentifier` | 1 |
| [VisualElement](controls/tiers/VisualElement.md) | `accessibilityActionPerformed`, `accessibilityActions`, `onAccessibilityAdjusted` (`accessibilityAdjusted`), `accessibilityHeading`, `accessibilityHint`, `accessibilityLabel`, `accessibilityPresence`, `accessibilityRole`, `accessibilityValue`, `layoutFrame`, `presentationFrame`, `height`, `ignoresInput`, `isVisible`, `layoutDirection`, `maximumHeight`, `maximumWidth`, `minimumHeight`, `minimumWidth`, `opacity`, `pivotX`, `pivotY`, `rotation`, `rotationX`, `rotationY`, `scale`, `scaleX`, `scaleY`, `tooltip`, `translationX`, `translationY`, `width`, `zIndex` | 33 |
| [View](controls/tiers/View.md) | `allowsDrop`, `area`, `onDragEntered` (`dragEntered`), `onDragExited` (`dragExited`), `onDragStarting` (`dragStarting`), `dragText`, `onDropped` (`textDropped`), `droppedFileTypes`, `onDragEnded` (`dragEnded`), `onDismissed` (`dismissed`), `onDropped` (`filesDropped`), `heldChanged`, `layoutFrameChanged`, `presentationFrameChanged`, `gridColumn`, `gridColumnSpan`, `gridRow`, `gridRowSpan`, `onLongPressed` (`longPressed`), `longPressDuration`, `horizontalAlignment`, `interaction`, `isDraggable`, `localDragScope`, `margin`, `panTouchCount`, `onPanUpdated` (`panUpdated`), `layoutBody`, `onPinchUpdated` (`pinchUpdated`), `onPointerMoved` (`pointerMoved`), `onPointerPressed` (`pointerPressed`), `onPointerReleased` (`pointerReleased`), `onRotationUpdated` (`rotationUpdated`), `swipeDirections`, `swipeThreshold`, `onSwiped` (`swiped`), `splitLength`, `takesOneTapPerRun`, `tapCount`, `onTapped` (`tapped`), `transition`, `transitionID`, `transitionScope`, `verticalAlignment` | 44 |
| [LayoutElement](controls/tiers/LayoutElement.md) | `ignoresSafeArea`, `clipsContent`, `letsInputThrough`, `layoutBodies`, `onFocusWithinChanged` (`focusWithinChanged`) | 5 |
| [StackElement](controls/tiers/StackElement.md) | `lineAlignment`, `lineSpacing`, `spacing`, `wraps` | 4 |
| [TextInput](controls/tiers/TextInput.md) | `inputPurpose`, `isReadOnly`, `isSpellCheckEnabled`, `isTextPredictionEnabled`, `maximumLength`, `placeholderColor`, `selection`, `onSelectionChanged` (`selectionChanged`), `onTextChanged` (`textChanged`) | 9 |
| [Shape](controls/tiers/Shape.md) | `geometryTransform`, `stroke`, `dashPhase`, `dash`, `lineCap`, `lineWidth` | 6 |
| [FilledShape](controls/tiers/FilledShape.md) | `fill` | 1 |
| [CorneredShape](controls/tiers/CorneredShape.md) | `lineJoin`, `miterLimit` | 2 |
| [TextualElement](controls/tiers/TextualElement.md) | `textCase` | 1 |
| [PointsShape](controls/tiers/PointsShape.md) | `points`, `fillRule` | 2 |
| [LineBreakElement](controls/tiers/LineBreakElement.md) | `lineBreak` | 1 |
| [PlaceholderElement](controls/tiers/PlaceholderElement.md) | `placeholder` | 1 |
| [StyledElement](controls/tiers/StyledElement.md) | `style` | 1 |
| [TextElement](controls/tiers/TextElement.md) | `text` | 1 |
| [ShortcutElement](controls/tiers/ShortcutElement.md) | `keyboardShortcut` | 1 |
| [IconElement](controls/tiers/IconElement.md) | `icon` | 1 |
| [BackgroundElement](controls/tiers/BackgroundElement.md) | `background` | 1 |
| [EnabledElement](controls/tiers/EnabledElement.md) | `isEnabled` | 1 |
| [ClickElement](controls/tiers/ClickElement.md) | `onClicked` (`clicked`) | 1 |
| [RangeElement](controls/tiers/RangeElement.md) | `value`, `onValueChanged` (`valueChanged`), `minimum`, `maximum` | 4 |
| [SubmitElement](controls/tiers/SubmitElement.md) | `onSubmitted` (`submitted`), `submitLabel` | 2 |
| [TextFieldElement](controls/tiers/TextFieldElement.md) | `showsClearButton` | 1 |
| [SessionElement](controls/tiers/SessionElement.md) | `activated`, `deactivated`, `stopped` | 3 |
| [HoverElement](controls/tiers/HoverElement.md) | `onPointerEntered` (`pointerEntered`), `onPointerExited` (`pointerExited`) | 2 |
| [PressElement](controls/tiers/PressElement.md) | `onPressed` (`pressed`), `onReleased` (`released`) | 2 |
| [ControlContentElement](controls/tiers/ControlContentElement.md) | `showsContent` | 1 |
| [PresentedElement](controls/tiers/PresentedElement.md) | `isPresented`, `isPresentedChanged` | 2 |
| [PopupElement](controls/tiers/PopupElement.md) | `isOpen`, `onOpened` (`opened`), `onClosed` (`closed`) | 3 |
| [ToggleElement](controls/tiers/ToggleElement.md) | `isOn`, `onToggled` (`toggled`), `offIcon` | 3 |
| [ChoiceElement](controls/tiers/ChoiceElement.md) | `options`, `selectedIndex`, `onSelectionChanged` (`selectedIndexChanged`) | 3 |
| [TextColorElement](controls/tiers/TextColorElement.md) | `textColor` | 1 |
| [FontElement](controls/tiers/FontElement.md) | `fontAttributes`, `fontWeight`, `textRole`, `isFontAutoScalingEnabled`, `fontFamily`, `fontSize` | 6 |
| [TextAlignmentElement](controls/tiers/TextAlignmentElement.md) | `horizontalTextAlignment` | 1 |
| [LineHeightElement](controls/tiers/LineHeightElement.md) | `lineHeight` | 1 |
| [LetterSpacingElement](controls/tiers/LetterSpacingElement.md) | `letterSpacing` | 1 |
| [TextDecorationsElement](controls/tiers/TextDecorationsElement.md) | `textDecorations` | 1 |
| [PaddingElement](controls/tiers/PaddingElement.md) | `padding` | 1 |
| [BorderElement](controls/tiers/BorderElement.md) | `shape`, `stroke`, `lineWidth` | 3 |
| [DividedElement](controls/tiers/DividedElement.md) | `dividerThickness`, `dividerStyle` | 2 |
| [ContentModeElement](controls/tiers/ContentModeElement.md) | `contentMode` | 1 |
| [TintElement](controls/tiers/TintElement.md) | `tint` | 1 |
| [LanguageElement](controls/tiers/LanguageElement.md) | `language` | 1 |
| [KeyboardElement](controls/tiers/KeyboardElement.md) | `onKeyPressed` (`keyPressed`), `keysTaken` | 2 |
| [FocusElement](controls/tiers/FocusElement.md) | `isFocusedChanged` | 1 |
| [RefreshElement](controls/tiers/RefreshElement.md) | `isRefreshEnabled`, `isRefreshing`, `onRefreshRequested` (`refreshRequested`) | 3 |
| [BarElement](controls/tiers/BarElement.md) | `barBackground`, `barForegroundColor`, `barButtonStyle`, `barGroupSpacing` | 4 |
| [BarScrollEdgeElement](controls/tiers/BarScrollEdgeElement.md) | `barScrollEdge` | 1 |
| [ActionElement](controls/tiers/ActionElement.md) | `role` | 1 |
| [ButtonMenuElement](controls/tiers/ButtonMenuElement.md) | `menuOpening`, `showsMenuArrow` | 2 |
| [TextAndIconElement](controls/tiers/TextAndIconElement.md) | `shows` | 1 |
| [IconPlacementElement](controls/tiers/IconPlacementElement.md) | `iconSide`, `iconSpacing`, `iconSize` | 3 |
| [PageElement](controls/tiers/PageElement.md) | `title` | 1 |
| [OpenedLinkElement](controls/tiers/OpenedLinkElement.md) | `onLinkOpened` (`linkOpened`) | 1 |
| [WindowCloseElement](controls/tiers/WindowCloseElement.md) | `onWindowCloseRequested` (`windowCloseRequested`) | 1 |

### Elements

| Element | Members | Count | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | --- | --- | :---: | :---: | :---: | :---: | :---: | :---: |
| [BottomView](controls/BottomView.md) | `scrollEdge` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ☑️ | 1 ✅ |
| [Button](controls/Button.md) | `role`, `kind`, `address` | 3 | 2 ✅ · 1 ✓ | 2 ✅ · 1 ✓ | 2 ☑️ · 1 ✓ | 2 ✅ · 1 ✓ | 2 ✅ · 1 ✓ | 2 ✅ · 1 ✓ |
| [Canvas](controls/Canvas.md) | `drawing` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [ColorPicker](controls/ColorPicker.md) | `choosesOpacity`, `color`, `onColorChanged` (`colorChanged`) | 3 | 3 ✅ | 3 ✅ | 3 – | 3 ✅ | 3 ✅ | 2 ✅ · 1 – |
| [DatePicker](controls/DatePicker.md) | `date`, `onDateChanged` (`dateChanged`), `format`, `maximum`, `minimum` | 5 | 3 ✅ · 1 ✓ · 1 – | 4 ✅ | 2 ✅ · 3 ✓ | 4 ✅ · 1 ☑️ | 2 ✅ · 3 ☑️ | 4 ✅ |
| [Grid](controls/Grid.md) | `columnSpacing`, `columns`, `rowSpacing`, `rows`, `safeAreaInset`, `insetCoveredChanged` | 6 | 6 ✅ | 6 ✅ | 6 ✅ | 6 ✅ | 6 ✅ | 6 ✅ |
| [Image](controls/Image.md) | `isAnimating`, `source` | 2 | 1 ✅ | 2 ✅ | 1 ✅ | 2 ✅ | 1 ✅ | 1 ✅ |
| [ItemsView](controls/ItemsView.md) | `items`, `itemsLayout`, `selectionMode`, `selectedItems`, `selectedItemsChanged`, `itemActivated`, `endReachedWithin`, `endReached`, `itemsReachChanged` | 9 | 6 ✅ · 3 ✓ | 5 ✅ · 4 ✓ | 9 ✅ | 9 ✅ | 9 ✅ | 8 ✅ · 1 ✓ |
| [Layout](controls/Layout.md) | `itemDismissed`, `itemDragUpdated`, `layout`, `mirrorsRightToLeft`, `parameters`, `settled` | 6 | 6 ✅ | 6 ✅ | 6 ✅ | 6 ✅ | 6 ✅ | 6 ✅ |
| [Line](controls/Line.md) | `from`, `to` | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [Map](controls/Map.md) | `isScrollEnabled`, `showsTraffic`, `isZoomEnabled`, `onLocationClicked` (`locationClicked`), `region`, `showsUserLocation`, `imagery` | 7 | 6 ✅ · 1 ✓ | 6 ✅ · 1 ✓ | 7 🧩 | 7 🧩 | 7 🧩 | 7 🧩 |
| [MapMarker](controls/MapMarker.md) | `onDetailsClicked` (`detailsClicked`), `location`, `meaning`, `onSelected` (`selected`), `subtitle` | 5 | 5 ✅ | 3 ✅ · 2 ✓ | 5 🧩 | 5 🧩 | 5 🧩 | 5 🧩 |
| [MenuBar](controls/MenuBar.md) | `order` | 1 | 1 ✓ | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [MenuPicker](controls/MenuPicker.md) | `optionsVersion` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [NavigationStack](controls/NavigationStack.md) | `popped` | 1 | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✓ | 1 ✅ | 1 ✅ |
| [Page](controls/Page.md) | `onAppearing` (`appearing`), `backButtonTitle`, `onDisappearing` (`disappearing`), `showsBackButton`, `showsCloseButton`, `showsNavigationBar`, `showsTitle`, `titlePosition`, `onNavigatedFrom` (`navigatedFrom`), `onNavigatedTo` (`navigatedTo`), `onNavigatingFrom` (`navigatingFrom`) | 11 | 9 ✅ | 11 ✅ | 10 ✅ · 1 – | 10 ✅ · 1 – | 10 ✅ · 1 – | 10 ✅ |
| [Path](controls/Path.md) | `data` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [Picker](controls/Picker.md) | `kind` | 1 | 1 ✅ | 1 ☑️ | 1 ☑️ | 1 ✅ | 1 ✅ | 1 ✅ |
| [ProgressBar](controls/ProgressBar.md) | `progress` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [Rectangle](controls/Rectangle.md) | `cornerRadius` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [SafeAreaInset](controls/SafeAreaInset.md) | `edge`, `spacing` | 2 | 1 ✅ · 1 ☑️ | 1 ✅ · 1 ☑️ | 1 ✅ · 1 ☑️ | 1 ✅ · 1 ☑️ | 1 ✅ · 1 ☑️ | 1 ✅ · 1 ☑️ |
| [Scene](controls/Scene.md) | `windowClosed` | 1 | 1 ✅ |  |  | 1 ✅ | 1 ✅ | 1 – |
| [ScrollEdge](controls/ScrollEdge.md) | `edges`, `treatment` | 2 |  |  |  |  |  |  |
| [ScrollView](controls/ScrollView.md) | `orientations`, `horizontalScrollIndicator`, `scrollOffset`, `onScrollStopped` (`scrollStopped`), `verticalScrollIndicator` | 5 | 4 ✅ · 1 ✓ | 3 ✅ | 5 ✅ | 5 ✅ | 5 ✅ | 5 ✅ |
| [SidebarView](controls/SidebarView.md) | `showsSidebar`, `showsSidebarToggle`, `showsSidebarChanged`, `sidebarBackground`, `sidebarOverlayBackground`, `sidebarOverlays` | 6 | 5 ✅ · 1 – | 4 ✅ · 2 ✓ | 1 ✅ · 2 ☑️ · 3 ✓ | 3 ✅ · 2 ☑️ · 1 ✓ | 4 ✅ · 2 ☑️ | 4 ✅ · 2 ☑️ |
| [Spacer](controls/Spacer.md) | `preferredWidth`, `preferredHeight` | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [Spinner](controls/Spinner.md) | `isAnimating` | 1 | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [SplitDivider](controls/SplitDivider.md) | `after`, `contextChanged` | 2 | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 2 ✅ | 1 ✅ · 1 ✓ | 2 ✅ | 2 ✅ |
| [SplitView](controls/SplitView.md) | `adjustments`, `orientation`, `resized` | 3 | 3 ✅ | 3 ✅ | 3 ✅ | 3 ✅ | 3 ✅ | 3 ✅ |
| [Stack](controls/Stack.md) | `orientation` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [Stepper](controls/Stepper.md) | `step` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [TabView](controls/TabView.md) | `selectedTab`, `onSelectionChanged` (`selectedTabChanged`), `tabShownInstead` | 3 | 2 ✅ · 1 ✓ | 3 ✅ | 3 ✅ | 3 ✅ | 3 ✅ | 3 ✅ |
| [Text](controls/Text.md) | `maximumLines`, `verticalTextAlignment`, `isSelectable` | 3 | 2 ✅ | 2 ✅ | 3 ✅ | 3 ✅ | 3 ✅ | 3 ✅ |
| [TextEditor](controls/TextEditor.md) | `growsWithText` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [TextField](controls/TextField.md) | `isPassword` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ☑️ | 1 ✅ | 1 ✅ |
| [TimePicker](controls/TimePicker.md) | `format`, `time`, `onTimeChanged` (`timeChanged`) | 3 | 1 ✅ · 1 ✓ · 1 – | 2 ✅ | 2 ✅ · 1 ✓ | 2 ✅ | 1 ✅ · 1 ✓ | 2 ✅ |
| [Toggle](controls/Toggle.md) | `kind` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [ToolbarGroup](controls/ToolbarGroup.md) | `barEdge`, `hidesWithSidebar`, `order`, `pane`, `position`, `spacing`, `standsAlone` | 7 | 5 ✅ · 2 – | 5 ✅ · 2 – | 4 ✅ · 1 ☑️ · 2 – | 6 ✅ · 1 – | 6 ✅ · 1 – | 6 ✅ · 1 – |
| [ToolbarSpacer](controls/ToolbarSpacer.md) | `width` | 1 | 1 ☑️ | 1 ☑️ | 1 – | 1 – | 1 – | 1 ☑️ |
| [WebView](controls/WebView.md) | `canGoBackChanged`, `canGoForwardChanged`, `onNavigated` (`navigated`), `onNavigating` (`navigating`), `onProcessTerminated` (`processTerminated`), `source`, `userAgent` | 7 | 6 ✅ · 1 ✓ | 6 ✅ · 1 ✓ | 7 ✅ | 7 ✅ | 7 ✅ | 5 ✅ |
| [Window](controls/Window.md) | `closeRequested`, `created`, `destroying`, `floatsOnTop`, `height`, `hidesWhenInactive`, `isMaximizable`, `isMinimizable`, `keyboardVisibilityChanged`, `maximumHeight`, `maximumWidth`, `minimumHeight`, `minimumWidth`, `title`, `width`, `windowKind`, `windowValue`, `x`, `y` | 19 | 15 ✅ · 2 ✓ · 1 – | 3 ✅ · 1 ✓ · 9 – | 3 ✅ · 2 ✓ · 12 – | 16 ✅ · 2 ✓ · 1 – | 9 ✅ · 2 ✓ · 8 – | 3 ✅ · 1 ✓ · 15 – |
| [ZStack](controls/ZStack.md) | `localDropScope`, `localDropUpdated`, `localDropRefused` | 3 | 3 ✓ | 3 ✓ | 2 ✓ · 1 – | 3 ✓ | 3 ✓ | 3 ✓ |
<!-- members:end -->

A one-axis `ScrollView` owns input along its enabled axis. When it is nested,
a dominant input on its disabled axis passes to the nearest enclosing scroller.
This behavior is part of the shared contract; no conformance case proves the
hand-off yet, so the `ScrollView` marks do not cover it.

## Complete host vocabulary

The inventory is rendered from the contracts: every node type an element
contract declares, and every name a member is declared under, so a review
sees a name enter or leave the contract. Each contract's `layer` says who
realizes the element and each of its members.

<!-- vocabulary:begin -->
### Controls and structural nodes

`Anchor`, `Application`, `BottomView`, `Button`, `ButtonMenu`, `Canvas`,
`Capsule`, `ColorPicker`, `ContextMenu`, `ControlContent`, `DatePicker`,
`Ellipse`, `Grid`, `Image`, `ItemsView`, `Layout`, `Line`, `Map`, `MapMarker`,
`Menu`, `MenuBar`, `MenuHeading`, `MenuItem`, `MenuPicker`, `MenuSeparator`,
`MenuToggle`, `NavigationStack`, `Overlay`, `Page`, `Path`, `Picker`, `Polygon`,
`Polyline`, `Popover`, `ProgressBar`, `Rectangle`, `SafeAreaInset`, `Scene`,
`ScrollEdge`, `ScrollView`, `SearchField`, `Separator`, `Sheet`, `SidebarView`,
`Slider`, `Spacer`, `Spinner`, `SplitDivider`, `SplitView`, `Stack`, `Stepper`,
`Surface`, `TabView`, `Text`, `TextEditor`, `TextField`, `TextSpan`,
`TextSpans`, `TimePicker`, `Toggle`, `Toolbar`, `ToolbarButton`, `ToolbarGroup`,
`ToolbarLabel`, `ToolbarSearchField`, `ToolbarSpacer`, `ToolbarToggle`,
`WebView`, `Window`, `ZStack`.

### Properties

`accessibilityActions`, `accessibilityHeading`, `accessibilityHint`,
`accessibilityIdentifier`, `accessibilityLabel`, `accessibilityPresence`,
`accessibilityRole`, `accessibilityValue`, `address`, `adjustments`, `after`,
`allowsDrop`, `area`, `backButtonTitle`, `background`, `barBackground`,
`barButtonStyle`, `barEdge`, `barForegroundColor`, `barGroupSpacing`,
`barScrollEdge`, `choosesOpacity`, `clipsContent`, `color`, `columns`,
`columnSpacing`, `contentMode`, `cornerRadius`, `dash`, `dashPhase`, `data`,
`date`, `dividerStyle`, `dividerThickness`, `dragText`, `drawing`,
`droppedFileTypes`, `edge`, `edges`, `endReachedWithin`, `fill`, `fillRule`,
`floatsOnTop`, `fontAttributes`, `fontFamily`, `fontSize`, `fontWeight`,
`format`, `from`, `geometryTransform`, `gridColumn`, `gridColumnSpan`,
`gridRow`, `gridRowSpan`, `growsWithText`, `height`, `hidesWhenInactive`,
`hidesWithSidebar`, `horizontalAlignment`, `horizontalScrollIndicator`,
`horizontalTextAlignment`, `icon`, `iconSide`, `iconSize`, `iconSpacing`,
`ignoresInput`, `ignoresSafeArea`, `imagery`, `inputPurpose`, `isAnimating`,
`isDraggable`, `isEnabled`, `isFontAutoScalingEnabled`, `isMaximizable`,
`isMinimizable`, `isOn`, `isOpen`, `isPassword`, `isPresented`, `isReadOnly`,
`isRefreshEnabled`, `isRefreshing`, `isScrollEnabled`, `isSelectable`,
`isSpellCheckEnabled`, `isTextPredictionEnabled`, `isVisible`, `isZoomEnabled`,
`items`, `itemsLayout`, `keyboardShortcut`, `keysTaken`, `kind`, `language`,
`layoutBodies`, `layoutBody`, `layoutDirection`, `layoutFrame`,
`letsInputThrough`, `letterSpacing`, `lineAlignment`, `lineBreak`, `lineCap`,
`lineHeight`, `lineJoin`, `lineSpacing`, `lineWidth`, `localDragScope`,
`localDropRefused`, `localDropScope`, `location`, `longPressDuration`, `margin`,
`maximum`, `maximumHeight`, `maximumLength`, `maximumLines`, `maximumWidth`,
`meaning`, `menuOpening`, `minimum`, `minimumHeight`, `minimumWidth`,
`mirrorsRightToLeft`, `miterLimit`, `offIcon`, `opacity`, `options`,
`optionsVersion`, `order`, `orientation`, `orientations`, `padding`, `pane`,
`panTouchCount`, `parameters`, `pivotX`, `pivotY`, `placeholder`,
`placeholderColor`, `points`, `position`, `preferredHeight`, `preferredWidth`,
`presentationFrame`, `progress`, `region`, `role`, `rotation`, `rotationX`,
`rotationY`, `rows`, `rowSpacing`, `safeAreaInset`, `scale`, `scaleX`, `scaleY`,
`scrollEdge`, `scrollOffset`, `selectedIndex`, `selectedItems`, `selectedTab`,
`selection`, `selectionMode`, `shape`, `shows`, `showsBackButton`,
`showsClearButton`, `showsCloseButton`, `showsContent`, `showsMenuArrow`,
`showsNavigationBar`, `showsSidebar`, `showsSidebarToggle`, `showsTitle`,
`showsTraffic`, `showsUserLocation`, `sidebarBackground`,
`sidebarOverlayBackground`, `sidebarOverlays`, `source`, `spacing`,
`splitLength`, `standsAlone`, `step`, `stroke`, `style`, `submitLabel`,
`subtitle`, `swipeDirections`, `swipeThreshold`, `takesOneTapPerRun`,
`tapCount`, `text`, `textCase`, `textColor`, `textDecorations`, `textRole`,
`time`, `tint`, `title`, `titlePosition`, `to`, `tooltip`, `transition`,
`transitionID`, `transitionScope`, `translationX`, `translationY`, `treatment`,
`userAgent`, `value`, `verticalAlignment`, `verticalScrollIndicator`,
`verticalTextAlignment`, `width`, `windowKind`, `windowValue`, `wraps`, `x`,
`y`, `zIndex`.

### Events

`accessibilityActionPerformed`, `accessibilityAdjusted`, `activated`,
`appearing`, `canGoBackChanged`, `canGoForwardChanged`, `clicked`, `closed`,
`closeRequested`, `colorChanged`, `contextChanged`, `created`, `dateChanged`,
`deactivated`, `destroying`, `detailsClicked`, `disappearing`, `dismissed`,
`dragEnded`, `dragEntered`, `dragExited`, `dragStarting`, `endReached`,
`filesDropped`, `focusWithinChanged`, `heldChanged`, `insetCoveredChanged`,
`isFocusedChanged`, `isPresentedChanged`, `itemActivated`, `itemDismissed`,
`itemDragUpdated`, `itemsReachChanged`, `keyboardVisibilityChanged`,
`keyPressed`, `layoutFrameChanged`, `linkOpened`, `localDropUpdated`,
`locationClicked`, `longPressed`, `navigated`, `navigatedFrom`, `navigatedTo`,
`navigating`, `navigatingFrom`, `opened`, `panUpdated`, `pinchUpdated`,
`pointerEntered`, `pointerExited`, `pointerMoved`, `pointerPressed`,
`pointerReleased`, `popped`, `presentationFrameChanged`, `pressed`,
`processTerminated`, `refreshRequested`, `released`, `resized`,
`rotationUpdated`, `scrollStopped`, `selected`, `selectedIndexChanged`,
`selectedItemsChanged`, `selectedTabChanged`, `selectionChanged`, `settled`,
`showsSidebarChanged`, `stopped`, `submitted`, `swiped`, `tabShownInstead`,
`tapped`, `textChanged`, `textDropped`, `timeChanged`, `toggled`,
`valueChanged`, `windowClosed`, `windowCloseRequested`.

### Acts

`alert`, `announce`, `cancelCall`, `chooseAction`, `confirm`, `currentTime`,
`evaluateJavaScript`, `focus`, `goBack`, `goForward`, `handlerFailed`,
`hideOnScreenKeyboard`, `launchAddress`, `launchFile`, `moveToRegion`,
`openFiles`, `persistSceneValue`, `persistValue`, `presentationSample`,
`prompt`, `readClipboard`, `readFile`, `reload`, `replaceFile`, `saveFile`,
`scrollTo`, `sendRequest`, `share`, `unfocus`, `useAccentColor`, `useTheme`,
`utcOffset`, `writeClipboard`.
<!-- vocabulary:end -->
