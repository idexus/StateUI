# Conformance on GTK

How the conformance suite drives GTK 4: `GTKDriver` in the host's test package,
one test for each family of cases in `GTKConformanceTests`, their verdicts held
to `lib/StateUI/exports/marks/gtk`.

## A case's window comes active late

Each case starts a host of its own, and the host shows its window anew. GNOME's
shell makes a window it shows active on its own time, and on Wayland a client
owns the primary selection and the clipboard only while a window of its holds
the keyboard. A selection a text view makes, or words the program puts on the
clipboard, before its window is active are GTK's own belief: as the window
becomes active the compositor says who owns them, the view's selection
collapses and the clipboard reads someone else's words. Made after, they hold.

Measured on the guest (GNOME on Wayland), a case's window comes active 30 to
310 ms after it is shown, the guest's own Gallery running or not; a case that
ends sooner ends in a window not yet active.

The families whose cases write the selection or the clipboard - TextInput and
Application (`GTKExports.writesSelections`) - wait, once a case's window is
shown, until it is active, at most three seconds: what they write after that
is the application's to own. Their cases say, as the next case begins, how
long after it was shown the window came active, or that it was not active at
all - the line a red case of theirs is read against. The host does not write a selection again as its
window becomes active; on Wayland that loss is the platform's, and what the
platform then reports lands on the state as any report of the user's does.
