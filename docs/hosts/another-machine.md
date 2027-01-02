# Working on another machine

The machine you write on need not be the one the application runs on. From a
Linux laptop you can run it on a Windows PC of your network, or on an iPhone
attached to a Mac in the next room. The project stays with you: it is copied to
the other machine, built there, and what the application prints comes back.

Install the service on the other machine. Run the remaining commands in
your application's folder on the computer where you write the code.
The examples use a Windows PC named `office` and a Mac named `studio`.

| You want to | Write |
| --- | --- |
| let a machine be used | on it: `stateui service install --listen 0.0.0.0:7979` |
| pair your project with it | `stateui remote add office 192.168.1.20:7979 --code 482913` |
| see the machines paired | `stateui remote list` |
| run on the Windows desktop | `stateui run --host winui --device office` |
| run on a phone connected to the Mac | `stateui run --host uikit --machine studio --device "My iPhone"` |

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

Choose a name for the machine and substitute its address and current
pairing code. Repeat for each machine you want to use.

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

The manifest stores the name, address and machine identity. Share that
file with your team. Each teammate can now find `office` in
`stateui remote list` and pair by name with a **fresh** code from
`stateui service status` on that machine.

```bash
stateui remote add office --code 731604
```

Another machine answering at that address is refused.

## Running there

For a desktop application, use the machine's name as `--device`.

```bash
stateui doctor --host winui --device office
stateui run --host winui --device office
stateui package --host winui --device office
```

`doctor` says whether the machine answers and what it lacks. Ctrl+C stops the
application there. A package is brought back to your project's `artifacts`. In
VS Code, **StateUI: Select Machine** chooses it
([The machine](../editors/VSCode/README.md#the-machine)).

**To debug a desktop application there**, press F5 in VS Code or ask the
tool for the LLDB connection details.

```bash
stateui run --host winui --device office --debugger
```

A breakpoint in your own copy of the sources stops it. The debugger goes
through the same service: no other port is opened.

## A device of another machine

To run on an iPhone, iPad, simulator, Android device, emulator or browser
on a paired Mac, pass the Mac's name to `--machine` and the destination
to `--device`. You can also use a browser on a paired Linux machine.
Windows offers its own desktop only.

```bash
stateui devices --host uikit
stateui run --host uikit --machine studio --device "iPhone 18 Pro"
```

Use the terminal for these remote devices and omit `--debugger`. Remote
debugging in VS Code is available for desktop applications.
