<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# SubmitElement

What a field the user submits holds and reports: the word its key shows, and the submission.

```swift
@State var city = ""

TextField($city)
    .submitLabel(.done)
    .onSubmitted { print("saved") }
```

Worn by: [SearchField](../SearchField.md) · [TextField](../TextField.md) · [ToolbarSearchField](../ToolbarSearchField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/SubmitElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `onSubmitted` (`submitted`) | event |  | native |
| `submitLabel` | property | `SubmitLabel` | adaptive |
