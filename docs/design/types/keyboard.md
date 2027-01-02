# The keyboard

A keyboard shortcut is a key pressed with the keys held with it, written on
the control it acts as: `Button("Save") { save() }.keyboardShortcut("s")`. It presses a
button and chooses a bar's item or an entry of a menu bar or of a button's
menu while its window is in front; on a context menu's entry the platform
only shows it beside the words.

## A key

`Key` is a character's key, written as the character - `"s"`, a literal of
one character, so `"save"` does not compile - or one of a closed set of keys
writing none: Return, Escape, Delete, the four arrows, F1 to F12, Tab, Space,
Home, End, Page Up and Page Down, numbered by StateUI. A letter is its key
whatever its case: Shift is a modifier, so `"S"` is the key `"s"`, and a
shortcut holding Shift says so in its modifiers. A space and a tab are one
key each however they are written: `Key(" ")` is `.space`, as `Key("\t")` is
`.tab`, so a key's identity never depends on its spelling. Each host reads
Tab held with Shift as Tab: AppKit sends it as a back tab, GDK as
`ISO_Left_Tab`.

## Modifiers

`KeyModifiers` holds the platform's own key, `.primary` - Command on Apple's
platforms, Control elsewhere - Shift and `.alt`, Option on Apple's platforms.
`.primary` alone is what a shortcut holds unless it says otherwise, so the
same `keyboardShortcut("s")` is ⌘S on the Mac and Ctrl+S on Windows and Linux.
A shortcut crosses as its key - a character as text, another key by its
number - and its modifiers' bits.

## A key typed

