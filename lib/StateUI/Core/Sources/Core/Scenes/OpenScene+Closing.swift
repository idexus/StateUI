// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What stands between a request to close and the close: the windows' pages are asked, each window once for every
// request made while its pages answer, and what was asked to close closes in one step or not at all.
// Design: docs/design/core/scenes.md#a-close-that-is-asked

extension OpenScene {
    /// Closes the windows `keys` once the pages of each agree - asked in the order given, the first refusal ending
    /// the asking - in one step, the scene ending with its last. Where none is asked they close before this
    /// returns, to a caller that never suspended.
    ///
    /// - Throws: `WindowError.closeRefused` where a page refused, its answer never came, or the request came from
    ///   inside the answer it would wait for: nothing closed.
    func close(_ keys: [String]) async throws {
        guard keys.contains(where: { closeQuestions[$0] != nil || !asked(in: $0).isEmpty }) else {
            return remove(keys)
        }

        guard !CloseQuestion.answers(for: keys, of: self) else {
            complain("A window was asked to close from inside its own answer to `onWindowCloseRequested`, which "
                + "would wait for itself: it was refused. Answer `true` to close the window.")
            throw WindowError.closeRefused
        }

        // Outside every run: the asking outlives the run that asked first, and what agrees closes whoever waits.
        askings += 1
        let closing = HandlerRun.$current.withValue(nil) {
            Task { @MainActor in await self.asking(keys) }
        }
        guard await closing.value else { throw WindowError.closeRefused }
    }

    /// The user asks to close the window `key`, a page of which is asked first: it closes once its pages agree,
    /// hearing that it is going first, as a window its user closes does.
    func userAsksToClose(key: String) {
        guard windows.contains(where: { $0.key == key }) else { return }

        askings += 1
        HandlerRun.$current.withValue(nil) {
            _ = Task { @MainActor in await self.asking([key], byUser: true) }
        }
    }

    /// Asks each of `keys` still open, and closes them all where all agreed; false where one refused. Counted from
    /// the request, so whoever waits for it sees it under way before its task begins.
    private func asking(_ keys: [String], byUser: Bool = false) async -> Bool {
        defer { askings -= 1 }
        for key in keys where holds(key) {
            guard await consent(toClose: key) else { return false }
        }

        // A scene that ended while its pages answered is closed, as asked.
        guard OpenScenes.shared.openScene(id: id) === self else { return true }

        if byUser {
            for key in keys where holds(key) { windowSession(key).phase = .background }
        }
        remove(keys)
        return true
    }

    /// The one answer of the pages of window `key` for every request made while they give it.
    private func consent(toClose key: String) async -> Bool {
        if let answering = closeQuestions[key] { return await answering.value }

        let asked = asked(in: key)
        guard !asked.isEmpty else { return true }

        let answering = Task { @MainActor in await self.ask(asked, toClose: key) }
        closeQuestions[key] = answering
        return await answering.value
    }

    /// Asks the visible pages of window `key`, each one's answers one after another as written:
    /// false at the first that refuses or never answers - its handler threw, its run was superseded - and where some of a
    /// page's answers came or went as one was given. A page whose answers all went with the one that agreed is asked no
    /// more, nor is a window that went meanwhile.
    private func ask(_ asked: [EventHandlers], toClose key: String) async -> Bool {
        defer { closeQuestions[key] = nil }

        for handlers in asked {
            let places = handlers.places
            for index in places.indices {
                let question = CloseQuestion(scene: self, window: key)
                // The asking carries nothing: whatever the last event left is not its payload.
                EventBuffer.current = []
                let run = CloseQuestion.$current.withValue(question) { Renderer.shared.start(handlers, at: index) }
                await run?.value
                question.end()

                guard holds(key) else { return true }
                guard run == nil || question.answer == true else { return false }
                // An answer is known by its place: with one more or one fewer by now, one that stands was never asked. A
                // view gone with the answer that agreed has none left to ask.
                guard handlers.places.isEmpty || handlers.places.elementsEqual(places, by: ===) else { return false }
            }
        }

        return true
    }

    /// What is asked whether window `key` may close, what is inside before what holds it: a host's window names its
    /// visible pages, the sheet on top first.
    private func asked(in key: String) -> [EventHandlers] {
        Renderer.shared.closeAsked(scene: self.key, window: key)
    }

    private func holds(_ key: String) -> Bool {
        windows.contains { $0.key == key }
    }

    /// Takes `keys` out in one write, the scene ending with its last window.
    private func remove(_ keys: [String]) {
        guard keys.contains(where: holds) else { return }

        windows.removeAll { keys.contains($0.key) }
        if windows.isEmpty { OpenScenes.shared.ended(self) }
    }
}

extension Renderer {
    /// The handlers of every element of window `window` of scene `scene` that is asked whether the window may
    /// close, as its host names them; with no host to say what is visible, every one rendered, children before their
    /// holder. None for a window in no render yet.
    func closeAsked(scene: String, window: String) -> [EventHandlers] {
        let standing = rendered?.children.first { $0.id == .named(scene) }?
            .children.first { $0.id == .named(window) }
        guard let standing else { return [] }
        if let handlers = HostBoundary.visibleCloseHandlers?(scene, window) {
            return handlers.compactMap { differ.handler(Int($0)) }
        }

        var found: [EventHandlers] = []
        func walk(_ node: RenderedNode) {
            node.children.reversed().forEach(walk)
            if let id = node.events[.windowCloseRequested], let handlers = differ.handler(id) { found.append(handlers) }
        }
        walk(standing)
        return found
    }
}
