# Filter a list, its rows keeping their state

<!-- stateui-explain ItemsView TestWindow.count -->

**The request.** A list of tasks, each with a switch for done. A switch above
the list leaves only the pending ones, and a button turns the order round.
Each task keeps its own mark through both.

## What to choose

| Rows are edited, and | Keep each row as | Lend its control |
| --- | --- | --- |
| the list is filtered, sorted or cut meanwhile | a class with `@State` in it | `row.$done` |
| the list stands still | a value in the array | `$rows[index].done` |

Here the list moves, so a task is a class: `row.$done` is that task's own
state, wherever its row stands. `ItemsView` knows its rows by `id: \.id`. The
filter is worked out in the `body`, and the array holds every task all the
while ([editing a
record](../concepts/state-and-reactivity.md#editing-a-record-three-ways)).

## The code

[FilteredTasks.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/FilteredTasks.swift):

```swift
import StateUI

@MainActor final class TaskRow {
    let id: Int
    let title: String
    @State var done = false
    init(_ id: Int, _ title: String) { self.id = id; self.title = title }
}

struct FilteredTasks: View {
    @State private var rows = [TaskRow(1, "Write"), TaskRow(2, "Read")]
    @State private var pendingOnly = false

    var body: some View {
        VStack {
            Toggle("Pending", isOn: $pendingOnly).accessibilityIdentifier("pending")
            Button("Reverse") { rows.reverse() }.accessibilityIdentifier("reverse")
            Button("Remove last") { _ = rows.popLast() }.accessibilityIdentifier("remove")
            ItemsView(rows.filter { !pendingOnly || !$0.done }, id: \.id) { row in
                Toggle(row.title, isOn: row.$done).accessibilityIdentifier("task.\(row.id)")
            }.height(180)
        }
    }
}
```

A list has no height of its own, so it is given one.

## The slip to avoid

With tasks as values and a switch bound to `$rows[index].done`, the index is a
place in the **filtered** list, and names another task in the whole one. Mark
Write as done and leave the pending ones: the one row shown says Read, its
switch is on, and pressing it changes Write. It compiles. A write to a place
the list no longer has is dropped, and the log says `[ELEMENT_GONE]`.

## The test

[FilteredTasksTests.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/FilteredTasksTests.swift):

```swift quote
import StateUI
import StateUITesting
import XCTest

@MainActor final class FilteredTasksTests: XCTestCase {
    func testBehavior() async throws {
        let window = try await TestWindow { FilteredTasks() }
        try await window.element("task.1").perform(.toggle)
        try await window.element("pending").perform(.toggle)
        try window.element("task.2").expect(ToggleElementContract.isOn, false)
        try await window.element("pending").perform(.toggle)
        try await window.element("reverse").perform(.activate)
        try window.element("task.1").expect(ToggleElementContract.isOn, true)
        try window.element("task.2").expect(ToggleElementContract.isOn, false)
        try await window.element("pending").perform(.toggle)
        XCTAssertEqual(try window.count("task.1"), 0)
        try await window.element("remove").perform(.activate)
        try await window.element("remove").perform(.activate)
        XCTAssertEqual(try window.count("task.2"), 0)
        try await window.close()
    }
}
```

`count` is zero for a row filtered out; `element` would fail there, as it
looks for one that stands. With Write marked and only the pending ones
left, the switch of Read is the one the slip would show on.

## Run it

Copy both files into the application's `Tests/`, then, in its folder:

```sh
stateui test run --suite Notes --filter FilteredTasksTests
```

In a StateUI checkout the test stands already:

```sh
stateui repo test --suite testing --filter FilteredTasksTests
```

[All recipes](README.md#recipes)