A shortcut needs no modifier: `keyboardShortcut("1", modifiers: [])` presses
its button on the key alone. Such a key is also what a field takes, so a
character key, Space, Delete or Return held with neither the platform's own key nor
Alt - alone, or with Shift - gives way to typing (`KeyboardShortcuts.givesWay`,
the field's `Typing`): while a field the user types into holds the keyboard,
the key edits the text or Return ends what was typed, and the
shortcut does not act.
Another key writing no character - Escape, the arrows, F5 - and a shortcut
held with the platform's own key or Alt act whatever holds the keyboard.
Android, GTK and WinUI hand a key to the view holding the keyboard first;
AppKit offers it to the window's key equivalents first, UIKit to its key
commands and the page to its listener - so each host asks whether a field is
being typed into before a shortcut giving way acts.

While an input method composes words in the field (`Typing.composing`) every
key held with neither the platform's own key nor Alt is the method's - Escape
throws the words away, the arrows go through its candidates, Return commits
them: the field's own key handler (`KeyPresses`) hears none of them and no
shortcut acts on them, the window's key road giving them back to the toolkit.
AppKit tells it by the field editor's marked text, UIKit by the field's, GTK
by the words its input method tells a text or a text view are under
composition (`preedit-changed`), and the page by the key's `isComposing`, or
the key number 229 Safari sends; Android and WinUI tell typing alone.

## A button's role

A button's role gives it a key where it states none
(`KeyboardShortcuts.pressing`): Return for its window's main action, Escape
for the way out, none for a destructive action. The role's key is then the
button's shortcut everywhere a shortcut is - stated twice when two buttons in
sight share it, giving way to typing as any Return does - so every host
presses it through the shortcut it already holds. A control holding the
keyboard takes the key first where its toolkit gives it one: a focused button
on Android, GTK, WinUI and the page presses itself on Return, as their
keyboard's own way through a window does. A list holding the keyboard takes
Return the same way ([a key](../host/items.md#a-key)): before the window's
main action on GTK, WinUI and the page, after it on AppKit, whose window
offers its key equivalents first - each as its platform's own applications
do. The look is each toolkit's
own: AppKit's accent bezel and destructive mark, UIKit's button role, the
platform's colored button on Android, WinUI's accent style, libadwaita's
suggested and destructive classes, and the page's own accent and color. WinUI
invokes one accelerator for a key and finds the window's own Escape first, so
its window hands Escape to the host, which presses the way out in sight, else
takes the top sheet away.

## A field's keys

A field the user types into takes the keys it names (`onKeyPressed`,
`KeyboardElementContract.keysTaken`): `TextField`, `SearchField` and
`TextEditor` wear the tier - what takes the keyboard alike on every platform,
by a click or a tap - and nothing else does: no layout, arrangement, list or
other control. The field hears the key with the keys held with it (`KeyPress`,
the event `keyPressed` carrying both): Shift alone, as below. A key pressed
reaches the field holding the keyboard where it is in sight, enabled and names
the key (`KeyPresses`) - the holder found among everything the window holds, a
sheet an arrangement keeps apart from its pages included - and goes no
further: no view around the field hears it, and while no field holds the
keyboard no view does. Such a key is a shortcut's, a button's or a menu
entry's, as a window's keys are on every platform - Escape going back is a
bare-key shortcut on the button that goes back. The field takes the key before
it types, moves its caret or ends its words with it, and before a shortcut
stating the same key. A key held with the platform's own key or Alt is a
shortcut's; Shift is the key's. The library's own divider takes its arrows
the same way while it holds the keyboard, and Escape while the hand moves it.
A search field on a page's bar is `ToolbarSearchField`, the bar's, which wears
no `KeyboardElement`: its keys are the bar's native field's, and one written
with a key handler stands on no bar, said in debug, as one hearing
`.onTextChanged` does.
Every host
offers a window's keys before the view holding the keyboard has them:
AppKit's one key monitor, before AppKit dispatches a key (`AppKitWindow`) -
a window's own key equivalents never see an arrow a field holds - UIKit's window
root as key commands asking priority, Android's activity before its views, a
GTK key controller capturing on the window (`GTKWindowKeys`), WinUI's
`PreviewKeyDown` on the window's root, and the page's capturing listener.

## The next field

A field whose return says Next (`SubmitLabel.next`) hands the keyboard on as
it is submitted: the host layer finds the field (`NextField`) - the first text
field, search field or editor after it on its page, in the order the page is
written - an inset [where it stands](../host/layout.md#the-order-an-inset-is-read-in) -
in sight and enabled - and the host puts the keyboard there with its
focus act (`RuntimeToolkit.focus`). The order is the tree's, not the screen's:
it reads a row across and a stack down whatever the language's direction, and
a page standing inside the field's page is read by none but itself. After the
last field nothing moves. The submission is raised first, so a handler moving
the focus itself, later in its turn, has the last word. Return on a desktop
keyboard does the same though nothing captions it; Android's keyboard would
search for a next view by its own reckoning, so its listener keeps the Next
action StateUI's.

## The keyboard down

A return that ends the typing takes an on-screen keyboard down as the field
is submitted (`InputTraits.takesKeyboardDown`):

```text
  Done, the platform's own,   the keyboard goes down: the field gives up the focus
  Go, Search
  Next                        the keyboard goes on to the next field (above)
  Send                        the keyboard stays for the next message; the application
                              takes it down itself where it wants (`window.hideOnScreenKeyboard()`)
```

The submission is raised first, so a handler that focuses a field has the
last word. UIKit's field gives up the keyboard as its return is pressed
(`UIKitTypingDelegate`); Android's field hides it and gives up the focus as
`hideOnScreenKeyboard` does (`AndroidTextInputView.submitted`), and a text
field whose tree names no return asks for Done: left unspecified, the
keyboard may offer a Next of its own reckoning (`focusSearch`), which moves
nothing here - only StateUI's own Next hands the keyboard on. A desktop keyboard
is no view on the screen, and Return leaves the field focused.

An editor's return starts a new line, so the keyboard goes down another
way. On iOS a drag of a scroller, a list or an editor's own words takes it
down with the finger (`keyboardDismissMode` `.interactive`); Android's own
Back takes it down anywhere.

The trap is a page that owns its screen with an editor that grows with its
words, which scrolls nothing of its own: with no scroller to drag, nothing
of the platform takes an iOS keyboard down, and the page offers a button
that does (`window.hideOnScreenKeyboard()`), as the Gallery's scratchpad
does.

## In a window

What a shortcut reaches is decided once, in the host layer
(`KeyboardShortcuts`): the elements it acts on are buttons, toggles, bars'
items and the entries of a menu bar, standing in sight - shown, on the top page of a
stack, the selected tab, the sheet over the others - and enabled. A pressed
one reaches the element stating it nearest the keyboard: the fewest steps up
from the element holding the keyboard to a holder they share, so two panels
may each state ⌘S and save the panel being worked in, with no module knowing
the other. Of those as near, the first in reading order takes it; the nearest
disabled stops it short of a farther one; with nothing holding the keyboard,
the first in reading order stating it, enabled. A menu written on an arrangement
stands in its slots, apart from its pages, and in sight with the arrangement
whichever page it shows. A bar's item is in sight where its group is on a bar the
user meets (`groupsOnShownBars`, from the same `ChromeActions` the hosts draw),
whichever page declared it: one hidden with the sidebar, on a hidden bar or on the
top bar of a sheet with no stack takes no key, and one the hidden sidebar's page
hands to the detail's bar keeps its own;
a panel beside the keyboard stands nearer than a bar around them all. Two as
near the keyboard are said once, at the press that meets them, since which
acts is then not the application's choice. A pressed shortcut clicks a button and
chooses an item as the user choosing it does (`MountedElement.chosen`); it
turns a toggle as the user's click does - through the toggle's own control
(`RuntimeToolkit.turn`), which flips and reports the turn once - so the
control holds the turn and the turn goes against what it shows now, whoever
turned it last (`KeyboardShortcuts.act`). A choice reported in the toggle's
name would leave its control as it stood: a report from a control never
returns to it.

## On each platform

Each host spells a shortcut in its toolkit's words and lets the toolkit hold
it where the toolkit holds one on a control: AppKit's key equivalent and its
modifier mask on the button, GTK's shortcut controller with a window-wide
scope activating the button, WinUI's keyboard accelerator on it, and the
page's `aria-keyshortcuts` beside its own key-down listener. UIKit holds a key
command on a responder, not on a control, so a window's root offers one for
every shortcut its tree states; Android holds none on a view, so the activity
hands the host each key no view takes - after the views, as Android's own
shortcuts come after them. Both reach their element through the host layer's
choice.

A shortcut stated by more than one element in sight is the host layer's on
every host (`KeyboardShortcuts.pressStatedTwice`): where the toolkit holds one
on each control it would press the first control holding it, wherever the
keyboard is, so the window's own key road - AppKit's key monitor, GTK's
window key controller in its capture phase, WinUI's `PreviewKeyDown` on the
window's root - sends it first, to the one nearest the keyboard, and spends
the key even where that one is disabled. A shortcut stated once stays the
toolkit's own.

A menu bar's entry and a bar's item are held the same way where the toolkit
holds a shortcut on one: AppKit's key equivalent on the menu bar's item,
WinUI's accelerator on the item of a menu bar or of a button's menu and on
the bar's button, UIKit's key command in the main menu - which the window's root then leaves out of its
own. Where the toolkit holds none - AppKit's toolbar item and an entry of a
button's menu, whose key equivalent there only shows, GTK's menus and header
bar, Android's bar - the window holds them: AppKit's content view
after its key equivalents, a GTK shortcut controller on the window (`GTKWindowShortcuts`),
Android's keys no view takes; the host layer then chooses the item. GTK's is
given the shortcuts in sight as each key goes down, before the key reaches it:
a control may come into sight with no render of the window's chrome, and GTK's
own controller finds a letter on a layout writing no Latin one. A toggle
goes the same way: AppKit's switch holds no key equivalent and its check box
takes the switch's road, so one press is one turn whichever form it is made
as; GTK's window and Android's activity hand it on, UIKit's root offers its
key command, the page's listener presses it, and WinUI's accelerator on the
toggle itself turns it through its own toggle. A key
giving way to typing passes over a menu bar too: AppKit offers the bar every
key before the field, so the bar (`AppKitMainMenu`) answers no key giving way
while a field is typed into.

A context menu's entry only shows its shortcut, in each toolkit's own place
for it: AppKit's key equivalent, Android's alphabetic or numeric shortcut,
GTK's `accel` attribute, WinUI's accelerator text over a disabled
accelerator, the page's `kbd` beside `aria-keyshortcuts`. The window never
presses it. UIKit's entry is a key command there too, but UIKit shows a key
command's shortcut in the main menu alone, none in a context menu.

A character no key of the letters or digits writes - punctuation - has no
virtual key of its own on WinUI and no key code on Android: there it presses
nothing.
