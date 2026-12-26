// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what is pressed and switched.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let actionGuides: [Guide] = [
        (ButtonContract.self, #"""
            ## What it does

            A button is made of its words and its action. An action that awaits says with `policy:` what another press does while it
            still runs:

            ```swift
            struct Draft: View {
                @State private var name = "Report"
                @State private var saves = 0

                var body: some View {
                    VStack {
                        Button("Clear") { name = "" }
                        Button("Save", policy: .ignoreWhileRunning, action: save)
                            .isEnabled(!name.isEmpty)
                        Text("Saved \(saves) times")
                    }
                }

                private func save() async throws {
                    try await Task.sleep(for: .seconds(1))
                    saves += 1
                }
            }
            ```

            | `policy:` | A press while the last one still runs |
            | --- | --- |
            | `.ignoreWhileRunning` | does nothing: a save, a payment |
            | `.cancelPrevious` | ends the earlier run and starts again: a search |
            | `.waitForPrevious` | runs after it |
            | `.runConcurrently` | runs beside it |

            ## What it shows

            Its words, given in its initializer as text or as a state, `Button($title) { … }`. For a picture beside them write a
            [Label](Label.md); `.shows(.iconOnly)` leaves the picture alone, and the words still name the button to a screen reader:

            ```swift
            @State var starred = false

            HStack {
                Button {
                    starred.toggle()
                } label: {
                    Label(starred ? "Starred" : "Star", icon: .star)
                }

                Button {
                    starred = false
                } label: {
                    Label("Remove the star", icon: .delete).iconSize(16)
                }
                .shows(.iconOnly)
            }
            .spacing(12)
            ```

            A row or a card that is pressed whole takes `content:`, views of your own that only show. The words stay the button's
            name, and a control in the content is left out:

            ```swift
            @State var opened = 0

            Button("My account") {
                opened += 1
            } content: {
                HStack {
                    VStack {
                        Text("My account")
                        Text("Opened \(opened) times").font(.caption)
                    }
                    Spacer()
                    Image(.forward)
                }
            }
            ```

            ## What it stands for

            `.role(_:)` says what a button is in its window, and the platform gives it the look and the key:

            ```swift
            @State var said = ""

            HStack {
                Button("Cancel") { said = "canceled" }
                    .role(.cancel)
                Button("Delete") { said = "deleted" }
                    .role(.destructive)
                Button("Save") { said = "saved" }
                    .role(.primary)
            }
            .spacing(8)
            ```

            `.primary` is the window's main action, filled in the accent and pressed by Return; `.cancel` is pressed by Escape;
            `.destructive` wears the platform's color for losing something. Any button takes a key of its own,
            `.keyboardShortcut("s")`: Command on Apple's platforms, Control elsewhere.

            ## Its look

            Unsaid, a button is the platform's own. `.background`, `.textColor`, `.padding`, `.shape`, `.stroke` and `.lineWidth`
            draw its box, and `.controlState` says what changes while it is pressed, hovered or disabled. A style says it once for
            every button, or for those wearing a key:

            ```swift
            extension StyleKey where Target == Button {
                static let pill = StyleKey("Pill")
            }

            @MainActor
            enum ButtonStyles {
                static var sheet: StyleSheet {
                    StyleSheet {
                        Style<Button>(.pill)
                            .background(.steelBlue)
                            .textColor(.white)
                            .shape(.capsule)
                            .padding(horizontal: 18, vertical: 8)
                            .controlState(.pressed) { $0.opacity(0.75) }
                            .controlState(.disabled) { $0.opacity(0.4) }
                    }
                }
            }

            struct Join: View {
                @State private var joined = false

                var body: some View {
                    Button("Join") { joined = true }
                        .style(.pill)
                }
            }
            ```

            ## With a menu, in a menu, on a bar

            `.menu` adds an arrow with more commands beside the button's own action. A button that only opens a menu is a
            [Menu](ButtonMenu.md):

            ```swift
            @State var last = ""

            Button("Save") { last = "saved" }
                .menu {
                    Button("Save as…") { last = "saved as" }
                    Button("Export") { last = "exported" }
                }
            ```

            The same button written in `.contextMenu { }` or `.menuBar { }` is a menu's command, and in `.toolbar { }` a bar's action.
            Its action, words, picture and shortcut go with it; its box and its content stay behind:

            ```swift
            struct Note: View {
                @State private var pinned = false

                private var pin: Button {
                    Button {
                        pinned.toggle()
                    } label: {
                        Label(pinned ? "Unpin" : "Pin", icon: .star)
                    }
                }

                var body: some View {
                    Text(pinned ? "Pinned" : "A note")
                        .contextMenu { pin }
                        .toolbar { pin }
                }
            }
            ```

            ## Choose something else for

            | You want | Write |
            | --- | --- |
            | to open an address | a [Link](Link.md) |
            | a setting that stays on or off | a [Toggle](Toggle.md) |
            | one of several values | a [Picker](Picker.md) |
            | a whole row of a list that opens | the list's `.onItemActivated` ([ItemsView](ItemsView.md)) |

            ## Where platforms differ

            - A phone's button takes no keyboard focus.
            - A Mac places the picture at its own distance from the words, whatever `iconSpacing` says.
            - Android's way out, `.cancel`, looks as an ordinary button.
            """#),

        (ToggleContract.self, #"""
            ## The setting

            A toggle turns a `Bool` over. The words come first and are the control's: a press on them turns it, and a screen reader
            says them:

            ```swift
            @State var wifi = true

            VStack {
                Toggle("Wi-Fi", isOn: $wifi)
                Text(wifi ? "Connected" : "Off")
            }
            ```

            With no words of its own beside a text of yours, name it for a screen reader:

            ```swift
            @State var wifi = true

            HStack {
                Text("Wi-Fi")
                Spacer()
                Toggle($wifi).accessibilityLabel("Wi-Fi")
            }
            ```

            A toggle given a plain value, `Toggle("Wi-Fi", isOn: true)`, shows it and keeps nothing: hear the user with `.onToggled`.

            ## The form

            | `.kind(_:)` | Looks as | Choose it for |
            | --- | --- | --- |
            | `.automatic`, unless said | the check box on the Mac and the Web, the switch elsewhere | a setting, in the platform's own way |
            | `.switch` | a switch that slides | a setting that works at once |
            | `.checkbox` | a box that is ticked | a form answered as a whole |
            | `.button` | a button that stays pressed | a tool: bold, mute, a panel |

            ```swift
            @State var agreed = false
            @State var bold = false

            VStack {
                Toggle("I agree to the terms", isOn: $agreed)
                    .kind(.checkbox)
                Toggle("Bold", isOn: $bold)
                    .kind(.button)
            }
            .spacing(12)
            ```

            ## A picture

            A toggle's button, a menu and a bar show a picture; a switch and a check box show words alone. Another picture for off
            is a label that reads the state:

            ```swift
            @State var locked = false

            Toggle(isOn: $locked) {
                Label("Lock", icon: locked ? .lock : .unlock)
            }
            .kind(.button)
            .shows(.iconOnly)
            ```

            `.shows(.iconOnly)` leaves the picture alone; on a switch or a box it hides the words. They still name the toggle to a
            screen reader, which says the state itself - "Lock, on". So keep the words of a toggle the same in both states: they
            name what is set. Words that say what a press will do, "Play" and then "Stop", belong to a [Button](Button.md), which has
            no state to say beside them:

            ```swift
            @State var playing = false

            Button {
                playing.toggle()
            } label: {
                playing ? Label("Stop", icon: .pause) : Label("Play", icon: .play)
            }
            ```

            ## Hearing the user

            The state is written before `.onToggled` runs, and it hears the user alone: a write of the application's says nothing.

            ```swift
            @State var sync = false
            @State var turns = 0

            Toggle("Sync", isOn: $sync)
                .onToggled { on in
                    turns += 1
                    if turns > 3 { sync = !on }
                }
            ```

            A handler that puts the value back is followed at once. A setting worked out from another value goes back by the
            conversion's `back:`; without one the toggle shows the value and cannot be turned:

            ```swift
            @State var limit = 0.0

            VStack {
                Toggle("Limit the size", isOn: $limit.convert { $0 > 0 } back: { $0 ? 10 : 0 })
                Text(limit > 0 ? "At most \(Int(limit)) MB" : "Any size")
            }
            ```

            ## Its look

            `.tint` colors it while it is on, where the platform's control takes a color, and `.controlState(.on)` and `.off` say
            the rest. A toggle's button takes a box as a button does:

            ```swift
            @State var locked = false

            Toggle(isOn: $locked) {
                Label("Lock", icon: locked ? .lock : .unlock).iconSize(16)
            }
            .kind(.button)
            .background(.transparent)
            .shape(.roundedRectangle(6))
            .controlState(.on) { $0.background(.accent.opacity(0.2)) }
            ```

            ## In a menu and on a bar

            The same toggle is a menu's entry with a check, and a bar's two-state button:

            ```swift
            struct Drawing: View {
                @State private var ruler = false

                var body: some View {
                    Text(ruler ? "Ruler shown" : "No ruler")
                        .contextMenu {
                            Toggle("Show ruler", isOn: $ruler)
                        }
                        .toolbar {
                            Toggle(isOn: $ruler) { Label("Ruler", icon: .edit) }
                        }
                }
            }
            ```

            ## Where platforms differ

            - A Mac's switch keeps the accent color the user chose; its check box takes a tint. Android's switch and toggle button
              take none, its check box does.
            - A box, a border and a picture are for `.button` alone: a switch and a check box draw themselves, and the log says what
              was left out.
            """#),

        (ButtonMenuContract.self, #"""
            ## A button that opens a menu

            `Menu` in content is a button whose press opens its entries. Written on a menu bar or in another menu it is a menu there
            ([Menu](Menu.md)); the entries are the same:

            ```swift
            @State var order = "Name"

            Menu("Sort by \(order)") {
                Button("Name") { order = "Name" }
                Button("Date") { order = "Date" }
                Separator()
                Menu("More") {
                    Button("Size") { order = "Size" }
                }
            }
            ```

            An arrow says that a menu opens. `.showsMenuArrow(false)` takes it away, for a picture that says it by itself:

            ```swift
            @State var said = ""

            Menu {
                Button("Rename") { said = "rename" }
                Button("Delete") { said = "delete" }.role(.destructive)
            } label: {
                Label("More", icon: .more)
            }
            .shows(.iconOnly)
            .showsMenuArrow(false)
            ```

            ## A button with an action and a menu

            `.menu` on a `Button` splits it: its press is its own action, and the arrow beside it opens the entries.

            ```swift
            @State var said = ""

            Button("Send") { said = "sent" }
                .menu {
                    Button("Send later") { said = "scheduled" }
                    Button("Save as draft") { said = "draft" }
                }
            ```

            ## What stands in it

            A `Button`, a `Link`, a `Toggle` with its check, a `Picker` whose values are a group, a `Text` heading the entries after
            it, a `Separator` and another `Menu`. Nothing else compiles.

            ```swift
            @State var wraps = true
            @State var size = "Medium"

            Menu("View") {
                Toggle("Wrap lines", isOn: $wraps)
                Separator()
                Text("Text size")
                Picker(["Small", "Medium", "Large"], selection: $size)
            }
            ```

            A choice of one value that should always be in sight is a [Picker](Picker.md) among views, not a menu.
            """#),

        (ControlContentContract.self, #"""
            ## When to write it

            `content:` is views of your own in a button, a toggle or a link in place of its words: a card, a row with two lines,
            a preview. The control stays one control, with its action, its press and its name.

            ```swift
            struct PlanCard: View {
                @State private var chosen = false

                var body: some View {
                    Toggle("Team plan", isOn: $chosen) {
                        VStack {
                            Text("Team").font(.headline)
                            Text("Up to 20 people").font(.caption)
                        }
                        .padding(12)
                    }
                    .kind(.button)
                }
            }
            ```

            The words before it, "Team plan", are what a screen reader says and what a menu or a bar shows, where the content is not
            made. What the content shows beyond them - a value chosen - a screen reader hears by `.accessibilityValue`.

            ## What it holds

            Views that only show: words, pictures, shapes and the layouts around them. A control, a view hearing a gesture and
            selectable words are left out, and the log names them.

            A part of it can follow the control's state, with nothing made again:

            ```swift
            @State var opened = 0

            Button("Details") {
                opened += 1
            } content: {
                HStack {
                    Text("Details")
                    Spacer()
                    Image(.forward)
                        .controlState(.pressed, of: Button.self) { $0.opacity(0.4) }
                }
            }
            ```

            | On | A part may follow |
            | --- | --- |
            | a `Button` | `.pressed`, `.hovered`, `.disabled` |
            | a `Toggle` | `.on`, `.off`, `.hovered`, `.disabled`; never a press, which no platform reports of a toggle |

            - A button's first closure is always its action: views written there show nothing.
            - Words from a state go into a text of the same state: `Button($title, action: open) { Text($title) }`.
            - A toggle made without words takes no content. A link's color and underline are its content's own.

            For words with a picture beside them write a [Label](Label.md) in `label:` instead: every platform then places it its own way, in a
            menu and on a bar too.
            """#),
    ]
}
