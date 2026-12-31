# Working on another machine

The machine you write on need not be the one the application runs on. From a
Linux laptop you can run it on a Windows PC of your network, or on an iPhone
attached to a Mac in the next room. The project stays with you: it is copied to
the other machine, built there, and what the application prints comes back.

| You want to | Write |
| --- | --- |
| let a machine be used | on it: `stateui service install --listen 0.0.0.0:7979` |
| pair your project with it | `stateui remote add office 192.168.1.20:7979 --code 482913` |
| see the machines paired | `stateui remote list` |
| run there | `stateui run --project apps/Notes --host winui --device office` |
| run on a phone attached there | `stateui run --project apps/Notes --host uikit --machine studio --device "My iPhone"` |

A Mac's own Parallels guests need none of this to run an application:
[Every host from one Mac](every-host-from-a-mac.md).

## The other machine

It needs what its host needs - [AppKit](appkit.md#requirements),
[UIKit](uikit.md#requirements), [Android](android.md#requirements),
[WinUI](winui.md#requirements), [GTK](gtk.md#requirements) or
[Web](web.md#requirements) - a user logged in to its desktop, and `stateui` of
the same release as yours. On it, once:

```bash
stateui service install --listen 0.0.0.0:7979
stateui service status
```

The service starts with that user's session from then on. `status` says where
it listens and the pairing code it shows: six digits, good for ten minutes and
for one machine. On Windows, `install` opens the port in the firewall to your
own network alone, and Windows asks you to allow it.

## Pairing the project

In the project, with a name of your choice and the code the other machine
shows:

```bash
stateui remote add office 192.168.1.20:7979 --code 482913
stateui remote list
```

`list` also says whether each machine answers. The pairing is kept in the
project's `.stateui/remotes.json`, out of git and readable by you alone.
`stateui remote remove office` forgets it.

### For everyone on the project

Declare a machine the whole team uses in the project's manifest:

```bash
stateui remote declare office
```

It writes the name, the address and the machine's identity, and no secret. Each
clone then sees the machine in `stateui remote list`, and everyone pairs once,
by the name alone:

```bash
stateui remote add office --code 482913
```

Another machine answering at that address is refused.

## Running there

A machine paired is named as a device is:

```bash
stateui doctor --host winui --device office
stateui run --project apps/Notes --host winui --device office
stateui package --project apps/Notes --host winui --device office
```

`doctor` says whether the machine answers and what it lacks. Ctrl+C stops the
application there. A package is brought back to your project's `artifacts`. In
VS Code, **StateUI: Select Machine** chooses it
([The machine](../editors/VSCode/README.md#the-machine)).

**To debug a desktop application there**, press F5 in VS Code, or have the
terminal say the LLDB commands:

```bash
stateui run --project apps/Notes --host gtk --device ubuntu-box --debugger
```

A breakpoint in your own copy of the sources stops it. The debugger goes
through the same service: no other port is opened.

## A device of another machine

A machine paired offers what it can build for: a Mac its iPhones, iPads,
simulators, Android devices, emulators and browsers, and a Linux machine its
browsers. A Windows machine offers its own desktop alone. `--machine` names the
machine, `--device` what is on it:

```bash
stateui devices --host uikit
stateui run --project apps/Notes --host uikit --machine studio --device "iPhone 18 Pro"
```

- A run there takes no `--debugger`: that is for desktop applications.
- VS Code offers the devices of your own machine alone, so use the terminal.
