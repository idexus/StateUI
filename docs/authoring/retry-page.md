# Retry a failed request once

<!-- stateui-explain ApplicationSession.send TestResponses.send -->

[View source](../../lib/StateUI/StateUI.Testing/Tests/Recipes/RetryPage.swift) ·
[Executable test](../../lib/StateUI/StateUI.Testing/Tests/Recipes/RetryPageTests.swift)

Two quick clicks issue one request. Reset while the response is pending. A late success must leave the reset state intact.

Run the paired test from the StateUI checkout.

```sh
stateui repo test --suite testing --filter RetryPageTests
```
