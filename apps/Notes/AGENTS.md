# Working on Notes

<!-- stateui:begin -->
## StateUI 0.9.1

Read `../../docs/authoring/README.md` in the checkout this project builds with.
Check the receiver, binding and event source against this version. Run `stateui explain TextEditor.selection` for signatures and a checked example.
Use `stateui test list` to find the project's suites and `stateui test run --suite <id>` to run one.
Verify the result with a test that would fail if the behavior changed.
Write code a person or another agent can join at any line, reviewed or not: readable, in the library's own way, and with the library's elements, events and policies doing what they already do.
Follow the guide's steps and keep decisions in the project, not in a conversation.
Keep this file short. When work outlasts a session or a choice is hard to undo, see "As the project grows" in the guide for where it is written.
Do not change StateUI or work around it: write a gap or a defect of the library in `stateui-suggestions.md` here, weighed against `../../docs/concepts/why.md`.
<!-- stateui:end -->

## Notes

The [README](README.md) shows how to run Notes and its tests from the checkout.

- Check the [work plan](docs/work-plan.md) when picking up a request.
- Before changing how Notes saves, loads or orders notes, read
  [decision 0001](docs/decisions/0001-note-storage.md) and run the tests it names.
- Use a temporary folder for test notes, as in
  [NoteTestSupport.swift](Tests/NoteTestSupport.swift). Keep the owner's
  files out of tests.
