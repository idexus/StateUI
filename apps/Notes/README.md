# Notes

Write plain text on one Mac. Notes saves as you type and puts the note you
last edited first. You can open a second window on the same notebook.

Run the application or its tests from the root of the StateUI checkout.

```sh
stateui run --project apps/Notes --host appkit
stateui repo test --suite notes
```

Press **New note** and type a few lines. The first line with words becomes
the title. If you see **Not saved**, keep the application open and use
**Try again** before quitting. The tests use their own temporary folders.

[Try the example on a Mac](../../docs/authoring/first-day.md#try-it-on-a-mac)
to check what happens when you edit an older note and reopen Notes.
The [storage decision](docs/decisions/0001-note-storage.md) describes where
your files live. The [work plan](docs/work-plan.md) lists what can wait.

[AGENTS.md](AGENTS.md) shows the section a standalone project gets from
`stateui new` alongside the owner's rules. A test checks the example against
the generator. In a workspace the tool maintains one shared section at the
[workspace root](../../docs/authoring/README.md#the-applications-agentsmd).
