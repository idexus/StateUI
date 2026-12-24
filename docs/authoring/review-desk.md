# Count what the user chose

<!-- stateui-explain TextEditor.selection TextEditor.onSelectionChanged TextSelection -->

**The request.** An editor says how many characters are selected, and how many
times the user has changed the selection. A button moves the caret to the end,
and does not count.

## What to choose

"Count selections" can mean two numbers, so ask which. Here are both:

| The number | Changed by | Comes from |
| --- | --- | --- |
| characters selected now | the user and the button | the state: `selection.count` |
| changes the user made | the user alone | the user's event: `.onSelectionChanged` |

`TextEditor` takes its selection as a state, `.selection($selection)`, which
the user and the application both write. Its event hears the user alone. A
`TextSelection` counts characters as a reader sees them, so the emoji in
`A👩🏽‍💻B` is one of three, and `draft.count` is the end
([TextEditor](../controls/TextEditor.md#the-selection)).

## The code

[ReviewDesk.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/ReviewDesk.swift):

```swift
import StateUI

struct ReviewDesk: View {
    @State private var draft = "A👩🏽‍💻B"
    @State private var selection = TextSelection()
    @State private var userChanges = 0

    var body: some View {
        VStack {
            TextEditor($draft)
                .selection($selection)
                .onSelectionChanged { _ in
                    userChanges += 1
                }
                .accessibilityIdentifier("note")

            Text("Selected \(selection.count), changes \(userChanges)")
                .accessibilityIdentifier("status")

            Button("Go to end") { selection = TextSelection(start: draft.count) }
                .accessibilityIdentifier("end")
        }
    }
}
```

## The slip to avoid

| Written instead | What one sees |
| --- | --- |
| `.onChanged(selection) { userChanges += 1 }` | the button counts too: after **Go to end** the label says `changes 2`. `.onChanged` hears every write, whoever made it |
| `.onSelectionChanged` with no `.selection($selection)` | the count goes up while the label stays at `Selected 0`, and the button moves nothing |

Both compile.

## The test

[ReviewTests.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/ReviewTests.swift):

```swift quote
import StateUI
import StateUITesting
import XCTest

@MainActor
final class ReviewTests: XCTestCase {
    func testSelection() async throws {
        let window = try await TestWindow(motionLaw: .none) { ReviewDesk() }
        let note = try window.element("note")
        let status = try window.element("status")
        XCTAssertEqual(try status.value(TextElementContract.text), "Selected 0, changes 0")

        try await note.perform(.selectText(TextSelection(start: 1, count: 1)))
        XCTAssertEqual(try status.value(TextElementContract.text), "Selected 1, changes 1")

        try await window.element("end").perform(.activate)
        XCTAssertEqual(try note.value(TextInputContract.selection), TextSelection(start: 3))
        XCTAssertEqual(try status.value(TextElementContract.text), "Selected 0, changes 1")

        try await note.perform(.selectText(TextSelection(start: 0, count: 2)))
        XCTAssertEqual(try status.value(TextElementContract.text), "Selected 2, changes 2")
        try await window.element("end").perform(.activate)
        XCTAssertEqual(try status.value(TextElementContract.text), "Selected 0, changes 2")
        try await window.close()
    }
}
```

The caret at the end is checked by its place, `TextSelection(start: 3)`: any
empty selection has a count of zero, so the label alone would not tell the end
from the start.

## Run it

Copy both files into the application's `Tests/`, then, in its folder:

```sh
stateui test run --suite Notes --filter ReviewTests
```

In a StateUI checkout the test stands already:

```sh
stateui repo test --suite testing --filter ReviewTests/testSelection
```

[All recipes](README.md#recipes)
