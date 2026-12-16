# Show a selection and count user changes

<!-- stateui-explain TextEditor.selection TextEditor.onSelectionChanged TextSelection -->

**Request.** Show how many characters are selected. Separately, count how
many times the user changes the selection. Add a button that moves the
caret to the end without incrementing that counter.

[ReviewDesk.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/ReviewDesk.swift) ·
[ReviewTests.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/ReviewTests.swift)

Use the two files linked above for the selection counter. The
[split view example](../interface/layout.md#review-desk) also uses the
local name `ReviewDesk` for a separate screen with Save and Lock.

## Which number should change?

“Count selections” can mean the size of the current selection or the
number of edits to that selection. Move the caret from the program to
tell them apart. The selected length drops to zero. The history of user
changes stays intact.

1. Own the text, a `TextSelection` and an integer counter in `ReviewDesk`.
2. Use `TextEditor($draft).selection($selection)` to read and write the
   current range. The label reads `selection.count`.
3. Increment the counter in `.onSelectionChanged { range in … }`.
   The handler receives a user-selected range even without a binding.
   The button writes a new range directly
   to `selection`.
4. Use `draft.count` for the end position. The editor counts Swift
   characters. The middle emoji in `A👩🏽‍💻B` occupies one of three positions.

## Run the test

Run the original example from the StateUI checkout.

```sh
stateui repo test --suite testing --filter ReviewTests/testSelection
```

If you [copied the two files into your application](README.md#in-your-application),
run this from the project folder. Replace `Desk` with the suite ID from
`stateui test list`.

```sh
stateui test run --suite Desk --filter ReviewTests/testSelection
```

| Action in `TestWindow` | Selected characters | User changes |
| --- | ---: | ---: |
| Open the editor | 0 | 0 |
| Select the emoji with `.selectText(TextSelection(start: 1, count: 1))` | 1 | 1 |
| Activate **Go to end** | 0 | 1 |
| Select the first two characters | 2 | 2 |
| Activate **Go to end** again | 0 | 2 |

The test reads the label via `TextElementContract.text`. After the button
press it also reads `TextInputContract.selection` from the editor. This
distinguishes a caret at the end from a caret at any other empty range.

## Check the failure and change the request

In a copy of the recipe, remove `.selection($selection)`. The code compiles.
Selecting the emoji increments the counter while the label still says
`Selected 0`. Restore the binding. Now replace the event handler with
`.onChanged(selection) { userChanges += 1 }`. The button also increments
the counter because this observes program writes too.

To make **Go to start**, set the button's destination to
`TextSelection(start: 0)`. Change the caption, identifier and test together.
Keep the counter assertion at one. If another change adds a clear button,
retain that assertion to protect the earlier behavior.

The [text input guide](../interface/controls-and-input.md#text-entry-caret-and-selection)
explains range semantics. Check `selection` and `selectionChanged` separately
in [TextEditor](../controls/TextEditor.md). On a device, try selecting with
the keyboard or touch and editing with an input method.

[Back to the authoring guide](README.md)
