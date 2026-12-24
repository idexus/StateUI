# Keep the detail tied to its record

<!-- stateui-explain TestElement.expect -->

**The request.** A list of records with a detail beneath. A click opens a
record. The arrows move the selection and leave the detail alone; Return opens
the selected one. Removing the open record empties the detail.

## What to choose

Selecting and opening are two things, so they are two states:

| State | Written by | Shown as |
| --- | --- | --- |
| `selected` | the list, `.selection($selected)`, as the user clicks or presses an arrow | the highlighted row |
| `opened` | `.onItemActivated`, on a click or Return | the detail |

Both hold a record's identity and not the record, so nothing is shown that the
list no longer has. An optional selects one, a `Set` many
([ItemsView](../controls/ItemsView.md#selecting-and-opening)).

## The code

[RecordDetail.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/RecordDetail.swift):

```swift
import StateUI

struct RecordDetail: View {
    @State private var ids = [10, 20]
    @State private var selected: Int?
    @State private var opened: Int?

    var body: some View {
        VStack {
            ItemsView(ids) { id in
                Text("Record \(id)").accessibilityIdentifier("record.\(id)")
            }
            .selection($selected)
            .onItemActivated { opened = $0 }
            .height(120)
            Button("Remove", action: remove).accessibilityIdentifier("remove")
            Text(opened.map { "Record \($0)" } ?? "No selection").accessibilityIdentifier("detail")
        }
    }

    private func remove() {
        ids.removeAll { $0 == opened }
        selected = nil
        opened = nil
    }
}
```

## The slip to avoid

| Written instead | What one sees |
| --- | --- |
| one state for both, the detail read from `selected` | the detail changes at every arrow key |
| the opened record kept as a copy | the detail goes on showing a record that is gone |

Both compile, and a mouse alone does not show the first.

## The test

[RecordDetailTests.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/RecordDetailTests.swift):

```swift quote
import StateUI
import StateUITesting
import XCTest

@MainActor final class RecordDetailTests: XCTestCase {
    func testBehavior() async throws {
        let window = try await TestWindow { RecordDetail() }
        try await window.element("record.10").perform(.activate)
        try window.element("detail").expect(TextElementContract.text, "Record 10")
        try await window.perform(KeyPress(.downArrow))
        try window.element("detail").expect(TextElementContract.text, "Record 10")
        try await window.perform(KeyPress(.return))
        try window.element("detail").expect(TextElementContract.text, "Record 20")
        try await window.element("remove").perform(.activate)
        try window.element("detail").expect(TextElementContract.text, "No selection")
        XCTAssertEqual(try window.count("record.20"), 0)
        XCTAssertEqual(try window.count("record.10"), 1)
        try await window.close()
    }
}
```

The line after `.downArrow` expects the same detail as before the key: it
fails with one state for both. Keys go to the window, which gives them to the
list the click put the keyboard on.

## Run it

Copy both files into the application's `Tests/`, then, in its folder:

```sh
stateui test run --suite Notes --filter RecordDetailTests
```

In a StateUI checkout the test is there already:

```sh
stateui repo test --suite testing --filter RecordDetailTests
```

[All recipes](README.md#recipes)
