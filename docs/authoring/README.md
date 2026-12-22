# From a request to tested Swift

Start with the change the user should see. Decide who owns the value,
who can change it, and how the test will tell the difference.

| Try a recipe | What the test proves |
| --- | --- |
| [Show a selection and count user changes](review-desk.md) | The editor and the application can both move the caret. Only a user action increments the counter. |
| [Put a header on a navigation page](note-reader.md) | The inbox shows its header, opens a particular note and returns to the inbox. |
| [Filter tasks without moving their state](filtered-tasks.md) | The toggle follows its row through reordering. |
| [Focus the first invalid field](validated-form.md) | An empty submission focuses the field and saves nothing. |
| [Keep the detail tied to its ID](record-detail.md) | Deleting the selected ID clears the detail. |
| [Retry a failed request once](retry-page.md) | Two quick clicks issue one request. |

`stateui new` gives the application a marked section in `AGENTS.md`. A
workspace has one section for all its applications, in the `AGENTS.md`
beside `stateui-workspace.json`. Changing the library through the tool
refreshes only that section. Keep local vocabulary, rules and project
decisions outside the markers. An existing project without the section
remains under your control. To add it, put an empty pair of markers,
`<!-- stateui:begin -->` and `<!-- stateui:end -->`, in the project's
`AGENTS.md`, and run `stateui project library --checkout <path>`.

## Working rule for coding agents

