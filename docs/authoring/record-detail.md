# Keep the detail tied to its ID

<!-- stateui-explain TestElement.expect -->

[View source](../../lib/StateUI/StateUI.Testing/Tests/Recipes/RecordDetail.swift) ·
[Executable test](../../lib/StateUI/StateUI.Testing/Tests/Recipes/RecordDetailTests.swift)

Click a row to open its detail. Down selects the next row while the detail
still shows the opened record. Return opens the selection. Removing the
opened record clears the detail and the selection.

Run the paired test from the StateUI checkout.

```sh
stateui repo test --suite testing --filter RecordDetailTests
```
