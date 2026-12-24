# Platform contract

What each platform does with everything StateUI offers, proved by tests: AppKit
on macOS, UIKit on iOS and iPadOS, Android Views, WinUI 3 on Windows, GTK 4 on
Linux, and the Web. Look here before you rely on something on a platform you
have not tried.

| You want to know | Look at |
| --- | --- |
| whether a platform has a control | [Control creation](#control-creation) |
| what one control does on each platform, property by property | its page in the [control dictionary](controls/README.md) |
| how much of a control a platform has | [Contract members](#contract-members) |
| which native control stands for it | [Native control mapping](#native-control-mapping) |
| whether the platform tells a fact: the battery, the text size | [Not every platform tells every fact](concepts/environment.md#what-the-library-offers) |
| what differs in windows, links, permissions and packaging | [the platform's own page](hosts/README.md) |
| whether the platform honors a member, while the application runs | [`device.honors`](concepts/environment.md#what-the-platform-honors) |

## Reading the matrix

A mark is a test's verdict. Nobody writes one by hand.

| Mark | For your application |
| :---: | --- |
| ✅ ✓ | It works there. |
| ☑️ | It works, but not all of it: the element's page says what is missing. |
| – | That platform never has it: a phone has no menu bar. Writing it changes nothing there, so give the user another way. |
| 🧩 | The platform has none of its own, and you register yours: a map on Android, Windows, Linux and the Web ([how](hosts/README.md#a-control-an-act-and-an-event-of-your-own)). |
| anything else, or empty | Not proved: do not count on it. The element's page says why. |

- An element's ✅ under [Control creation](#control-creation) says that the
  platform shows it, not that every property of it works there.
- Under [Contract members](#contract-members) an element's row counts its
  properties and events by mark. What it shares with other elements is on its
  own page, since one element may honor what another does not.

[The dictionary](controls/README.md#reading-the-tables) lists every mark, and
[Conformance and marks](internals/development.md#conformance-and-marks) says
how a mark is made.

## Control creation

Each element, who realizes it, and a ✅ for each platform whose own test proved
that it shows it.

<!-- creation:begin -->
| Element | Layer | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | --- | :---: | :---: | :---: | :---: | :---: | :---: |
| [Anchor](controls/Anchor.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Application](controls/Application.md) | structure | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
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
| [Layout](controls/Layout.md) | stateUI | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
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
| [ScrollEdge](controls/ScrollEdge.md) | adaptive | ✅ | ✅ | ✅ | ✅ | ✓ | ✅ |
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

`Label`, `Link`, `ForEach`, `GeometryReader`, `CarouselView` and
`PositionDots` are made of other views, so they stand wherever those do and
have no row.

## Native control mapping

The native class or API that stands for each element. `custom` is a view of the
host's own, built on the class named; `structure` is a part with no native
object of its own; `the application's own, registered` is one you register; `—`
is a platform with none. The classes may change; what the element does may not.

| StateUI surface | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | --- | --- | --- | --- | --- | --- |
| `Application` / `Scene` | `NSApplication` / structure | `UIApplication` / structure, a `UIWindowScene` per window | structure / structure | `Application` / structure | `AdwApplication` / structure | `document` / structure |
| `Window` | `NSWindow` | `UIWindow` | `Activity` | `Window` | `AdwApplicationWindow` | fixed `<div>` over the browser window |
| `Page` | custom `NSView` | `UIViewController` | custom `ViewGroup` | custom `Panel` | custom `GtkWidget` in an `AdwToolbarView` | `<section>` |
| `NavigationStack` | custom `NSView` stack; title, back and actions in the window's `NSToolbar` | `UINavigationController` | custom `ViewGroup` stack + `Toolbar` | custom `Panel` stack; title, back and actions in the window's `TitleBar` | `AdwNavigationView` of `AdwNavigationPage`s | `<div>` stack; one History API entry to go back |
| `TabView` | `NSTabView`: tabless under a full-width select-one `NSSegmentedControl` beneath the toolbar - the sidebar view detail's `NSSplitViewItemAccessoryViewController` where the tabbed view stands in a sidebar view's detail, else the title bar's bottom accessory - with top tabs where no window serves it | `UITabBarController` | custom `ViewGroup` + `LinearLayout` tab row | custom `Panel` under a `SelectorBar` | `GtkStack` under an `AdwToggleGroup` | ARIA `tablist` of `<button>` tabs |
| `SidebarView` | `NSSplitViewController` | `UISplitViewController` | custom `ViewGroup`: a drawer where narrow, beside where wide | `SplitView`, the sidebar in its pane: beside the detail from 1008 DIPs, over it where narrower | `AdwOverlaySplitView` | `<aside>` in a CSS grid: beside the detail from 900px wide, a drawer over it where narrower |
| `Sheet` | sheet `NSWindow` | `present(_:animated:)` | `FrameLayout` sheet over the activity | sheets of `ContentDialog`'s look in a `Grid` layer over the window | `AdwDialog` | `<dialog>` with `showModal()` |
| `Anchor` | structure | structure | structure | structure | structure | structure |
| `Overlay` | pass-through `NSView` above the page | pass-through `UIView` above the page | top child of a `FrameLayout` | top layer of a root `Grid` | custom `GtkWidget` in the window's `GtkOverlay` | `<div>` layered over the page |
| `Popover` | `NSPopover` | `UIPopoverPresentationController`, a popover on a phone too | `PopupWindow` | `Flyout` | `GtkPopover` | `<div popover>` |
| `ContextMenu`, `MenuBar`, `Menu`, `MenuItem` | `NSMenu` / `NSMenuItem` | `UIMenu` / `UIAction`; `UIContextMenuInteraction`; `UIMenuBuilder` menu bar | `ContextMenu` / `SubMenu` / `MenuItem`; a menu bar's menus in the `Toolbar` overflow | `MenuFlyout` / `MenuBar` | `GMenu` in a `GtkPopoverMenu`; a menu bar as a `GtkMenuButton` main menu | ARIA `menu` in a `popover`; a menu bar's menus under the bar's More button |
| `MenuToggle` | an `NSMenuItem` whose `state` is on or off | a `UIAction` whose `state` is on or off | a checkable `MenuItem` | `ToggleMenuFlyoutItem` | a `GMenu` item of a stateful action | `role=menuitemcheckbox` with `aria-checked` in an ARIA `menu` |
| `MenuHeading` | an `NSMenuItem.sectionHeader` | the title of its section's inline `UIMenu` | none: the line parting its section | none: the line parting its section | the label of its `GMenu` section | a `role=group` labelled with its words, shown over its section |
| `MenuPicker` | `NSMenuItem`s, the selected one's `state` on | an inline `UIMenu` of `.singleSelection`, its `UIAction`s' `state` | a `MenuItem` group checkable as one, exclusive | `RadioMenuFlyoutItem`s of one `GroupName` | `GMenu` items of one stateful action, each its target | `role=menuitemradio` with `aria-checked` in a `role=group` of an ARIA `menu` |
| `ButtonMenu` | the host's `NSButton` popping its `NSMenu`, a split one's arrow a part of its own; on the bar at the page's foot a split one's arrow is a button beside it | `UIButton.menu`, opened by a tap or held | `PopupMenu` at the button, opened by a click or held | `DropDownButton`, `SplitButton` | `GtkMenuButton`, `AdwSplitButton` | `aria-haspopup` button opening an ARIA `menu`, or held for it |
| `Separator` | an `NSBox` separator | a hairline `UIView` in the separator color | a `View` in the theme's list divider | a line in `DividerStrokeColorDefaultBrush` | a `GtkSeparator` | `<hr>` |
| `MenuSeparator` | a separator `NSMenuItem` | a group break in a `UIMenu` | a group divider in a menu | `MenuFlyoutSeparator` | a section break in a `GMenu` | `role=separator` in an ARIA `menu` |
| `Toolbar` | custom `NSView`: the strip of native controls a page's foot stands, laid out in content | `UIToolbar` of its own | `Toolbar` of its own, as at a page's foot | custom `Panel` holding a row of two `CommandBar`s, as at a page's foot | `GtkActionBar` in a `GtkBox` | `<div>` with the ARIA role `toolbar` |
| `SafeAreaInset` | custom `NSView`, the layout's holder | custom `UIView`, the layout's holder | custom `ViewGroup`, the layout's holder | custom `Panel`, the layout's holder | custom `GtkWidget`, the layout's holder | CSS grid, one shared cell |
| `ScrollEdge` | structure | structure | structure | structure | structure | structure |
| `ToolbarGroup` / `ToolbarButton` | `NSToolbarItem`; `NSMenuToolbarItem` overflow; at the page's foot a strip of native controls | `UIBarButtonItemGroup` / `UIBarButtonItem`; at the page's foot the navigation controller's `UIToolbar` | `Toolbar` `MenuItem`; at the page's foot a `Toolbar` of its own | a `CommandBar`'s `AppBarElementContainer` in the `TitleBar`, a group's on a capsule; `AppBarButton` behind More; at the page's foot a `CommandBar` of its own | `GtkButton` in an `AdwHeaderBar`; at the page's foot in a `GtkActionBar`, `AdwToolbarView`'s bottom bar | `<button>` in an ARIA `toolbar`; at the page's foot a `toolbar` of its own |
| `ToolbarToggle` | an `NSToolbarItem` showing the picture of its state, prominent while on with one picture; a checked `NSMenuItem` in the overflow | a `UIBarButtonItem` with `changesSelectionAsPrimaryAction`, `isSelected` while on | a checkable `Toolbar` `MenuItem`, its state on the bar by its picture | a `ToggleButton` in a `CommandBar`'s `AppBarElementContainer` in the `TitleBar`; `AppBarToggleButton` behind More | `GtkToggleButton` in an `AdwHeaderBar` | `<button aria-pressed>` in an ARIA `toolbar` |
| `ToolbarLabel` | an `NSTextField` label as an `NSToolbarItem`'s view; a disabled `NSMenuItem` in the overflow | a `UIBarButtonItem` holding a label, off its shared background; a disabled `UIAction` in the overflow | a `TextView` as a `Toolbar` `MenuItem`'s action view | a `TextBlock` in a `CommandBar`'s `AppBarElementContainer` | a `GtkLabel` in an `AdwHeaderBar` or a `GtkActionBar` | `<span>` in an ARIA `toolbar` |
| `ToolbarSearchField` | `NSSearchToolbarItem` at the bar's end, which AppKit keeps in sight as the other items go behind its overflow; an `NSSearchField` on the strip at the page's foot | the navigation item's `UISearchController`, on its bar or among a phone's `toolbarItems`; its `UISearchBar` in another `UIToolbar` | the search field as the `Toolbar`'s collapsible action view, behind a magnifier | `AutoSuggestBox` in the `TitleBar`'s content, or between a foot's `CommandBar`s | a search `GtkToggleButton` in the `AdwHeaderBar` revealing a `GtkSearchBar` with its `GtkSearchEntry`; the entry in a `GtkActionBar` at the page's foot | `<input type="search">` at the end of the window's bar, or in the free room of a strip |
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
| `Picker` | `NSPopUpButton`; `.segmented` and `.tabBar`, `NSSegmentedControl`; `.radio`, `NSButton` radio buttons | pop-up `UIButton` menu; `.segmented`, `UISegmentedControl`; `.radio`, a column of `UIButton`s; `.tabBar`, `UITabBar` | `android.widget.Spinner`; `.segmented` and `.radio`, `RadioGroup`; `.tabBar`, custom `LinearLayout` | `ComboBox`; `.segmented` and `.tabBar`, `SelectorBar`; `.radio`, `RadioButtons` | `GtkDropDown`; `.segmented`, linked `GtkToggleButton`s; `.radio`, `GtkCheckButton`s; `.tabBar`, `AdwToggleGroup` | `<select>`; `.segmented` and `.tabBar`, `<button>`s in a `radiogroup`; `.radio`, `<input type=radio>`s |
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

### Where a platform has no control of its own

What stands there instead:

- `NavigationStack`: Android Views has no page-stack control; GTK 4 has one only in libadwaita, which its host requires.
- `TabView`: Android Views has no framework tab bar; Web has no tab element.
- `SidebarView`: Android Views has no framework drawer or split pane, so its host lays out its own; Web has no native pane.
- `Sheet`: Android Views has no modal page presentation, so its host slides a sheet over the activity; WinUI 3 shows one `ContentDialog` at a time, so its host stacks sheets of a dialog's look over the window.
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

## Host acts

What the application asks a platform to do rather than describes: ask the user
a question, open a file, launch an address, share. [Asking the
platform](interface/asking-the-platform.md) and [A handle on a
control](interface/handles.md) show how to call them, and the [clock's
acts](concepts/dates-and-time.md#host-clock-and-time-zones) are called on
`application.clock`. An act's marks are on the page of its element.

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

What every view has: its size and place, gestures, names for assistive
technology. How to write each is on [View](controls/tiers/View.md),
[VisualElement](controls/tiers/VisualElement.md) and
[AutomationElement](controls/tiers/AutomationElement.md); the marks are on each
view's own page, since one view may have what another lacks.

These every view has too, on every platform alike, with no mark: `id`,
`control`, `onCreated`, `onDestroying`, `onChanged`, `samples`, `engine`,
`motionLaw` and `isFocused`.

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
| `layoutFrame` | [View](controls/tiers/View.md) | property |
| `onPinchUpdated` (`pinchUpdated`) | [View](controls/tiers/View.md) | event |
| `onPointerMoved` (`pointerMoved`) | [View](controls/tiers/View.md) | event |
| `onPointerPressed` (`pointerPressed`) | [View](controls/tiers/View.md) | event |
| `onPointerReleased` (`pointerReleased`) | [View](controls/tiers/View.md) | event |
| `presentationFrame` | [View](controls/tiers/View.md) | property |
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

How many members each element has, and how many each platform meets. Each name
leads to the element's page.

<!-- dictionary:begin -->
### Controls

| Control | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Button](controls/Button.md) | 117 | 66 ✅ · 3 ☑️ · 42 ✓ · 4 – | 67 ✅ · 2 ☑️ · 41 ✓ · 6 – | 87 ✅ · 8 ☑️ · 13 ✓ · 6 – | 75 ✅ · 3 ☑️ · 33 ✓ · 6 – | 80 ✅ · 3 ☑️ · 27 ✓ · 7 – | 89 ✅ · 2 ☑️ · 23 ✓ · 3 – |
| [Canvas](controls/Canvas.md) | 84 | 41 ✅ · 3 ☑️ · 39 ✓ · 1 – | 41 ✅ · 3 ☑️ · 38 ✓ · 2 – | 63 ✅ · 5 ☑️ · 11 ✓ · 4 – | 43 ✅ · 3 ☑️ · 31 ✓ · 6 – | 51 ✅ · 3 ☑️ · 23 ✓ · 7 – | 57 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Capsule](controls/Capsule.md) | 91 | 48 ✅ · 3 ☑️ · 39 ✓ · 1 – | 47 ✅ · 4 ☑️ · 38 ✓ · 2 – | 70 ✅ · 6 ☑️ · 11 ✓ · 3 – | 49 ✅ · 3 ☑️ · 32 ✓ · 7 – | 57 ✅ · 4 ☑️ · 23 ✓ · 7 – | 63 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [ColorPicker](controls/ColorPicker.md) | 89 | 45 ✅ · 3 ☑️ · 39 ✓ · 2 – | 42 ✅ · 3 ☑️ · 38 ✓ · 6 – | 89 – | 50 ✅ · 3 ☑️ · 30 ✓ · 6 – | 56 ✅ · 3 ☑️ · 23 ✓ · 7 – | 61 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [DatePicker](controls/DatePicker.md) | 101 | 50 ✅ · 3 ☑️ · 40 ✓ · 8 – | 43 ✅ · 2 ☑️ · 38 ✓ · 14 – | 75 ✅ · 6 ☑️ · 13 ✓ · 5 – | 60 ✅ · 5 ☑️ · 30 ✓ · 6 – | 65 ✅ · 6 ☑️ · 23 ✓ · 7 – | 69 ✅ · 2 ☑️ · 22 ✓ · 7 – |
| [Ellipse](controls/Ellipse.md) | 91 | 48 ✅ · 3 ☑️ · 39 ✓ · 1 – | 47 ✅ · 4 ☑️ · 38 ✓ · 2 – | 70 ✅ · 6 ☑️ · 11 ✓ · 3 – | 49 ✅ · 3 ☑️ · 32 ✓ · 7 – | 57 ✅ · 4 ☑️ · 23 ✓ · 7 – | 63 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Grid](controls/Grid.md) | 96 | 53 ✅ · 2 ☑️ · 39 ✓ · 1 – | 52 ✅ · 3 ☑️ · 38 ✓ · 2 – | 77 ✅ · 5 ☑️ · 11 ✓ · 3 – | 59 ✅ · 3 ☑️ · 30 ✓ · 4 – | 64 ✅ · 2 ☑️ · 23 ✓ · 7 – | 69 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Image](controls/Image.md) | 87 | 43 ✅ · 3 ☑️ · 39 ✓ · 1 – | 44 ✅ · 3 ☑️ · 38 ✓ · 2 – | 66 ✅ · 5 ☑️ · 11 ✓ · 3 – | 46 ✅ · 2 ☑️ · 32 ✓ · 7 – | 53 ✅ · 3 ☑️ · 23 ✓ · 7 – | 59 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [ItemsView](controls/ItemsView.md) | 100 | 50 ✅ · 3 ☑️ · 42 ✓ · 5 – | 49 ✅ · 3 ☑️ · 42 ✓ · 6 – | 78 ✅ · 5 ☑️ · 12 ✓ · 4 – | 58 ✅ · 3 ☑️ · 30 ✓ · 9 – | 64 ✅ · 2 ☑️ · 23 ✓ · 10 – | 69 ✅ · 2 ☑️ · 23 ✓ · 6 – |
| [Layout](controls/Layout.md) | 97 | 51 ✅ · 2 ☑️ · 39 ✓ · 1 – | 52 ✅ · 3 ☑️ · 38 ✓ · 2 – | 75 ✅ · 5 ☑️ · 11 ✓ · 3 – | 58 ✅ · 3 ☑️ · 30 ✓ · 6 – | 61 ✅ · 2 ☑️ · 23 ✓ · 7 – | 70 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Line](controls/Line.md) | 92 | 49 ✅ · 3 ☑️ · 39 ✓ · 1 – | 49 ✅ · 3 ☑️ · 38 ✓ · 2 – | 72 ✅ · 5 ☑️ · 11 ✓ · 3 – | 51 ✅ · 2 ☑️ · 32 ✓ · 7 – | 59 ✅ · 3 ☑️ · 23 ✓ · 7 – | 65 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Map](controls/Map.md) | 91 | 46 ✅ · 3 ☑️ · 40 ✓ · 2 – | 46 ✅ · 3 ☑️ · 39 ✓ · 3 – | 91 🧩 | 91 🧩 | 91 🧩 | 91 🧩 |
| [Path](controls/Path.md) | 94 | 51 ✅ · 3 ☑️ · 39 ✓ · 1 – | 50 ✅ · 4 ☑️ · 38 ✓ · 2 – | 73 ✅ · 6 ☑️ · 11 ✓ · 3 – | 52 ✅ · 3 ☑️ · 32 ✓ · 7 – | 60 ✅ · 4 ☑️ · 23 ✓ · 7 – | 66 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Picker](controls/Picker.md) | 107 | 54 ✅ · 4 ☑️ · 41 ✓ · 3 – · 2 ❌ | 48 ✅ · 6 ☑️ · 44 ✓ · 6 – | 79 ✅ · 6 ☑️ · 11 ✓ · 6 – | 67 ✅ · 4 ☑️ · 30 ✓ · 6 – | 68 ✅ · 3 ☑️ · 23 ✓ · 13 – | 56 ✅ · 4 ☑️ · 21 ✓ · 16 – |
| [Polygon](controls/Polygon.md) | 95 | 52 ✅ · 3 ☑️ · 39 ✓ · 1 – | 51 ✅ · 4 ☑️ · 38 ✓ · 2 – | 74 ✅ · 6 ☑️ · 11 ✓ · 3 – | 53 ✅ · 3 ☑️ · 32 ✓ · 7 – | 61 ✅ · 4 ☑️ · 23 ✓ · 7 – | 67 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [Polyline](controls/Polyline.md) | 95 | 52 ✅ · 3 ☑️ · 39 ✓ · 1 – | 51 ✅ · 4 ☑️ · 38 ✓ · 2 – | 74 ✅ · 6 ☑️ · 11 ✓ · 3 – | 53 ✅ · 3 ☑️ · 32 ✓ · 7 – | 61 ✅ · 4 ☑️ · 23 ✓ · 7 – | 67 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [ProgressBar](controls/ProgressBar.md) | 85 | 40 ✅ · 3 ☑️ · 39 ✓ · 3 – | 41 ✅ · 3 ☑️ · 38 ✓ · 3 – | 65 ✅ · 5 ☑️ · 11 ✓ · 3 – | 46 ✅ · 2 ☑️ · 30 ✓ · 7 – | 51 ✅ · 3 ☑️ · 24 ✓ · 7 – | 58 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Rectangle](controls/Rectangle.md) | 94 | 53 ✅ · 3 ☑️ · 37 ✓ · 1 – | 52 ✅ · 4 ☑️ · 36 ✓ · 2 – | 73 ✅ · 6 ☑️ · 11 ✓ · 3 – | 52 ✅ · 3 ☑️ · 32 ✓ · 7 – | 62 ✅ · 4 ☑️ · 21 ✓ · 7 – | 68 ✅ · 3 ☑️ · 20 ✓ · 3 – |
| [SafeAreaInset](controls/SafeAreaInset.md) | 85 | 41 ✅ · 3 ☑️ · 39 ✓ · 2 – | 41 ✅ · 3 ☑️ · 38 ✓ · 3 – | 65 ✅ · 5 ☑️ · 11 ✓ · 4 – | 43 ✅ · 3 ☑️ · 31 ✓ · 7 – | 51 ✅ · 2 ☑️ · 23 ✓ · 8 – | 57 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [ScrollView](controls/ScrollView.md) | 99 | 47 ✅ · 4 ☑️ · 40 ✓ · 8 – | 51 ✅ · 3 ☑️ · 38 ✓ · 5 – | 74 ✅ · 5 ☑️ · 12 ✓ · 7 – | 57 ✅ · 3 ☑️ · 30 ✓ · 9 – | 64 ✅ · 2 ☑️ · 23 ✓ · 10 – | 66 ✅ · 2 ☑️ · 22 ✓ · 9 – |
| [SearchField](controls/SearchField.md) | 114 | 62 ✅ · 5 ☑️ · 39 ✓ · 6 – | 68 ✅ · 3 ☑️ · 40 ✓ · 3 – | 89 ✅ · 6 ☑️ · 13 ✓ · 4 – | 68 ✅ · 7 ☑️ · 30 ✓ · 9 – | 72 ✅ · 5 ☑️ · 29 ✓ · 8 – | 87 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Separator](controls/Separator.md) | 83 | 39 ✅ · 3 ☑️ · 39 ✓ · 2 – | 39 ✅ · 3 ☑️ · 38 ✓ · 3 – | 63 ✅ · 5 ☑️ · 11 ✓ · 3 – | 42 ✅ · 3 ☑️ · 31 ✓ · 6 – | 50 ✅ · 3 ☑️ · 23 ✓ · 7 – | 56 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Slider](controls/Slider.md) | 93 | 46 ✅ · 3 ☑️ · 39 ✓ · 3 – | 44 ✅ · 3 ☑️ · 40 ✓ · 6 – | 69 ✅ · 5 ☑️ · 11 ✓ · 7 – | 52 ✅ · 3 ☑️ · 30 ✓ · 6 – | 57 ✅ · 3 ☑️ · 24 ✓ · 9 – | 66 ✅ · 1 ☑️ · 22 ✓ · 4 – |
| [Spacer](controls/Spacer.md) | 88 | 46 ✅ · 2 ☑️ · 39 ✓ · 1 – | 45 ✅ · 3 ☑️ · 38 ✓ · 2 – | 69 ✅ · 5 ☑️ · 11 ✓ · 3 – | 49 ✅ · 3 ☑️ · 32 ✓ · 4 – | 56 ✅ · 2 ☑️ · 23 ✓ · 7 – | 61 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Spinner](controls/Spinner.md) | 85 | 39 ✅ · 3 ☑️ · 40 ✓ · 3 – | 41 ✅ · 3 ☑️ · 38 ✓ · 3 – | 65 ✅ · 5 ☑️ · 11 ✓ · 3 – | 43 ✅ · 3 ☑️ · 31 ✓ · 7 – | 52 ✅ · 3 ☑️ · 23 ✓ · 7 – | 58 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [SplitView](controls/SplitView.md) | 97 | 50 ✅ · 2 ☑️ · 39 ✓ · 1 – | 51 ✅ · 3 ☑️ · 38 ✓ · 2 – | 75 ✅ · 5 ☑️ · 11 ✓ · 3 – | 57 ✅ · 3 ☑️ · 31 ✓ · 6 – | 61 ✅ · 2 ☑️ · 23 ✓ · 7 – | 70 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Stack](controls/Stack.md) | 97 | 55 ✅ · 2 ☑️ · 38 ✓ · 1 – | 53 ✅ · 3 ☑️ · 38 ✓ · 2 – | 78 ✅ · 5 ☑️ · 11 ✓ · 3 – | 61 ✅ · 3 ☑️ · 29 ✓ · 4 – | 65 ✅ · 2 ☑️ · 23 ✓ · 7 – | 70 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Stepper](controls/Stepper.md) | 91 | 47 ✅ · 3 ☑️ · 39 ✓ · 2 – | 44 ✅ · 3 ☑️ · 38 ✓ · 6 – | 67 ✅ · 5 ☑️ · 11 ✓ · 7 – | 51 ✅ · 4 ☑️ · 30 ✓ · 6 – | 58 ✅ · 3 ☑️ · 23 ✓ · 7 – | 64 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Surface](controls/Surface.md) | 86 | 44 ✅ · 2 ☑️ · 39 ✓ · 1 – | 43 ✅ · 3 ☑️ · 38 ✓ · 2 – | 67 ✅ · 5 ☑️ · 11 ✓ · 3 – | 47 ✅ · 3 ☑️ · 32 ✓ · 4 – | 54 ✅ · 2 ☑️ · 23 ✓ · 7 – | 59 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [Text](controls/Text.md) | 101 | 56 ✅ · 4 ☑️ · 39 ✓ · 1 – | 58 ✅ · 2 ☑️ · 38 ✓ · 2 – | 81 ✅ · 6 ☑️ · 11 ✓ · 2 – | 61 ✅ · 3 ☑️ · 31 ✓ · 6 – | 67 ✅ · 4 ☑️ · 24 ✓ · 6 – | 74 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TextEditor](controls/TextEditor.md) | 112 | 65 ✅ · 4 ☑️ · 39 ✓ · 3 – | 66 ✅ · 3 ☑️ · 40 ✓ · 3 – | 88 ✅ · 6 ☑️ · 13 ✓ · 3 – | 72 ✅ · 4 ☑️ · 30 ✓ · 6 – | 71 ✅ · 5 ☑️ · 29 ✓ · 7 – | 85 ✅ · 2 ☑️ · 22 ✓ · 3 – |
| [TextField](controls/TextField.md) | 115 | 64 ✅ · 5 ☑️ · 39 ✓ · 4 – | 69 ✅ · 3 ☑️ · 40 ✓ · 3 – | 90 ✅ · 6 ☑️ · 13 ✓ · 4 – | 72 ✅ · 6 ☑️ · 30 ✓ · 6 – | 73 ✅ · 5 ☑️ · 29 ✓ · 8 – | 87 ✅ · 2 ☑️ · 22 ✓ · 4 – |
| [TimePicker](controls/TimePicker.md) | 99 | 48 ✅ · 3 ☑️ · 40 ✓ · 8 – | 44 ✅ · 2 ☑️ · 38 ✓ · 11 – | 74 ✅ · 6 ☑️ · 12 ✓ · 5 – | 55 ✅ · 4 ☑️ · 30 ✓ · 6 – | 64 ✅ · 3 ☑️ · 24 ✓ · 7 – | 67 ✅ · 2 ☑️ · 22 ✓ · 7 – |
| [Toggle](controls/Toggle.md) | 111 | 56 ✅ · 11 ☑️ · 39 ✓ · 4 – | 54 ✅ · 12 ☑️ · 39 ✓ · 6 – | 75 ✅ · 17 ☑️ · 12 ✓ · 5 – | 63 ✅ · 12 ☑️ · 30 ✓ · 6 – | 67 ✅ · 12 ☑️ · 25 ✓ · 7 – | 75 ✅ · 11 ☑️ · 22 ✓ · 3 – |
| [Toolbar](controls/Toolbar.md) | 87 | 39 ✅ · 4 ☑️ · 39 ✓ · 5 – | 41 ✅ · 4 ☑️ · 38 ✓ · 4 – | 62 ✅ · 6 ☑️ · 11 ✓ · 7 – | 44 ✅ · 4 ☑️ · 30 ✓ · 8 – | 51 ✅ · 4 ☑️ · 23 ✓ · 9 – | 59 ✅ · 3 ☑️ · 22 ✓ · 3 – |
| [WebView](controls/WebView.md) | 97 | 52 ✅ · 3 ☑️ · 40 ✓ · 2 – | 52 ✅ · 3 ☑️ · 39 ✓ · 3 – | 74 ✅ · 5 ☑️ · 11 ✓ · 6 – | 56 ✅ · 14 ✓ · 24 – | 64 ✅ · 3 ☑️ · 23 ✓ · 7 – | 64 ✅ · 2 ☑️ · 22 ✓ · 6 – |
| [ZStack](controls/ZStack.md) | 95 | 49 ✅ · 2 ☑️ · 42 ✓ · 1 – | 48 ✅ · 3 ☑️ · 41 ✓ · 2 – | 73 ✅ · 5 ☑️ · 13 ✓ · 4 – | 55 ✅ · 3 ☑️ · 33 ✓ · 4 – | 60 ✅ · 2 ☑️ · 26 ✓ · 7 – | 65 ✅ · 2 ☑️ · 25 ✓ · 3 – |
| ✅ |  | 1837 | 1824 | 2569 | 1969 | 2187 | 2406 |
| ✓ |  | 1457 | 1431 | 401 | 1095 | 857 | 794 |
| – |  | 96 | 137 | 230 | 246 | 270 | 145 |
| **Met** | 3541 | **3390** | **3392** | **3200** | **3310** | **3314** | **3345** |
| 🧩 |  | 0 | 0 | 91 | 91 | 91 | 91 |
| ❌ |  | 2 | 0 | 0 | 0 | 0 | 0 |