Use the StateUI version resolved by the application. Check the receiver,
argument labels and builder context before writing a call. Start with the
smallest example that matches the request. Write shared UI with `import StateUI`
and test it with `StateUITesting`. [Run the test with `stateui`](#verify-a-recipe)
and verify that the intended test ran. Check the effect and a case that
would expose a plausible mistake. If a capability is missing, identify the
gap and the targets you could verify. Keep host objects, SPI and platform
branches out of the shared view.

## Look up a symbol offline

Run these commands from the application folder. The first lists members
by declaring type or protocol. The second includes a compiled example
when the handbook has one. The third limits the platform evidence to UIKit.

```sh
stateui explain TextEditor
stateui explain TextEditor.selection --full
stateui explain Toolbar.barButtonStyle --host uikit --format json
```

Use `--project apps/Studio` from outside an application or `--checkout` with
the path of a local StateUI checkout. The command reads the reference
shipped with that version. It resolves a symbol by its spelling. Verify
the role of a binding in the description and read the actual overloads.
An absent example, a missing test and a platform limitation are separate
results. A partial mark describes a member as a whole.

When the index is missing, use the exports below. A stale local index
requires `stateui repo explain record` in the checkout. Run
`stateui repo explain check` there to verify records against the public
API, handbook examples and tests. An edited application does not require
new records for the library.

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

Look up a modifier on its declaring type or protocol. For example, the
conformance of `TextEditor` to `TextInput` leads to `TextInput.selection`.
The state passed to `.selection($selection)` follows both writers.
The `.onSelectionChanged` handler receives the range selected by the user.
[ReviewTests](../../lib/StateUI/StateUI.Testing/Tests/Recipes/ReviewTests.swift)
uses `.selectText` to check the user event and a programmatic selection to
check that it produces no echo. Read a button's enabled state with
`try element.value(EnabledElementContract.isEnabled)`. A missing member
in `stateui explain` calls for checking the receiver and its members.
Use a migration only when the selected checkout documents it.

Each declaration has one owner. Search both files for the type's
`swift.conformance` lines. For `Text`, follow `TextColorElement` to
`TextColorElement.textColor(_:)`. The value overload takes `Color`. The
binding overload requires `Self : VisualElement`, which `Text` satisfies.
Check the extension constraint before using that overload on another type.
For `.barButtonStyle(.plain)`, look up `BarElement.barButtonStyle`.
For `ScrollView.scrollOffset` the binding itself is required. Compile
the exact call in the client before recommending a different argument.

### When a value error mentions a binding

For a call such as `.alignment(horizontal: .trailing)`, Swift may report a
missing member on `Binding<HorizontalAlignment>`. Check the axis and its value
type first. The horizontal end is `.end`. Pass a binding only when the view
should follow a state.

```swift
@State var side = HorizontalAlignment.start
VStack {
    Text("Fixed").alignment(horizontal: .end)
    Text("Follows the setting").alignment(horizontal: $side)
    Button("Move to end") { side = .end }
}
```

When a helper has several return types, spell out the intended type at the
call site to inspect the choice. In a test, change the state and read the
property again. The initial value alone cannot prove a binding is live.

## Choose by intent

| The request | First choice | Detail that changes the answer |
| --- | --- | --- |
| Show a list or browse cards | [`ItemsView`](../interface/layout.md#repeated-content-and-collections) for many records, with stable IDs. | [`CarouselView`](../interface/layout.md#stateui-authored-layouts) has one current index and stops at both ends. Use `ScrollView` for one continuous document. |
| Scroll to a record | Store `Control<ItemsView<Int>>` in `@State` for integer IDs, attach it once with `.control(list)` and call `try await list.scroll(to: id)`. | [A handle](../interface/interaction-and-actions.md#a-handle-on-a-control) requests an operation. Selection is state. Scrolling alone does not select the record. |
| Arrange a row, form or set of panels | [Choose a layout](../interface/layout.md). Use `HStack` with `.wraps(true)` for wrapping, `Grid` for shared tracks or `SplitView` for adjustable panes. | For your own placement rule, [construct `Layout`](../interface/layout.md#custom-layout) and return one `Placement` per child. `LayoutElement` is a protocol for common container behavior. |
| Move a live editor | Put `.id(key)` on the editor and [`.identityScope(keeping:)`](../interface/layout.md#identity-across-layouts) once on the stable ancestor of both locations inside the page. | Keeping text in the parent can hide a recreated editor. Compare `presentation().generation` before and after the move. |
| Add a bar or search field | Use [`.toolbar(.bottom)`](../interface/navigation-and-presentation.md#toolbars) for page actions or status. Put a page search field in the top toolbar. | [`.safeAreaInset(edge: .bottom)`](../interface/layout.md#insets-and-scroll-edges) stands any view at the foot. Put a local `SearchField` beside an [inline `Toolbar`](../interface/navigation-and-presentation.md#a-toolbar-in-content). |
| React to text changes | Use `.onTextChanged` on the input for typing. Observe [`.onChanged(query, policy: .cancelPrevious)`](../interface/composition-and-identity.md#reacting-to-a-changed-value) on the owner for programmatic changes too. | Decide what clearing the query does and whether initial loading is needed. A change handler runs when the value changes. |
| Close something | A [sheet](../interface/navigation-and-presentation.md#sheets) follows its presentation state. A [stack](../interface/navigation-and-presentation.md#navigation-stack) follows its path. | To ask about closing a window, use [`.onWindowCloseRequested`](../interface/application-and-sessions.md#asking-before-a-window-closes). In a test, `requestClose()` asks and `close()` cleans up. |

### Where to put extra commands

<!-- stateui-unavailable Menu.contextMenu -->
A `Menu` already opens its entries. Put additional commands inside it, directly or in a submenu.

<!-- stateui-unavailable PlacedMenu.contextMenu -->
A `PlacedMenu` has no context menu. Add commands to the original `Menu` before placing it.

Use a [button with additional commands](../interface/navigation-and-presentation.md#menu-bars-and-context-menus)
when the first entry should run the main action. In a menu, StateUI groups
that action with the button’s `.menu` and `.contextMenu` commands.

### Route Save to the focused panel

Give the window a single Save command. Each panel changes the active
model when `.onFocusWithinChanged` reports entry. Disable the command when
the active model cannot be saved. A keyboard shortcut on a neighboring
panel must never receive the action by accident. See
[WindowKeyPressTests](../../lib/StateUI/StateUI.Testing/Tests/WindowKeyPressTests.swift)
for the two-panel check, typing and presentation of a sheet.

## Verify a recipe

Choose the command for the copy you want to test. Use `stateui test` in
your application and `stateui repo test` for the examples in the StateUI
checkout. Each command runs the files in its own project.

### In your application

Copy the view and test linked at the top of a recipe into the same
XCTest target with access to `StateUI` and `StateUITesting`. In an app
created with `stateui new`, put both files in `Tests/`.

From the project folder, list the suites, then list the tests in your
suite. Replace `Desk` with the suite ID from the first command. This
example runs the [ReviewDesk](review-desk.md) selection test.

```sh
stateui test list
stateui test list --suite Desk
stateui test run --suite Desk --filter ReviewTests/testSelection
```

Use `--filter ReviewTests` to run the whole class, or omit the filter
to run the entire suite. If a name is ambiguous, use `--test-id` with
the full ID from the second command. For example, the suite `Desk`
contains tests from the module `DeskTests`.

```sh
stateui test run --suite Desk --test-id DeskTests.ReviewTests/testSelection
```

When you move a recipe view into your application, make the test target
depend on the shared UI module. Its view is internal by default. Import
the module with `@testable import MyAppUI`, using your module's actual
name, as in [HelloWorld](../../apps/HelloWorld/Tests/MainPageTests.swift).

### In the StateUI checkout

The recipes belong to the `testing` suite. Run the command on either
recipe page to check one example, or select both classes by separating
their names with a comma.

```sh
stateui repo test --suite testing --list
stateui repo test --suite testing --filter ReviewTests,NoteReaderTests --format json
```

### Check the result

Check the exit status and the test names beside `passed` or `FAILED`.
For automation, add `--format json` to a filtered run. Compare
`result.selected` with the IDs you intended to run and check the matching
entries in `result.phases`. Every name in a filter must match.

Try the failure described in the recipe in a temporary copy. Rerun the
same command there, check which assertion fails, then restore the code
and run it again. For a shorter example,
[test an empty draft](../interface/testing.md#run-a-test-in-your-application).

If a test fails unexpectedly, first check the identifier, the state owner and the
[diagnostic](../interface/composition-and-identity.md#complaints).
A test window can check state, events and identity without rendering
native controls. It cannot supply native text measurements or perform a
local drop between views that need measured frames. Keep the application
behavior intact and record what still needs a device test.
