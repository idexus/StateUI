# Filter tasks without moving their state

<!-- stateui-explain ItemsView TestWindow.count -->

[View source](../../lib/StateUI/StateUI.Testing/Tests/Recipes/FilteredTasks.swift) ·
[Executable test](../../lib/StateUI/StateUI.Testing/Tests/Recipes/FilteredTasksTests.swift)

The toggle follows its row through reordering. A binding to an array position follows the position. Filter out the completed row and remove the last record to expose stale matches.

Run the paired test from the StateUI checkout.

```sh
stateui repo test --suite testing --filter FilteredTasksTests
```
