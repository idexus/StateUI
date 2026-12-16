# From a request to tested Swift

Start with the change the user should see. Decide who owns the value,
who can change it, and how the test will tell the difference.

| Try a recipe | What the test proves |
| --- | --- |
| [Show a selection and count user changes](review-desk.md) | The editor and the application can both move the caret. Only a user action increments the counter. |
| [Put a header on a navigation page](note-reader.md) | The inbox shows its header, opens a particular note and returns to the inbox. |

## Working rule for coding agents

Use the StateUI version resolved by the application. Check the receiver,
argument labels and builder context before writing a call. Start with the
smallest example that matches the request. Write shared UI with `import StateUI`
and test it with `StateUITesting`. Check the effect and a case that would
expose a plausible mistake. If a capability is missing, identify the gap
and the targets you could verify. Keep host objects, SPI and platform
branches out of the shared view.

## Find the answer in this checkout

From the application folder, run `stateui project describe` to identify the
library and target hosts. For a Swift package, check the dependency path in
`Package.swift` or the revision in `Package.resolved`. A local checkout can
include uncommitted changes. Follow the links below in that copy. All the
materials are local, including the examples and tests.

| Question | Where to look | What to check |
| --- | --- | --- |
| How do I write it? | [Application API](../../lib/StateUI/exports/api/StateUI.txt) and [extension API](../../lib/StateUI/exports/api/StateUI.extending.txt) | Look up the concrete receiver and the protocols it conforms to. Check overloads, labels, constraints, and whether the argument is a value or a `Binding`. |
| What does it do here? | [Interface chapters](../README.md#build-an-interface), [declarations](../../lib/StateUI/Core/Sources/Views), [Gallery samples](../../apps/Gallery/Sources/Samples) and [Studio](../../apps/Studio/Sources) | Identify the owner of the state and the container that interprets the modifier. A Gallery listing may use a helper from the sample. |
| Which targets support it? | [Control dictionary](../controls/README.md) and [matrix legend](../platform-contract.md#reading-the-matrix) | Read the exact property, event or action row on each target. Check partial support, missing evidence and provider requirements. |
| How can I prove it? | [Testing an application](../interface/testing.md), [testing API](../../lib/StateUI/exports/api/StateUITesting.txt) and [runnable tests](../../lib/StateUI/StateUI.Testing/Tests/Recipes) | Act on a control and assert an observable result. Verify native geometry, keyboard behavior and physical gestures on the target device. |

For example, search for `TextEditor.selection`, then `TextInput.selection`.
The state passed to `.selection($selection)` follows both writers.
The event `TextInputContract.selectionChanged` reports the user's change.
The first recipe tests the difference.

An export records declarations. To find a value overload such as
`.barButtonStyle(.plain)`, also check `BarElement.barButtonStyle`.
For `ScrollView.scrollOffset` the binding itself is required. Compile
the exact call in the client before recommending a different argument.

## Choose by intent

| The request | First choice | Detail that changes the answer |
| --- | --- | --- |
| Show a list or browse cards | [`ItemsView`](../interface/layout.md#repeated-content-and-collections) for many records, with stable IDs. | [`CarouselView`](../interface/layout.md#stateui-authored-layouts) has one current index and stops at both ends. Use `ScrollView` for one continuous document. |
| Scroll to a record | Store `Control<ItemsView<Int>>` in `@State` for integer IDs, attach it once with `.control(list)` and call `try await list.scroll(to: id)`. | [A handle](../interface/interaction-and-actions.md#a-handle-on-a-control) requests an operation. Selection is state. Scrolling alone does not select the record. |
| Arrange a row, form or set of panels | [Choose a layout](../interface/layout.md). Use `HStack` with `.wraps(true)` for wrapping, `Grid` for shared tracks or `SplitView` for adjustable panes. | For your own placement rule, [construct `Layout`](../interface/layout.md#custom-layout) and return one `Placement` per child. `LayoutElement` is a protocol for common container behavior. |
| Move a live editor | Put `.id(key)` on the editor and [`.identityScope(keeping:)`](../interface/layout.md#identity-across-layouts) once on the stable ancestor of both locations inside the page. | Keeping text in the parent can hide a recreated editor. Compare `presentation().generation` before and after the move. |
| Add a bar or search field | Use [`.toolbar(.bottom)`](../interface/navigation-and-presentation.md#a-bar-at-the-foot) for page actions or status. Put a page search field in the top toolbar. | `.bottomView` can hold arbitrary page content. Put a local `SearchField` beside an [inline `Toolbar`](../interface/navigation-and-presentation.md#a-toolbar-in-content). |
| React to text changes | Use `.onTextChanged` on the input for typing. Observe [`.onChanged(query, policy: .cancelPrevious)`](../interface/composition-and-identity.md#reacting-to-a-changed-value) on the owner for programmatic changes too. | Decide what clearing the query does and whether initial loading is needed. A change handler runs when the value changes. |
| Close something | A [sheet](../interface/navigation-and-presentation.md#sheets) follows its presentation state. A [stack](../interface/navigation-and-presentation.md#navigation-stack) follows its path. | To ask about closing a window, use [`.onWindowCloseRequested`](../interface/application-and-sessions.md#asking-before-a-window-closes). In a test, `requestClose()` asks and `close()` cleans up. |

## Verify a recipe

Discover the suite in this version with `stateui test list`. Expand a
package with `stateui test list --suite <id>`. Run the exact test and
check its result. In a StateUI checkout, for example, use
`stateui repo test --suite testing --filter DraftTests/testEmpty`.
[Try the failing variant](../interface/testing.md#run-a-test-in-your-application)
to confirm the assertion guards the intended behavior.

Run the command on the recipe page from the StateUI checkout. To try it
in a separate client, copy the linked view and test into the same test
target with the `StateUI` and `StateUITesting` products. The test target
uses XCTest. Run `swift test --filter ReviewTests` or
`swift test --filter NoteReaderTests` from the client package.

When you move a recipe view into your application, make the test target
depend on the shared UI module. Its view is internal by default. Import
the module with `@testable import MyAppUI`, using your module's actual
name, as in [HelloWorld](../../apps/HelloWorld/Tests/MainPageTests.swift).

If a test fails, first check the identifier, the state owner and the
[diagnostic](../interface/composition-and-identity.md#complaints).
A test window can check state, events and identity without rendering
native controls. It cannot supply native text measurements or perform a
local drop between views that need measured frames. Keep the application
behavior intact and record what still needs a device test.
