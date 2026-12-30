# Keep the detail tied to its record

<!-- stateui-explain TestElement.expect -->

**The request.** Show a list of records with a detail beneath it. A click opens
a record. The arrows move the selection and leave the detail alone. Return
opens the selected record. Add a Remove button.

**The agent asks.** “I open record 10 and press Down. The list highlights 20
and the detail still shows 10. Which record should Remove delete?”

**The person answers.** “Remove 10, the open record. Keep 20 in the list and
clear the detail.” The button says **Remove open record**.

## What to choose

The list and the detail each need a state.

| State | Written by | Shown as |
| --- | --- | --- |
| `selected` | the list, `.selection($selected)`, as the user clicks or presses an arrow | the highlighted row |
| `opened` | `.onItemActivated`, on a click or Return | the detail |

Both hold a record's identity. The button removes the record named by
`opened` and clears both states. An optional selects one, a `Set` many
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
            Button("Remove open record", action: remove).accessibilityIdentifier("remove")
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
| removing the record named by `selected` | after Down, **Remove open record** deletes 20 and leaves 10 in the list |

Both compile. A click alone leaves the same record highlighted and open.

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

    func testRemoveDeletesTheOpenRecordWhenAnotherIsSelected() async throws {
        let window = try await TestWindow { RecordDetail() }
        try await window.element("record.10").perform(.activate)
        try await window.perform(KeyPress(.downArrow))
        try window.element("detail").expect(TextElementContract.text, "Record 10")
        try await window.element("remove").perform(.activate)
        XCTAssertEqual(try window.count("record.10"), 0)
        XCTAssertEqual(try window.count("record.20"), 1)
        try window.element("detail").expect(TextElementContract.text, "No selection")
        try await window.close()
    }
}
```

The click gives the list keyboard focus, so the window sends it the arrow
key. The first test checks that Down leaves 10 open and Return opens 20.
At that point both states hold 20, so removing by either would pass.

The second test presses **Remove open record** immediately after Down.
It checks which record disappeared, which one stayed and what the detail
shows. An empty detail alone would pass even if the wrong record disappeared.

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
