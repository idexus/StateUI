// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a view says of the page it stands on: written on the view a page shows - a window's, a stack's root or
// destination, a tab, a sheet - and said by that page. Written deeper, it is complained about and says nothing.
// Design: docs/design/views/pages.md#what-a-view-says-of-its-page

extension View {
    /// What the page is called: the bar's title while it is on top, a tab's caption, and the window's title where a
    /// platform takes one from the page.
    ///
    ///     SettingsPage().pageTitle("Settings")
    public func pageTitle(_ value: String) -> Modified {
        pageSays { $0.setValue(PageElementContract.title, value) }
    }

    /// The page's title from a state, `$x`: the host follows it, and no view is rebuilt for it.
    public func pageTitle(_ state: Binding<String>) -> Modified {
        pageSays { $0.words(PageElementContract.title, by: state) }
    }

    /// The picture that stands for the page: a tab's icon, and the mark beside the title of a sidebar's page, which
    /// names the application.
    ///
    ///     NotesPage().pageTitle("Notes").pageIcon("notes.png")
    public func pageIcon(_ value: ImageSource) -> Modified {
        pageSays { $0.setValue(IconElementContract.icon, value) }
    }

    /// What the whole page is made of behind what it shows, also where the view it shows does not reach. Written on
    /// an arrangement, it is what each of its pages that says none stands on.
    public func pageBackground(_ value: Material) -> Modified {
        pageSays { $0.setValue(BackgroundElementContract.background, value) }
    }

    /// The page's background in one color.
    public func pageBackground(_ value: Color) -> Modified {
        pageBackground(.color(value))
    }

    /// The page's background in a gradient.
    public func pageBackground(_ value: Brush) -> Modified {
        pageBackground(.gradient(value))
    }

    /// The page's background from a state, `$x`: the host animates its color to each new value.
    public func pageBackground(_ state: Binding<Color>) -> Modified {
        pageSays { $0.twin(BackgroundElementContract.background, carrying: state) }
    }

    /// The page's background from a material state, `$x`: the host shows each
    /// new material as it stands.
    public func pageBackground(_ state: Binding<Material>) -> Modified {
        pageSays { $0.twin(BackgroundElementContract.background, by: state) }
    }

    /// Whether the navigation bar shows while the page is on top of its stack.
    public func showsNavigationBar(_ value: Bool) -> Modified {
        pageSays { $0.setValue(PageContract.showsNavigationBar, value) }
    }

    /// Whether the navigation bar shows, from a state, `$x`.
    public func showsNavigationBar(_ state: Binding<Bool>) -> Modified {
        pageSays { $0.twin(PageContract.showsNavigationBar, by: state) }
    }

    /// Whether the page shows its title - false for a page whose own content names it: the title still names the
    /// window and the way back, and stands on no bar and over no content.
    ///
    ///     HomePage().pageTitle("Home").showsTitle(false)
    public func showsTitle(_ value: Bool) -> Modified {
        pageSays { $0.setValue(PageContract.showsTitle, value) }
    }

    /// Whether the page shows its title, from a state, `$x`.
    public func showsTitle(_ state: Binding<Bool>) -> Modified {
        pageSays { $0.twin(PageContract.showsTitle, by: state) }
    }

    /// Where the page's title stands on its bar: `.start` right after the way back and the sidebar's toggle, the
    /// actions at the bar's other edge, on every platform; `.automatic` where the platform stands it. A view in the
    /// title's place stands there too.
    ///
    ///     NotesPage().pageTitle("Notes").pageTitlePosition(.start)
    public func pageTitlePosition(_ value: TitlePosition) -> Modified {
        pageSays { $0.setValue(PageContract.titlePosition, value) }
    }

    /// Where the page's title stands on its bar, from a state, `$x`.
    public func pageTitlePosition(_ state: Binding<TitlePosition>) -> Modified {
        pageSays { $0.twin(PageContract.titlePosition, by: state) }
    }

    /// Whether the way back is offered while the page is on top - false for a page the user must finish rather than
    /// leave. It controls the stack's own back affordances, not every system way of leaving.
    public func showsBackButton(_ value: Bool) -> Modified {
        pageSays { $0.setValue(PageContract.showsBackButton, value) }
    }

    /// Whether the way back is offered, from a state, `$x`.
    public func showsBackButton(_ state: Binding<Bool>) -> Modified {
        pageSays { $0.twin(PageContract.showsBackButton, by: state) }
    }

    /// Whether the bar over the page, where its stack stands in a sheet, offers a button closing the sheet - false
    /// for a page the user must finish rather than leave. Escape and the system's way back close the sheet all the
    /// same.
    ///
    ///     SettingsForm().pageTitle("Settings").showsCloseButton(false)
    public func showsCloseButton(_ value: Bool) -> Modified {
        pageSays { $0.setValue(PageContract.showsCloseButton, value) }
    }

    /// Whether the bar offers the sheet's close button, from a state, `$x`.
    public func showsCloseButton(_ state: Binding<Bool>) -> Modified {
        pageSays { $0.twin(PageContract.showsCloseButton, by: state) }
    }

    /// What the back button reads while the page ABOVE this one is on top - written on the page the user would go
    /// back to. A host whose back affordance has no words leaves it out.
    public func backButtonTitle(_ value: String) -> Modified {
        pageSays { $0.setValue(PageContract.backButtonTitle, value) }
    }

