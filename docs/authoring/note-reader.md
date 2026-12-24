# Put a heading over one page

<!-- stateui-explain View.safeAreaInset View.pageTitle NavigationStack -->

**The request.** The first page has a heading, Inbox, above its button.
Opening a note shows the note without it; going back shows the heading again.

## What to choose

| The words are | Write |
| --- | --- |
| the page's title, in the platform's bar | `.pageTitle("Notes")` |
| a view of yours above one page's content | `.safeAreaInset(edge: .top) { … }` on that **page's content** |
| a view of yours above every page, such as "You are offline" | the same modifier on the **`NavigationStack`** |

The heading belongs to the first page alone, so it is the second. The state is
the path: `[]` is the first page, and `path.append(7)` opens note 7
([NavigationStack](../controls/NavigationStack.md),
[SafeAreaInset](../controls/SafeAreaInset.md)).

## The code

[NoteReader.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/NoteReader.swift):

```swift
import StateUI

struct NoteReader: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Button("Read note") { path.append(7) }
                .accessibilityIdentifier("read")
                .safeAreaInset(edge: .top) {
                    Text("Inbox").accessibilityIdentifier("inbox")
                }
                .pageTitle("Notes")
        } destination: { id in
            VStack {
                Text("Note \(id)").accessibilityIdentifier("note")
                Button("Return to inbox") { path.removeAll() }
                    .accessibilityIdentifier("back")
            }
        }
    }
}
```

## The slip to avoid

Written after the stack's last brace, the heading belongs to the stack. It
compiles, the first page looks right, and nothing is said. Open the note, and
Inbox still stands above it.

## The test

[NoteReaderTests.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/NoteReaderTests.swift):

```swift quote
import StateUI
import StateUITesting
import XCTest

@MainActor
final class NoteReaderTests: XCTestCase {
    func testOpenAndReturn() async throws {
        let window = try await TestWindow(motionLaw: .none) { NoteReader() }
        XCTAssertEqual(try window.element("inbox").value(TextElementContract.text), "Inbox")

        try await window.element("read").perform(.activate)
        let note = try window.element("note")
        let noteID = try note.presentation().id
        XCTAssertEqual(try note.value(TextElementContract.text), "Note 7")
        XCTAssertEqual(try window.count("inbox", activeOnly: true), 0, "the heading is the root's, not the stack's")

        try await window.element("back").perform(.activate)
        XCTAssertNil(window.presentation(noteID))
        XCTAssertEqual(try window.element("inbox").value(TextElementContract.text), "Inbox")
        try await window.close()
    }
}
```

The line with `activeOnly: true` is the one that catches the slip: while the
note is open, the heading may not be in sight. The first page is still there
under the note, so `count("inbox")` alone would find it either way. After
going back, `presentation(noteID)` is `nil`: the note is gone, not covered.

## Run it

Copy both files into the application's `Tests/`, then, in its folder:

```sh
stateui test run --suite Notes --filter NoteReaderTests
```

In a StateUI checkout the test stands already:

```sh
stateui repo test --suite testing --filter NoteReaderTests/testOpenAndReturn
```

[All recipes](README.md#recipes)
