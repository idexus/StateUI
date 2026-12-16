# Focus the first invalid field

<!-- stateui-explain TestElement.hasFocus Control.focus -->

[View source](../../lib/StateUI/StateUI.Testing/Tests/Recipes/ValidatedForm.swift) ·
[Executable test](../../lib/StateUI/StateUI.Testing/Tests/Recipes/ValidatedFormTests.swift)

An empty submission focuses the field and saves nothing. Let the application move focus. A second submission with a name must succeed.

Run the paired test from the StateUI checkout.

```sh
stateui repo test --suite testing --filter ValidatedFormTests
```
