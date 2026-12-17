# Conformance on WinUI

How the conformance suite drives WinUI: `WinUIDriver` in the library target
`StateUIWinUIDriver` of the host's `Testing` package, one test for each family
of cases, or each part of the largest, in `WinUIConformanceTests`.

## What the driver does

A user's act goes through UI Automation where WinUI offers a pattern for it -
Invoke for a button, a menu's item and a search box's query, Toggle,
ExpandCollapse for a picker's list, a
range's value. A picker's selection, a tab, a day, a time and a stepper's words
are written straight into the control's own selection or value, outside a
program's write. Any other act goes through the relay's callback that WinUI's
own input takes into the host: a button held, a view's taps, pans, pinches and
pointer - a canvas's among them - the window's phase, the chrome's way back and its
toggle. WinUI raises a text box's KeyDown only from the keyboard, so Enter in
a field is walked on HelloWorld's field instead.

## Typing

UI Automation's value on a text box, asked in the process that holds WinUI,
ends that process a moment later, so the driver never types through it. It
types as the user does: all the words selected and the new ones put in their
place (`SelectedText`), outside a program's write - WinUI reports it through
the same `TextChanging` as the keyboard's, and the box's undo takes it back as
a step. A box WinUI holds read only takes none, as its keyboard takes none. The real paths - the keyboard, and UI
Automation from another process - are walked on the Gallery.

## A question

A dialog takes a press only once WinUI has shown it whole, and the next
question stands only once the last has closed; the driver presses the
button of the caption asked until the press lands.

## A list's scroll

WinUI's compositor moves an ItemsView's view a moment after it is asked, so
the driver's scroll of a list is done once the view stands where it was
asked, as far as the list reaches. A list asked to move before its first
frames are composed stays where it is.

## A color at a point

A bitmap WinUI renders of an element that is no panel - a shape, a picture -
holds what the element draws from the first thing drawn, not its room from
its corner, and a picture's own control stands where its picture is fitted.
The driver renders the layout placing the element, a panel it renders whole,
and reads the element's point there, from where StateUI placed the element.
A large panel's bitmap comes smaller than the screen shows it, so a point is
read by the bitmap's own scale.

## A process a test

A window whose content extends into its title bar - every window the host
shows - leaves some forty of the process's GDI objects behind when it closes,
some eighty on GitHub's Windows runner, and a process holds ten thousand: a
few hundred windows end it. A family of cases shows a window a case, so the
families run each in a process of its own (`stateui repo test --suite host:winui
--filter WinUIConformanceTests`),
the largest - a view's, a visual element's, a shape's - in parts, one test
each. Each test holds its process below six thousand GDI objects on the
runner as on a desk, and a family past that is run in more parts. The run
takes some fifteen minutes, so it is asked for. The host's own tests run a
process a test as well: together they show some three hundred windows, and
in one process they would stand at the quota's edge, ending it now and then
in their last suite.

## What the driver reads

A member's value is read from the control WinUI holds, never from what the
host last wrote: through the relay's general reader, `stateui_winui_read`, by
the native property's name - a font, a color, a padding, a border, a field's
placeholder and bound, a path's paint, a layout's box, a range, a date, a scroll
bar, the chrome's title, way back and actions, a row's tabs - and the relay's
readers of words, toggles, values, choices and dates. What WinUI keeps
nowhere - a shape's aspect and transform, folded into its figure; an editor's
growing, which is StateUI's measuring - the driver says WinUI holds none of it
(`platformHasNone`), with why, so the case does not apply, and a case of the
effect proves the member.

A running ring's automation peer says it is busy before the name its element
holds, so the driver reads a spinner's label from the element.

What was said to the screen reader is the host's record of what it handed
UI Automation to announce, and what was launched the host's record of what it
would hand Windows: a test runs with no screen reader to hear the one and holds
back the other, so the driver names both (`byHost`), and a case proving a
member through them proves the host's own - ✓.
