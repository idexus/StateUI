# The application element

What happens with no control behind it - an alert, the clock, the screen
reader, a value kept between launches - belongs to the application.
`ApplicationContract` is the contract of the application at the root of the
tree, and it declares what the host does for it. An application adds its
own such acts and events through an `ApplicationTier`.

## Acts with no control

Each of the library's application acts is sent by a Swift front, a state's
write or the runtime, which hands the act its arguments in the order the
contract declares them.

```text
  alert                  window.alert               the title, the message, the button's caption
  confirm                window.confirm             answers whether it was accepted
  chooseAction           window.chooseAction        answers the chosen action's place, or nothing
  prompt                 window.prompt              answers the text, or nothing
  openFiles              window.openFile(s)         answers the files chosen, none for a cancel
  saveFile               window.saveFile            writes the contents, answers the file, or nothing
  readFile               ChosenFile.read()          answers the file's bytes
  launchFile             ChosenFile.launch()        answers whether an application took the file
  launchAddress          application.launch         answers whether an application took the address
  announce               application.announce       the screen reader says a text
  hideOnScreenKeyboard   window.hideOnScreenKeyboard()  answers whether a view held the focus
  currentTime            application.clock.now(), .today()  year, month, day, hour, minute, second, millisecond
  utcOffset              application.clock.utcOffset  minutes, for a zone and a day
  readClipboard          application.clipboard.read()  answers the words on the clipboard, or nothing
  writeClipboard         application.clipboard.write   the words put on the clipboard
  share                  window.share               answers whether the user shared it
  sendRequest            application.send           answers the server's status, headers and body
  persistValue           a kept state's write       a key's new value, to its store
  persistSceneValue      a scene state's write      a scene key's new value, to the platform's scene record
  useTheme               application.theme          the theme the application shows in
  useAccentColor         application.accentColor    the accent its controls are drawn in where the user chose none
  cancelCall             a run's end                stops what the host performs for a call nobody waits for
  handlerFailed          the runtime                a handler's escaped error, told to the host
```

A dialog opens over the window that asked, on the page it shows. The application element is a
`structure` element: it carries no platform control of its own.

## A tier of the application

`ApplicationTier` is a contract of acts and events with no control behind
them, which belong to the application: `ApplicationContract` is one, and no
element lists one among the tiers it wears. An application declares one
exactly as the library declares its contracts: its acts are called with `application.call`,
which awaits the answer as the declared types, or with `application.tell`, which
does not wait; its events are heard with `HostEvents.on`. None of them names
a control.

An act of an element's own, such as `focus` or a web view's `goBack`, is
called through the element's handle instead: `Control.call` puts the element
the handle is pinned on first, and refuses an act no contract that element
wears declares (`StateUIError.notAnAct`).
