# Keep the detail tied to its ID

<!-- stateui-explain TestElement.expect -->

[View source](../../lib/StateUI/StateUI.Testing/Tests/Recipes/RecordDetail.swift) ·
[Executable test](../../lib/StateUI/StateUI.Testing/Tests/Recipes/RecordDetailTests.swift)

Deleting the selected ID clears the detail. The record that takes its old position is still available and stays unselected.

Run the paired test from the StateUI checkout.

```sh
stateui repo test --suite testing --filter RecordDetailTests
```
