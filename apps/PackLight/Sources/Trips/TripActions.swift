// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

@MainActor struct TripActions {
    let model: Planner
    let window: WindowSession
    let application: ApplicationSession

    static let checklist = FileType("PackLight checklist", extensions: ["txt"])

    var menu: Menu {
        Menu {
            Button("Share list", policy: .ignoreWhileRunning, action: share)
                .accessibilityIdentifier("trip.share")
            Button("Copy list", policy: .ignoreWhileRunning, action: copy)
                .accessibilityIdentifier("trip.copy")
            Button("Save list…", policy: .ignoreWhileRunning, action: exportList)
                .keyboardShortcut("s", modifiers: [.primary, .shift])
                .accessibilityIdentifier("trip.export")
            Button("Open list…", policy: .ignoreWhileRunning, action: open)
                .keyboardShortcut("o")
                .accessibilityIdentifier("trip.open")
            Separator()
            Button("Rename trip") { model.begin(.rename) }
                .accessibilityIdentifier("trip.rename")
            Button("Duplicate trip", action: model.duplicateTrip)
                .accessibilityIdentifier("trip.duplicate")
            Button("Remove trip…", policy: .ignoreWhileRunning, action: removeTrip)
                .role(.destructive)
                .isEnabled(model.trips.count > 1)
                .accessibilityIdentifier("trip.remove")
        } label: {
            Label("Trip actions", icon: .more)
        }
        .showsMenuArrow(false)
    }

    private func share() async {
        do {
            let trip = model.trip
            let result = try await window.share(text: PackingFile(trip: trip).text)
            if result == .completed { model.notice = "Shared \(trip.name)." }
        } catch {
            model.notice = "Could not share this list. Try Copy list or Save list."
        }
    }

    private func copy() async {
        do {
            try await application.clipboard.write(PackingFile(trip: model.trip).text)
            model.notice = "List copied."
        } catch {
            model.notice = "Could not copy this list. Try Save list."
        }
    }

    private func exportList() async {
        let file = PackingFile(trip: model.trip)
        do {
            let url = try await window.saveFile(Array(file.text.utf8), name: "PackLight.txt", types: [Self.checklist])
            if url != nil { model.notice = "Exported \(file.name)." }
        } catch {
            model.notice = "Could not save this list."
        }
    }

    private func open() async {
        do {
            guard let file = try await window.openFile(types: [Self.checklist]) else { return }
            await read([file])
        } catch {
            model.notice = "Could not open this list."
        }
    }

    func read(_ files: [ChosenFile]) async {
        guard files.count == 1, let file = files.first else {
            model.notice = "Open one PackLight checklist at a time."
            return
        }
        do {
            let bytes = try await file.read(atMost: PackingFile.maximumBytes + 1)
            model.load(bytes)
        } catch {
            model.notice = "Could not read the selected file."
        }
    }

    private func removeTrip() async throws {
        let trip = model.trip
        if try await window.confirm("Remove \(trip.name)?", message: "This removes the trip and all its items.",
                                    accept: "Remove", cancel: "Cancel") {
            model.removeTrip(trip.id)
        }
    }
}
