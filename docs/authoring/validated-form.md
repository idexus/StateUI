# Focus the first invalid field

<!-- stateui-explain TestElement.hasFocus Control.focus -->

**The request.** Saving a form with no name puts the keyboard on the name's
field and saves nothing: a name saved before stays. With a name it saves.

## What to choose

| To tell the user what is missing | Good where |
| --- | --- |
| let Save be pressed, and put the keyboard on the field | the reason is not plain, or there are several fields |
| `.isEnabled(!name.isEmpty)` on Save | there is one field, and its emptiness is plain |

Putting the keyboard somewhere is a command, and leaves nothing to keep, so it
goes through a [handle](../interface/handles.md): a `Control<TextField>` kept
in `@State` and pinned with `.control(field)`. `focus()` awaits, so Save names
a policy, and a second press is let go while the first is at work.

## The code

[ValidatedForm.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/ValidatedForm.swift):

```swift
import StateUI

struct ValidatedForm: View {
    @State private var field = Control<TextField>()
    @State private var name = ""
    @State private var saved = ""

    var body: some View {
        VStack {
            TextField($name).control(field).accessibilityIdentifier("name")
            Button("Save", policy: .ignoreWhileRunning, action: save).accessibilityIdentifier("save")
            Text(saved).accessibilityIdentifier("saved")
        }
    }

    private func save() async throws {
        guard !name.isEmpty else { _ = try await field.focus(); return }
        saved = name
    }
}
```

## The slip to avoid

| Slip | What one sees |
| --- | --- |
| `.control(field)` left out | pressing Save on an empty field fails to move focus. The log says *this Control is pinned on no view*. |
| the test itself writes `perform(.focus)` before it checks | the test passes, and the form still does not ask for the field |
| the refusal tested on an empty form alone | the test passes, and so does a form that saves the empty name over the one it kept |

Press Save and check `hasFocus()` to see whether the form moved focus.
To check that a refused save preserves the previous name, save a name
first, clear the field and press Save again.

## The test

[ValidatedFormTests.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/ValidatedFormTests.swift):

```swift quote
import StateUI
import StateUITesting
import XCTest

@MainActor final class ValidatedFormTests: XCTestCase {
    func testBehavior() async throws {
        let window = try await TestWindow { ValidatedForm() }
        try await window.element("save").perform(.activate)
        XCTAssertTrue(try window.element("name").hasFocus())
        try window.element("saved").expect(TextElementContract.text, "")
        try await window.element("name").perform(.type("Ada"))
        try await window.element("save").perform(.activate)
        try window.element("saved").expect(TextElementContract.text, "Ada")
        try await window.close()
    }

    func testARefusedSaveKeepsWhatWasSaved() async throws {
        let window = try await TestWindow { ValidatedForm() }
        let name = try window.element("name")
        try await name.perform(.type("Ada"))
        try await window.element("save").perform(.activate)
        try await name.perform(.type(""))
        try await window.element("save").perform(.activate)
        try window.element("saved").expect(TextElementContract.text, "Ada")
        try await window.close()
    }
}
```

The second half of the first test matters as much: a form that never saves
would pass the first half. The second test saves Ada, empties the field and
presses Save again. On a form that has saved nothing yet, `saved` reads the
same whether the form refused or saved the empty name.

## Run it

Copy both files into the application's `Tests/`, then, in its folder:

```sh
stateui test run --suite Notes --filter ValidatedFormTests
```

In a StateUI checkout the tests are there already:

```sh
stateui repo test --suite testing --filter ValidatedFormTests
```

[All recipes](README.md#recipes)
