# Every host from one Mac

A Mac runs four hosts by itself: AppKit, UIKit, Android and the Web. GTK is
built on Linux and WinUI on Windows, and a Mac reaches both through virtual
machines of its own, guests of Parallels Desktop. The application stays on the
Mac. The `stateui` tool copies it to the guest, builds it there, and opens it on
the guest's desktop.

Run these commands on the Mac in your application's folder, beside
`stateui.json`. Replace `Ubuntu` and `Windows 11` with the names of your guests.

| You want to | Write |
| --- | --- |
| see the guests | `stateui devices --host gtk`, `--host winui` |
| see what a guest lacks | `stateui doctor --host gtk --device Ubuntu` |
| run in one | `stateui run --host gtk --device Ubuntu` |
| bring the package back to the Mac | `stateui package --host winui --device "Windows 11"` |
| debug in one | [pair it first](#debugging-in-a-guest) |

A machine of your network, not a guest, is reached another way:
[Working on another machine](another-machine.md).

## What it takes

- **Parallels Desktop**, its Pro or Business edition: the tool reaches a guest
  through their command-line tool, `prlctl`.
- **A Linux guest** for GTK, **a Windows 11 guest** for WinUI, of the Mac's own
  architecture - ARM64 on Apple silicon - each with Parallels Tools installed.
- **The StateUI checkout shared with the guest**, in the guest's
  configuration, *Options ▸ Sharing*: the tool lays its own copy in the guest
  from there.
- **A user logged in to the guest's desktop.** A window opens on that desktop,
  and Parallels starts a program for no one else. An automatic login keeps it
  so after a restart.
- **The guest's adaptive hypervisor off**, in its configuration, *Options ▸
  Optimization*, or `prlctl set "Windows 11" --adaptive-hypervisor off`. With
  it on, the guest stands still while the Mac builds beside it, and a long run
  in it ends with *The guest … stopped responding*.
- **In the guest, what its host needs**: [GTK](gtk.md#requirements) or
  [WinUI](winui.md#requirements).

`stateui doctor --host gtk --device Ubuntu` checks the Mac and tells you
what to install. Start the guest and sign in to check its tools too.

## Running and packaging

```bash
stateui run --host gtk --device Ubuntu
```

A guest that is suspended or stopped is started first. What the application
prints shows in the Mac's terminal, and Ctrl+C stops it in the guest. Choose
the host and the guest once, and a run takes them when it names none:

```bash
stateui settings --host winui --device "Windows 11"
stateui run
```

A package is built in the guest and brought to the Mac, into
`artifacts/<application>/<platform>`.

- **The first build takes longer**: it builds the tool in the guest too.
  `stateui guest prepare --device Ubuntu` does that alone, ahead of time.
- **You edit on the Mac only.** Each build copies the files git tracks, or
  would track, to `stateui-guest` in the guest's home. A file git ignores
  never gets there: if a build misses a file, look in `.gitignore`.

## Debugging in a guest

Pair the guest with your project to stop at breakpoints in the source files
on your Mac. Until you pair it, F5 runs a debug build without attaching
a debugger. Run this command once in your application folder.

```bash
stateui guest pair --device "Windows 11"
```

You can now [debug on the paired machine](another-machine.md#running-there).

## In VS Code

**StateUI: Select Host** offers GTK and WinUI beside the Mac's own hosts, and
the status bar then shows the guest: click it to choose another
([The machine](../editors/VSCode/README.md#the-machine)). F5, Package and
Check Toolchain all work with the guest chosen. Your code under `#if GTK` and
`#if WINUI` is completed on the Mac.

StateUI's own suites run in a guest too:
[Tests on another machine](../internals/development.md#on-another-machine).