    /// The back button's words from a state, `$x`.
    public func backButtonTitle(_ state: Binding<String>) -> Modified {
        pageSays { $0.words(PageContract.backButtonTitle, by: state) }
    }

    /// Runs as the page comes on screen - on every arrival, coming back from a pushed page included.
    public func onAppearing(_ handler: @escaping @MainActor () throws -> Void) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.appearing, handler) } }
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onAppearing(policy: GatePolicy, _ handler: @escaping EventHandler) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.appearing, policy: policy, handler) } }
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onAppearing(gate: Gate, _ handler: @escaping EventHandler) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.appearing, gate: gate, handler) } }
    }

    /// Runs as the page leaves the screen - covered, left, or another tab selected.
    public func onDisappearing(_ handler: @escaping @MainActor () throws -> Void) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.disappearing, handler) } }
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onDisappearing(policy: GatePolicy, _ handler: @escaping EventHandler) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.disappearing, policy: policy, handler) } }
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onDisappearing(gate: Gate, _ handler: @escaping EventHandler) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.disappearing, gate: gate, handler) } }
    }

    /// Runs when a link is opened into the application - one the user chose elsewhere, of a scheme the
    /// application's head registers - and gives it to the window the page this view stands on stands in: its
    /// address. Said of the page, as its title is: on a view the page shows, or on an arrangement where a page
    /// stands.
    ///
    ///     NavigationStack($path) { NotesPage() } destination: { NotePage($0) }
    ///         .onLinkOpened { address in path = Route.path(for: address) }
    ///
    /// The handler writes the view's own state, and its scene's through a binding. Every page and arrangement of
    /// the window that hears links hears the same one, the outermost first.
    public func onLinkOpened(_ handler: @escaping @MainActor (String) throws -> Void) -> Modified {
        pageSays { $0.modified { $0.addHandler(OpenedLinkElementContract.linkOpened, handler) } }
    }

    /// The same, with a handler that awaits - a sign-in finished in a browser exchanging its code: its `policy`
    /// says what a link does when it comes again while a run is under way.
    public func onLinkOpened(policy: GatePolicy, _ handler: @escaping ValueEventHandler<String>) -> Modified {
        pageSays { $0.modified { $0.addHandler(OpenedLinkElementContract.linkOpened, policy: policy, handler) } }
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onLinkOpened(gate: Gate, _ handler: @escaping ValueEventHandler<String>) -> Modified {
        pageSays { $0.modified { $0.addHandler(OpenedLinkElementContract.linkOpened, gate: gate, handler) } }
    }

    /// Asks, before the window the page this view stands on stands in closes, whether it may: `true` closes it,
    /// `false` keeps it open with everything in it as it stands. Its user's request - the close button, the
    /// system's Back - and a program's `close()` ask alike, and requests made while it answers share the one
    /// answer. Said of the page, as its title is: on a view the page shows, or on an arrangement where a page
    /// stands.
    ///
    ///     .onWindowCloseRequested {
    ///         guard draft.isChanged else { return true }
    ///         return try await window.confirm("Discard the changes?")
    ///     }
    ///
    /// Every page and arrangement of the window that is asked answers, the outermost first, and the first that
    /// refuses ends the asking. A refused `close()` throws `WindowError.closeRefused`; a handler that throws
    /// keeps the window open, its error reported as any handler's. A window closed where nothing can be asked
    /// first - a scene swiped away, a browser's tab, the application quitting - is not asked.
    public func onWindowCloseRequested(_ decide: @escaping @MainActor () async throws -> Bool) -> Modified {
        pageSays {
            $0.modified {
                $0.addHandler(WindowCloseElementContract.windowCloseRequested, policy: .runConcurrently) {
                    let question = CloseQuestion.current
                    question?.heard(try await decide())
                }
            }
        }
    }

    /// Runs once navigation has arrived at the page. Only navigation says it; `onAppearing` answers any showing.
    public func onNavigatedTo(_ handler: @escaping @MainActor () throws -> Void) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.navigatedTo, handler) } }
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onNavigatedTo(policy: GatePolicy, _ handler: @escaping EventHandler) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.navigatedTo, policy: policy, handler) } }
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onNavigatedTo(gate: Gate, _ handler: @escaping EventHandler) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.navigatedTo, gate: gate, handler) } }
    }

    /// Runs as navigation is about to leave the page, while it is still on screen.
    public func onNavigatingFrom(_ handler: @escaping @MainActor () throws -> Void) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.navigatingFrom, handler) } }
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onNavigatingFrom(policy: GatePolicy, _ handler: @escaping EventHandler) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.navigatingFrom, policy: policy, handler) } }
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onNavigatingFrom(gate: Gate, _ handler: @escaping EventHandler) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.navigatingFrom, gate: gate, handler) } }
    }

    /// Runs once navigation has left the page, its destination on screen.
    public func onNavigatedFrom(_ handler: @escaping @MainActor () throws -> Void) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.navigatedFrom, handler) } }
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onNavigatedFrom(policy: GatePolicy, _ handler: @escaping EventHandler) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.navigatedFrom, policy: policy, handler) } }
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onNavigatedFrom(gate: Gate, _ handler: @escaping EventHandler) -> Modified {
        pageSays { $0.modified { $0.addHandler(PageContract.navigatedFrom, gate: gate, handler) } }
    }
}