### Application structure

| Part | Members | AppKit | UIKit | Android Views | WinUI 3 | GTK 4 | Web |
| --- | ---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [Anchor](controls/Anchor.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Application](controls/Application.md) | 24 | 11 ✅ · 12 ✓ · 1 – | 13 ✅ · 11 ✓ | 10 ✅ · 1 ☑️ · 12 ✓ · 1 – | 19 ✅ · 4 ✓ · 1 – | 15 ✅ · 7 ✓ · 1 – | 16 ✅ · 1 ☑️ · 6 ✓ · 1 – |
| [ButtonMenu](controls/ButtonMenu.md) | 0 | ✅ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ContextMenu](controls/ContextMenu.md) | 0 | ◐ | ◐ | ✅ | ✅ | ✅ | ✅ |
| [ControlContent](controls/ControlContent.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MapMarker](controls/MapMarker.md) | 6 | 6 ✅ | 4 ✅ · 2 ✓ | 6 🧩 | 6 🧩 | 6 🧩 | 6 🧩 |
| [Menu](controls/Menu.md) | 3 | 3 ✅ | 2 ✅ · 1 ☑️ | 2 ✅ · 1 – | 3 ✅ | 2 ✅ · 1 – | 3 ✅ |
| [MenuBar](controls/MenuBar.md) | 1 | 1 ✓ | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [MenuHeading](controls/MenuHeading.md) | 1 | 1 ✅ | 1 ☑️ | 1 – | 1 – | 1 ✅ | 1 ✅ |
| [MenuItem](controls/MenuItem.md) | 7 | 6 ✅ · 1 ☑️ | 6 ✅ · 1 ☑️ | 5 ✅ · 2 – | 7 ✅ | 4 ✅ · 3 – | 7 ✅ |
| [MenuPicker](controls/MenuPicker.md) | 7 | 6 ✅ · 1 – | 6 ✅ · 1 – | 5 ✅ · 2 – | 6 ✅ · 1 – | 5 ✅ · 2 – | 7 ✅ |
| [MenuSeparator](controls/MenuSeparator.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [MenuToggle](controls/MenuToggle.md) | 8 | 7 ✅ · 1 ☑️ | 7 ✅ · 1 ☑️ | 5 ✅ · 3 – | 8 ✅ | 5 ✅ · 3 – | 8 ✅ |
| [NavigationStack](controls/NavigationStack.md) | 11 | 4 ✅ · 2 ☑️ · 2 ✓ · 2 – | 8 ✅ · 1 ✓ · 2 – | 6 ✅ · 2 ☑️ · 1 ✓ · 2 – | 6 ✅ · 1 ☑️ · 2 ✓ · 2 – | 5 ✅ · 1 ☑️ · 1 ✓ · 3 – | 9 ✅ · 1 ☑️ · 1 ✓ |
| [Overlay](controls/Overlay.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [Page](controls/Page.md) | 15 | 11 ✅ · 1 ✓ | 14 ✅ · 1 ✓ | 13 ✅ · 1 ✓ · 1 – | 13 ✅ · 1 ✓ · 1 – | 13 ✅ · 1 ✓ · 1 – | 13 ✅ · 1 ✓ |
| [Popover](controls/Popover.md) | 2 | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 1 ✅ · 1 ✓ | 2 ✅ |
| [Scene](controls/Scene.md) | 4 | 4 ✅ | 3 ✅ | 3 ✅ | 4 ✅ | 4 ✅ | 3 ✅ · 1 – |
| [ScrollEdge](controls/ScrollEdge.md) | 2 | 1 ✅ · 1 ☑️ | 2 ✅ | 2 ✅ | 2 ✅ | 1 ☑️ · 1 ✓ | 2 ✅ |
| [Sheet](controls/Sheet.md) | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [SidebarView](controls/SidebarView.md) | 14 | 8 ✅ · 2 ☑️ · 1 ✓ · 3 – | 9 ✅ · 3 ✓ · 2 – | 4 ✅ · 4 ☑️ · 4 ✓ · 2 – | 7 ✅ · 3 ☑️ · 2 ✓ · 2 – | 6 ✅ · 3 ☑️ · 1 ✓ · 3 – | 10 ✅ · 3 ☑️ · 1 ✓ |
| [SplitDivider](controls/SplitDivider.md) | 7 | 6 ✅ · 1 ✓ | 4 ✅ · 3 ✓ | 5 ✅ · 2 ✓ | 6 ✅ · 1 ✓ | 5 ✅ · 2 ✓ | 7 ✅ |
| [TabView](controls/TabView.md) | 13 | 6 ✅ · 2 ☑️ · 2 ✓ · 2 – | 10 ✅ · 1 ✓ · 2 – | 8 ✅ · 2 ☑️ · 1 ✓ · 2 – | 9 ✅ · 1 ☑️ · 1 ✓ · 2 – | 7 ✅ · 1 ☑️ · 1 ✓ · 3 – | 11 ✅ · 1 ☑️ · 1 ✓ |
| [TextSpan](controls/TextSpan.md) | 12 | 11 ✅ · 1 – | 12 ✅ | 11 ✅ · 1 – | 11 ✅ · 1 – | 12 ✅ | 12 ✅ |
| [TextSpans](controls/TextSpans.md) | 0 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| [ToolbarButton](controls/ToolbarButton.md) | 27 | 5 ✅ · 1 ☑️ · 2 ✓ · 17 – | 6 ✅ · 1 ☑️ · 1 ✓ · 18 – | 6 ✅ · 2 ☑️ · 19 – | 8 ✅ · 2 ✓ · 17 – | 8 ✅ · 1 ✓ · 18 – | 27 ✅ |
| [ToolbarGroup](controls/ToolbarGroup.md) | 16 | 6 ✅ · 10 – | 6 ✅ · 10 – | 5 ✅ · 1 ☑️ · 10 – | 7 ✅ · 9 – | 7 ✅ · 9 – | 15 ✅ · 1 – |
| [ToolbarLabel](controls/ToolbarLabel.md) | 16 | 2 ✅ · 13 – | 3 ✅ · 13 – | 2 ✅ · 14 – | 3 ✅ · 13 – | 2 ✅ · 14 – | 16 ✅ |
| [ToolbarSearchField](controls/ToolbarSearchField.md) | 7 | 6 ✅ · 1 – | 7 ✅ | 7 ✅ | 5 ✅ · 1 ✓ · 1 – | 5 ✅ · 2 – | 7 ✅ |
| [ToolbarSpacer](controls/ToolbarSpacer.md) | 1 | 1 ☑️ | 1 ☑️ | 1 – | 1 – | 1 – | 1 ☑️ |
| [ToolbarToggle](controls/ToolbarToggle.md) | 26 | 7 ✅ · 1 ☑️ · 17 – | 8 ✅ · 1 ☑️ · 17 – | 6 ✅ · 2 ☑️ · 18 – | 7 ✅ · 2 ✓ · 17 – | 8 ✅ · 18 – | 26 ✅ |
| [Window](controls/Window.md) | 24 | 15 ✅ · 2 ☑️ · 5 ✓ · 1 – | 4 ✅ · 1 ☑️ · 4 ✓ · 9 – | 3 ✅ · 2 ☑️ · 5 ✓ · 12 – | 17 ✅ · 1 ☑️ · 5 ✓ · 1 – | 9 ✅ · 3 ☑️ · 4 ✓ · 8 – | 4 ✅ · 1 ☑️ · 4 ✓ · 15 – |
| ✅ |  | 135 | 137 | 112 | 152 | 127 | 209 |
| ✓ |  | 28 | 29 | 27 | 22 | 20 | 14 |
| – |  | 69 | 74 | 92 | 70 | 90 | 18 |
| **Met** | 256 | **232** | **240** | **231** | **244** | **237** | **241** |
| 🧩 |  | 0 | 0 | 6 | 6 | 6 | 6 |
| ❌ |  | 0 | 0 | 0 | 0 | 0 | 0 |
<!-- dictionary:end -->

## Contract members

What each tier and element declares: a property by its modifier's name, an
event by the `on…` modifier that hears it, its own name beside it. "Count" is
how many the row names. A tier is what many elements share; its marks are on
each element's page. Acts are under [Host acts](#host-acts).

<!-- members:begin -->
### Tiers

| Tier | Members | Count |
| --- | --- | --- |
| [AutomationElement](controls/tiers/AutomationElement.md) | `accessibilityIdentifier` | 1 |
| [VisualElement](controls/tiers/VisualElement.md) | `accessibilityActionPerformed`, `accessibilityActions`, `onAccessibilityAdjusted` (`accessibilityAdjusted`), `accessibilityHeading`, `accessibilityHint`, `accessibilityLabel`, `accessibilityPresence`, `accessibilityRole`, `accessibilityValue`, `height`, `ignoresInput`, `isVisible`, `layoutDirection`, `maximumHeight`, `maximumWidth`, `minimumHeight`, `minimumWidth`, `opacity`, `pivotX`, `pivotY`, `rotation`, `rotationX`, `rotationY`, `scale`, `scaleX`, `scaleY`, `tooltip`, `translationX`, `translationY`, `width`, `zIndex` | 31 |
| [View](controls/tiers/View.md) | `allowsDrop`, `area`, `onDragEntered` (`dragEntered`), `onDragExited` (`dragExited`), `onDragStarting` (`dragStarting`), `dragText`, `onDropped` (`textDropped`), `droppedFileTypes`, `onDragEnded` (`dragEnded`), `onDismissed` (`dismissed`), `onDropped` (`filesDropped`), `heldChanged`, `gridColumn`, `gridColumnSpan`, `gridRow`, `gridRowSpan`, `onLongPressed` (`longPressed`), `longPressDuration`, `horizontalAlignment`, `interaction`, `isDraggable`, `localDragScope`, `margin`, `panTouchCount`, `onPanUpdated` (`panUpdated`), `layoutBody`, `layoutFrame`, `onPinchUpdated` (`pinchUpdated`), `onPointerMoved` (`pointerMoved`), `onPointerPressed` (`pointerPressed`), `onPointerReleased` (`pointerReleased`), `presentationFrame`, `onRotationUpdated` (`rotationUpdated`), `swipeDirections`, `swipeThreshold`, `onSwiped` (`swiped`), `splitLength`, `takesOneTapPerRun`, `tapCount`, `onTapped` (`tapped`), `transition`, `transitionID`, `transitionScope`, `verticalAlignment` | 44 |
| [LayoutElement](controls/tiers/LayoutElement.md) | `clipsContent`, `letsInputThrough`, `layoutBodies`, `onFocusWithinChanged` (`focusWithinChanged`) | 4 |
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
| [ChoiceElement](controls/tiers/ChoiceElement.md) | `icons`, `options`, `optionsVersion`, `selectedIndex`, `onSelectionChanged` (`selectedIndexChanged`) | 5 |
| [TextColorElement](controls/tiers/TextColorElement.md) | `textColor` | 1 |
| [FontElement](controls/tiers/FontElement.md) | `fontAttributes`, `fontWeight`, `textRole`, `isFontAutoScalingEnabled`, `fontFamily`, `fontSize` | 6 |
| [TextAlignmentElement](controls/tiers/TextAlignmentElement.md) | `horizontalTextAlignment` | 1 |
| [LineHeightElement](controls/tiers/LineHeightElement.md) | `lineHeight` | 1 |
| [LetterSpacingElement](controls/tiers/LetterSpacingElement.md) | `letterSpacing` | 1 |
| [TextDecorationsElement](controls/tiers/TextDecorationsElement.md) | `textDecorations` | 1 |
| [PaddingElement](controls/tiers/PaddingElement.md) | `padding` | 1 |
| [BorderElement](controls/tiers/BorderElement.md) | `shape`, `stroke`, `lineWidth` | 3 |
| [SafeAreaElement](controls/tiers/SafeAreaElement.md) | `ignoresSafeArea` | 1 |
| [DividedElement](controls/tiers/DividedElement.md) | `dividerThickness`, `dividerStyle` | 2 |
| [ContentModeElement](controls/tiers/ContentModeElement.md) | `contentMode` | 1 |
| [TintElement](controls/tiers/TintElement.md) | `tint` | 1 |
| [LanguageElement](controls/tiers/LanguageElement.md) | `language` | 1 |
| [KeyboardElement](controls/tiers/KeyboardElement.md) | `onKeyPressed` (`keyPressed`), `keysTaken` | 2 |
| [FocusElement](controls/tiers/FocusElement.md) | `isFocusedChanged` | 1 |
| [RefreshElement](controls/tiers/RefreshElement.md) | `isRefreshEnabled`, `isRefreshing`, `onRefreshRequested` (`refreshRequested`) | 3 |
| [BarElement](controls/tiers/BarElement.md) | `barBackground`, `barForegroundColor`, `barButtonStyle`, `barGroupSpacing` | 4 |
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
| [Button](controls/Button.md) | `role`, `kind`, `address` | 3 | 2 ✅ · 1 ✓ | 2 ✅ · 1 ✓ | 2 ☑️ · 1 ✓ | 2 ✅ · 1 ✓ | 2 ✅ · 1 ✓ | 2 ✅ · 1 ✓ |
| [Canvas](controls/Canvas.md) | `drawing` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [ColorPicker](controls/ColorPicker.md) | `choosesOpacity`, `color`, `onColorChanged` (`colorChanged`) | 3 | 3 ✅ | 3 ✅ | 3 – | 3 ✅ | 3 ✅ | 2 ✅ · 1 – |
| [DatePicker](controls/DatePicker.md) | `date`, `onDateChanged` (`dateChanged`), `format`, `maximum`, `minimum` | 5 | 3 ✅ · 1 ✓ · 1 – | 4 ✅ | 3 ✅ · 2 ✓ | 4 ✅ · 1 ☑️ | 2 ✅ · 3 ☑️ | 4 ✅ |
| [Grid](controls/Grid.md) | `columnSpacing`, `columns`, `rowSpacing`, `rows` | 4 | 4 ✅ | 4 ✅ | 4 ✅ | 4 ✅ | 4 ✅ | 4 ✅ |
| [Image](controls/Image.md) | `isAnimating`, `source` | 2 | 1 ✅ | 2 ✅ | 1 ✅ | 2 ✅ | 1 ✅ | 1 ✅ |
| [ItemsView](controls/ItemsView.md) | `items`, `itemsLayout`, `selectionMode`, `selectedItems`, `selectedItemsChanged`, `itemActivated`, `endReachedWithin`, `endReached`, `itemsReachChanged` | 9 | 6 ✅ · 3 ✓ | 5 ✅ · 4 ✓ | 9 ✅ | 9 ✅ | 9 ✅ | 8 ✅ · 1 ✓ |
| [Layout](controls/Layout.md) | `itemDismissed`, `itemDragUpdated`, `layout`, `mirrorsRightToLeft`, `parameters`, `settled` | 6 | 6 ✅ | 6 ✅ | 6 ✅ | 6 ✅ | 6 ✅ | 6 ✅ |
| [Line](controls/Line.md) | `from`, `to` | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [Map](controls/Map.md) | `isScrollEnabled`, `showsTraffic`, `isZoomEnabled`, `onLocationClicked` (`locationClicked`), `region`, `showsUserLocation`, `imagery` | 7 | 6 ✅ · 1 ✓ | 6 ✅ · 1 ✓ | 7 🧩 | 7 🧩 | 7 🧩 | 7 🧩 |
| [MapMarker](controls/MapMarker.md) | `onDetailsClicked` (`detailsClicked`), `location`, `meaning`, `onSelected` (`selected`), `subtitle` | 5 | 5 ✅ | 3 ✅ · 2 ✓ | 5 🧩 | 5 🧩 | 5 🧩 | 5 🧩 |
| [MenuBar](controls/MenuBar.md) | `order` | 1 | 1 ✓ | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [NavigationStack](controls/NavigationStack.md) | `popped` | 1 | 1 ✓ | 1 ✅ | 1 ✅ | 1 ✓ | 1 ✅ | 1 ✅ |
| [Page](controls/Page.md) | `onAppearing` (`appearing`), `backButtonTitle`, `onDisappearing` (`disappearing`), `showsBackButton`, `showsCloseButton`, `showsNavigationBar`, `showsTitle`, `titlePosition`, `onNavigatedFrom` (`navigatedFrom`), `onNavigatedTo` (`navigatedTo`) | 10 | 8 ✅ | 10 ✅ | 9 ✅ · 1 – | 9 ✅ · 1 – | 9 ✅ · 1 – | 9 ✅ |
| [Path](controls/Path.md) | `data` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [Picker](controls/Picker.md) | `iconSides`, `kind` | 2 | 1 ☑️ · 1 ❌ | 2 ☑️ | 1 ✅ · 1 ☑️ | 1 ✅ · 1 ☑️ | 2 ✅ | 1 ✅ · 1 ☑️ |
| [ProgressBar](controls/ProgressBar.md) | `progress` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [Rectangle](controls/Rectangle.md) | `cornerRadius` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✅ |
| [SafeAreaInset](controls/SafeAreaInset.md) | `edge`, `spacing` | 2 | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ | 2 ✅ |
| [Scene](controls/Scene.md) | `windowClosed` | 1 | 1 ✅ |  |  | 1 ✅ | 1 ✅ | 1 – |
| [ScrollEdge](controls/ScrollEdge.md) | `edges`, `treatment` | 2 | 1 ✅ · 1 ☑️ | 2 ✅ | 2 ✅ | 2 ✅ | 1 ☑️ · 1 ✓ | 2 ✅ |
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
| [ToolbarSearchField](controls/ToolbarSearchField.md) | `collapses` | 1 | 1 ✅ | 1 ✅ | 1 ✅ | 1 ✓ | 1 ✅ | 1 ✅ |
| [ToolbarSpacer](controls/ToolbarSpacer.md) | `width` | 1 | 1 ☑️ | 1 ☑️ | 1 – | 1 – | 1 – | 1 ☑️ |
| [WebView](controls/WebView.md) | `canGoBackChanged`, `canGoForwardChanged`, `onNavigated` (`navigated`), `onNavigating` (`navigating`), `onProcessTerminated` (`processTerminated`), `source`, `userAgent` | 7 | 6 ✅ · 1 ✓ | 6 ✅ · 1 ✓ | 7 ✅ | 7 ✅ | 7 ✅ | 5 ✅ |
| [Window](controls/Window.md) | `closeRequested`, `created`, `destroying`, `floatsOnTop`, `height`, `hidesWhenInactive`, `isMaximizable`, `isMinimizable`, `keyboardVisibilityChanged`, `maximumHeight`, `maximumWidth`, `minimumHeight`, `minimumWidth`, `title`, `width`, `windowKind`, `windowValue`, `x`, `y` | 19 | 15 ✅ · 2 ✓ · 1 – | 3 ✅ · 1 ✓ · 9 – | 3 ✅ · 2 ✓ · 12 – | 16 ✅ · 2 ✓ · 1 – | 9 ✅ · 2 ✓ · 8 – | 3 ✅ · 1 ✓ · 15 – |
| [ZStack](controls/ZStack.md) | `localDropScope`, `localDropUpdated`, `localDropRefused` | 3 | 3 ✓ | 3 ✓ | 2 ✓ · 1 – | 3 ✓ | 3 ✓ | 3 ✓ |
<!-- members:end -->

## Complete host vocabulary

Every name a contract declares, so that a change shows as a line added or
gone.

<!-- vocabulary:begin -->
### Controls and structural nodes

`Anchor`, `Application`, `Button`, `ButtonMenu`, `Canvas`, `Capsule`,
`ColorPicker`, `ContextMenu`, `ControlContent`, `DatePicker`, `Ellipse`, `Grid`,
`Image`, `ItemsView`, `Layout`, `Line`, `Map`, `MapMarker`, `Menu`, `MenuBar`,
`MenuHeading`, `MenuItem`, `MenuPicker`, `MenuSeparator`, `MenuToggle`,
`NavigationStack`, `Overlay`, `Page`, `Path`, `Picker`, `Polygon`, `Polyline`,
`Popover`, `ProgressBar`, `Rectangle`, `SafeAreaInset`, `Scene`, `ScrollEdge`,
`ScrollView`, `SearchField`, `Separator`, `Sheet`, `SidebarView`, `Slider`,
`Spacer`, `Spinner`, `SplitDivider`, `SplitView`, `Stack`, `Stepper`, `Surface`,
`TabView`, `Text`, `TextEditor`, `TextField`, `TextSpan`, `TextSpans`,
`TimePicker`, `Toggle`, `Toolbar`, `ToolbarButton`, `ToolbarGroup`,
`ToolbarLabel`, `ToolbarSearchField`, `ToolbarSpacer`, `ToolbarToggle`,
`WebView`, `Window`, `ZStack`.

### Properties

`accessibilityActions`, `accessibilityHeading`, `accessibilityHint`,
`accessibilityIdentifier`, `accessibilityLabel`, `accessibilityPresence`,
`accessibilityRole`, `accessibilityValue`, `address`, `adjustments`, `after`,
`allowsDrop`, `area`, `backButtonTitle`, `background`, `barBackground`,
`barButtonStyle`, `barEdge`, `barForegroundColor`, `barGroupSpacing`,
`choosesOpacity`, `clipsContent`, `collapses`, `color`, `columns`,
`columnSpacing`, `contentMode`, `cornerRadius`, `dash`, `dashPhase`, `data`,
`date`, `dividerStyle`, `dividerThickness`, `dragText`, `drawing`,
`droppedFileTypes`, `edge`, `edges`, `endReachedWithin`, `fill`, `fillRule`,
`floatsOnTop`, `fontAttributes`, `fontFamily`, `fontSize`, `fontWeight`,
`format`, `from`, `geometryTransform`, `gridColumn`, `gridColumnSpan`,
`gridRow`, `gridRowSpan`, `growsWithText`, `height`, `hidesWhenInactive`,
`hidesWithSidebar`, `horizontalAlignment`, `horizontalScrollIndicator`,
`horizontalTextAlignment`, `icon`, `icons`, `iconSide`, `iconSides`, `iconSize`,
`iconSpacing`, `ignoresInput`, `ignoresSafeArea`, `imagery`, `inputPurpose`,
`isAnimating`, `isDraggable`, `isEnabled`, `isFontAutoScalingEnabled`,
`isMaximizable`, `isMinimizable`, `isOn`, `isOpen`, `isPassword`, `isPresented`,
`isReadOnly`, `isRefreshEnabled`, `isRefreshing`, `isScrollEnabled`,
`isSelectable`, `isSpellCheckEnabled`, `isTextPredictionEnabled`, `isVisible`,
`isZoomEnabled`, `items`, `itemsLayout`, `keyboardShortcut`, `keysTaken`,
`kind`, `language`, `layoutBodies`, `layoutBody`, `layoutDirection`,
`layoutFrame`, `letsInputThrough`, `letterSpacing`, `lineAlignment`,
`lineBreak`, `lineCap`, `lineHeight`, `lineJoin`, `lineSpacing`, `lineWidth`,
`localDragScope`, `localDropRefused`, `localDropScope`, `location`,
`longPressDuration`, `margin`, `maximum`, `maximumHeight`, `maximumLength`,
`maximumLines`, `maximumWidth`, `meaning`, `menuOpening`, `minimum`,
`minimumHeight`, `minimumWidth`, `mirrorsRightToLeft`, `miterLimit`, `offIcon`,
`opacity`, `options`, `optionsVersion`, `order`, `orientation`, `orientations`,
`padding`, `pane`, `panTouchCount`, `parameters`, `pivotX`, `pivotY`,
`placeholder`, `placeholderColor`, `points`, `position`, `preferredHeight`,
`preferredWidth`, `presentationFrame`, `progress`, `region`, `role`, `rotation`,
`rotationX`, `rotationY`, `rows`, `rowSpacing`, `scale`, `scaleX`, `scaleY`,
`scrollOffset`, `selectedIndex`, `selectedItems`, `selectedTab`, `selection`,
`selectionMode`, `shape`, `shows`, `showsBackButton`, `showsClearButton`,
`showsCloseButton`, `showsContent`, `showsMenuArrow`, `showsNavigationBar`,
`showsSidebar`, `showsSidebarToggle`, `showsTitle`, `showsTraffic`,
`showsUserLocation`, `sidebarBackground`, `sidebarOverlayBackground`,
`sidebarOverlays`, `source`, `spacing`, `splitLength`, `standsAlone`, `step`,
`stroke`, `style`, `submitLabel`, `subtitle`, `swipeDirections`,
`swipeThreshold`, `takesOneTapPerRun`, `tapCount`, `text`, `textCase`,
`textColor`, `textDecorations`, `textRole`, `time`, `tint`, `title`,
`titlePosition`, `to`, `tooltip`, `transition`, `transitionID`,
`transitionScope`, `translationX`, `translationY`, `treatment`, `userAgent`,
`value`, `verticalAlignment`, `verticalScrollIndicator`,
`verticalTextAlignment`, `width`, `windowKind`, `windowValue`, `wraps`, `x`,
`y`, `zIndex`.

### Events

`accessibilityActionPerformed`, `accessibilityAdjusted`, `activated`,
`appearing`, `canGoBackChanged`, `canGoForwardChanged`, `clicked`, `closed`,
`closeRequested`, `colorChanged`, `contextChanged`, `created`, `dateChanged`,
`deactivated`, `destroying`, `detailsClicked`, `disappearing`, `dismissed`,
`dragEnded`, `dragEntered`, `dragExited`, `dragStarting`, `endReached`,
`filesDropped`, `focusWithinChanged`, `heldChanged`, `isFocusedChanged`,
`isPresentedChanged`, `itemActivated`, `itemDismissed`, `itemDragUpdated`,
`itemsReachChanged`, `keyboardVisibilityChanged`, `keyPressed`, `linkOpened`,
`localDropUpdated`, `locationClicked`, `longPressed`, `navigated`,
`navigatedFrom`, `navigatedTo`, `navigating`, `opened`, `panUpdated`,
`pinchUpdated`, `pointerEntered`, `pointerExited`, `pointerMoved`,
`pointerPressed`, `pointerReleased`, `popped`, `pressed`, `processTerminated`,
`refreshRequested`, `released`, `resized`, `rotationUpdated`, `scrollStopped`,
`selected`, `selectedIndexChanged`, `selectedItemsChanged`,
`selectedTabChanged`, `selectionChanged`, `settled`, `showsSidebarChanged`,
`stopped`, `submitted`, `swiped`, `tabShownInstead`, `tapped`, `textChanged`,
`textDropped`, `timeChanged`, `toggled`, `valueChanged`, `windowClosed`,
`windowCloseRequested`.

### Acts

`alert`, `announce`, `cancelCall`, `chooseAction`, `confirm`, `currentTime`,
`evaluateJavaScript`, `focus`, `goBack`, `goForward`, `handlerFailed`,
`hideOnScreenKeyboard`, `launchAddress`, `launchFile`, `moveToRegion`,
`openFiles`, `persistSceneValue`, `persistValue`, `presentationSample`,
`prompt`, `readClipboard`, `readFile`, `reload`, `replaceFile`, `saveFile`,
`scrollTo`, `sendRequest`, `share`, `unfocus`, `useAccentColor`, `useTheme`,
`utcOffset`, `writeClipboard`.
<!-- vocabulary:end -->
