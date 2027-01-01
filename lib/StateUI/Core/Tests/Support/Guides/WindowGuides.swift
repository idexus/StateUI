// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of the application, its scenes and windows.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let windowGuides: [Guide] = [
        (ApplicationContract.self, #"""
            ## The smallest application

            ```swift
            struct NotesApp: Application {
                var body: some Scene {
                    WindowGroup { Text("Hello") }
                }
            }
            ```

            The body lists scenes; a `WindowGroup` written there is one by itself. What is set before the first view goes into `init`:

            ```swift
            struct Home: View { var body: some View { Text("Home") } }

            struct ShopApp: Application {
                @Environment(\.application) private var application

                init() {
                    application.styles = StyleSheet { Style<Text>().font(.size(15)) }
                    application.motionLaw = .spring(response: .milliseconds(300))
                }

                var body: some Scene {
                    WindowGroup { Home() }
                }
            }
            ```

            ## What it answers and does

            Any view reads the running application from the environment:

            ```swift
            struct About: View {
                @Environment(\.application) private var application
                @Environment(\.window) private var window
                @State private var said = ""

                var body: some View {
                    VStack {
                        Text("\(application.info.name) \(application.info.version)")
                        Picker([nil, .light, .dark], selection: application.$theme) { theme in
                            theme.map { "\($0)" } ?? "As the system"
                        }
                        Button("Website", policy: .ignoreWhileRunning) {
                            _ = try await application.launch("https://example.com")
                        }
                        Button("Delete everything", policy: .ignoreWhileRunning) {
                            said = try await window.confirm("Delete everything?") ? "Deleted" : "Kept"
                        }
                        Text(said)
                    }
                    .spacing(8)
                }
            }
            ```

            | You want | Write |
            | --- | --- |
            | to tell or to ask the user | `window.alert`, `window.confirm`, `window.prompt`, `window.chooseAction` |
            | a file the user chooses, or saves | `window.openFile`, `window.saveFile` |
            | to share words or an address | `window.share(text:)` |
            | the clipboard | `application.clipboard` |
            | the time, the day, a zone's distance | `application.clock` |
            | another window | `application.openWindow(.kind)` ([Scene](Scene.md)) |
            | light or dark, whatever the user chose | `application.theme = .dark` |

            Each of them, with its answers and its errors, is in [Asking the platform](../interface/asking-the-platform.md) and
            [Applications and sessions](../interface/application-and-sessions.md).
            """#),

        (SceneContract.self, #"""
            ## Windows that share something

            A scene is a set of windows and the state they share. An application whose windows share nothing writes a `WindowGroup` in
            its own body and no scene.

            ```swift
            extension WindowKind where Value == Void {
                static let inspector = WindowKind("notes.inspector")
            }

            extension WindowKind where Value == Int {
                static let note = WindowKind("notes.note")
            }

            @MainActor
            final class Notebook {
                @State var titles = [10: "Groceries", 20: "Trip"]
            }

            struct NotesScene: Scene {
                @State private var notebook = Notebook()

                var body: some Scene {
                    WindowGroup { NoteList() }
                        .environment(notebook)
                    WindowGroup(.note) { $number in NoteWindow(number: number) }
                        .environment(notebook)
                    Window(.inspector) { Text("Inspector") }
                        .floatsOnTop(true)
                }
            }

            struct NoteList: View {
                @Environment(\.application) private var application
                @Environment private var notebook: Notebook

                var body: some View {
                    VStack {
                        ForEach(notebook.titles.keys.sorted()) { number in
                            Button(notebook.titles[number] ?? "", policy: .ignoreWhileRunning) {
                                try await application.openWindow(.note, value: number)
                            }
                        }
                    }
                }
            }

            struct NoteWindow: View {
                let number: Int
                @Environment private var notebook: Notebook

                var body: some View {
                    Text(notebook.titles[number] ?? "This note is gone.")
                        .pageTitle(notebook.titles[number] ?? "")
                }
            }
            ```

            A window comes back at the next launch by its value, so the value names the note itself, 10 or 20, and never its place
            in a list ([restoration](../interface/application-and-sessions.md#restoration)).

            | Written | Makes |
            | --- | --- |
            | `WindowGroup { … }` | the window launch opens, and one more for *File ▸ New Window*; one in the application |
            | `WindowGroup(.kind) { … }` | as many windows of a kind as are opened |
            | `WindowGroup(.kind) { $value in … }` | one window for each value |
            | `Window(.kind) { … }` | one window |

            ## What is whose

            | State of | Lives as long as | Seen by |
            | --- | --- | --- |
            | a view | the view | its window |
            | a scene | a window of the scene is open | every window of the scene |
            | the application | the application runs | everything |

            `@State(sceneKey:)` keeps a value with the scene until the next launch. An object goes to the windows by
            `.environment(_:)`. An About window is a scene of its own: `Window(.about) { … }` in the application's body.

            ## Where platforms differ

            - A desktop and an iPad open more windows. A phone, an Android tablet and a browser show one: `openWindow` throws
              `WindowError.unsupported` there, so offer the same thing as a page.
            - `.floatsOnTop` is the Mac's and Windows'; `.hidesWhenInactive` a desktop's.
            """#),

        (WindowContract.self, #"""
            ## The window a view is in

            A window is declared in a [Scene](Scene.md); a view in it reads its session and writes to it:

            ```swift
            struct Editor: View {
                @Environment(\.window) private var window
                @State private var text = ""

                var body: some View {
                    TextEditor($text)
                        .pageTitle("Draft")
                        .onCreated {
                            window.width = 900
                            window.height = 640
                            window.minimumWidth = 480
                        }
                        .onChanged(window.phase) { _, phase in
                            if phase == .background { print("save the draft") }
                        }
                }
            }
            ```

            | Of the window | Is |
            | --- | --- |
            | `title` | its name while the page shown has none |
            | `x`, `y`, `width`, `height` | where it is and how large; nil leaves it to the user and the platform |
            | `minimumWidth` … `maximumHeight` | how far the user may size it |
            | `background` | what it is made of behind its pages: a color, a blur of the desktop |
            | `phase` | `.active` in use, `.inactive` in sight, `.background` out of sight: save there |
            | `close()` | closes it |

            `width` and `height` are the room for the content, without the title bar and the toolbar. Each value is a request of
            its own: writing one leaves the others as the user has them, and `nil` gives it back to the user and the platform. An
            equal minimum and maximum make a size that cannot be changed; a minimum wins over a smaller maximum. A maximum bounds
            maximizing too, and a Mac's window that has one takes no full screen.

            | Request | Honored on |
            | --- | --- |
            | `width`, `height`, `minimumWidth`, `minimumHeight` | Mac, Windows, GNOME |
            | `x`, `y`, `maximumWidth`, `maximumHeight`, `isMaximizable`, `isMinimizable` | Mac, Windows |

            `x` and `y` count from the top left corner of the screen's work area. A background can differ by theme: in
            `Material(light: nil, dark: .blur(.thick))` the nil half keeps the platform's own window.

            ## Asking before it closes

            The page answers whether its window may close:

            ```swift
            struct Draft: View {
                @Environment(\.window) private var window
                @State private var text = ""
                @State private var saved = ""

                var body: some View {
                    TextEditor($text)
                        .onWindowCloseRequested {
                            guard text != saved else { return true }
                            return try await window.confirm("Discard the changes?", accept: "Discard", cancel: "Keep editing")
                        }
                }
            }
            ```

            ## Where platforms differ

            - A place and a size are a desktop's: iPadOS, Android and a browser size their windows themselves, and GNOME places them.
            - An iPad's window swiped away and a browser's tab close without asking. Keep what must survive in
              `@State(sceneKey:)`.
            - The desktop shows through a window's blur on a Mac and on Windows; elsewhere the blur shows its color.
            """#),
    ]
}
