# Put a header on a navigation page

<!-- stateui-explain View.safeAreaInset View.pageTitle NavigationStack -->

**Request.** Keep an Inbox heading above the button for a note. Opening a
note should show its number. Returning should show the heading again.

[NoteReader.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/NoteReader.swift) ·
[NoteReaderTests.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/NoteReaderTests.swift)

## Which page owns the header?

A title in navigation chrome belongs to the page. A strip of custom
content above its controls belongs inside that page. In this example
`.pageTitle("Notes")` supplies the title. The inset contains the separate
`Text("Inbox")` above one button that opens note 7.

1. Keep the path in `@State` on `NoteReader`. Start with an empty `[Int]`.
2. Put `.safeAreaInset(edge: .top)` on the root content **inside** the first
   closure of `NavigationStack($path)`. The inset reserves space for the heading.
3. Append the note ID to the path. The destination receives that ID.
   Remove the IDs to return to the root.

## Run the test

Run the original example from the StateUI checkout.

```sh
stateui repo test --suite testing --filter NoteReaderTests/testOpenAndReturn
```

If you [copied the two files into your application](README.md#in-your-application),
run this from the project folder. Replace `Desk` with the suite ID from
`stateui test list`.

```sh
stateui test run --suite Desk --filter NoteReaderTests/testOpenAndReturn
```

The test reads `Inbox`, activates `Read note` and checks for `Note 7`.
Before returning, it saves the note's `presentation().id`. After
`Return to inbox`, `window.presentation(noteID)` must be `nil` and the
heading must be present. The test makes no assumption about the pixel
height of the heading or the native navigation bar.

## Check the failure

Move the inset to the end of `NavigationStack`, after its destination
closure. The code still compiles. The stack stays visible and the button
still works, but StateUI reports the ignored inset and the test cannot
find `inbox`. Put the inset back on the content.

The same placement rule applies to `.identityScope(keeping:)`. To move
an editor between two panels on one page, reserve its ID on a stable
ancestor of both panels within that page. A scope on each panel creates
independent identities.

See [navigation](../interface/navigation-and-presentation.md#navigation-stack),
[page properties](../interface/application-and-sessions.md#what-a-view-says-of-its-page),
[identity across layouts](../interface/layout.md#identity-across-layouts)
and the [Grid inset contract](../controls/Grid.md).

[Back to the authoring guide](README.md)
