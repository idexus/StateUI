// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Everything the inspectors hold, in one place, so a render caused only by
/// these states is known as an inspector drawing itself and is not kept.
/// Design: docs/design/views/inspector.md#its-own-cost
@MainActor
final class InspectorModel {
    /// The one there is.
    static let shared = InspectorModel()

    /// Where each scene's inspector docks, by the scene's number - nothing
    /// for a scene whose inspector is not docked.
    @State var places: [String: DebugInspector.Place] = [:]

    /// The scenes whose inspector, docked along the bottom, is folded to its
    /// last render.
    @State var collapsed: Set<String> = []

    /// Whether recording is held while they show.
    @State var paused = false

    /// Moves whenever there is something new to show - which is what the views
    /// that show it read.
    @State var revision = 0

    /// The render selected, by its number.
    @State var selected: Int? = nil

    /// Whether the inspectors show what the library complained of, rather than the renders.
    @State var showingComplaints = false

    /// How many inspector windows the platform has up - counted by the
    /// inspector's page, as the tree creates and destroys it.
    var windows = 0

    /// Whether a rebuild is already asked for.
    private var asking = false

    /// The renders the inspectors held as they paused; nil while they record.
    private var held: [InspectedPass]?

    /// The renders the inspectors show: those they held as they paused - a host logging records on - else every one
    /// recorded.
    var shownPasses: [InspectedPass] { held ?? Inspection.passes }

    private init() {}

    /// Whether any inspector shows, docked or in a window.
    var showing: Bool { !places.isEmpty || windows > 0 }

    /// Holds recording, or takes it up again - never the host's log, which records for good once it takes the
    /// passes as text.
    func pause() {
        paused.toggle()
        held = paused ? Inspection.passes : nil
        Inspection.recording = Inspection.logging || (!paused && showing)
    }

    /// Forgets every render.
    func clear() {
        selected = nil
        if held != nil { held = [] }
        Inspection.clear()
    }

    /// Opens a scene's inspector out again where it is folded, and writes
    /// nothing where it is not.
    func expand(_ scene: String) {
        if collapsed.contains(scene) {
            collapsed.remove(scene)
        }
    }

    /// Folds a scene's inspector to its last render, and writes nothing where
    /// it already is.
    func fold(_ scene: String) {
        if !collapsed.contains(scene) {
            collapsed.insert(scene)
        }
    }

    /// Records from now on, telling the record what is the inspectors' own -
    /// and starting it afresh where nothing was recording.
    func record() {
        Inspection.ownViews = [
            String(reflecting: InspectorPanel.self),
            String(reflecting: InspectorPage.self),
        ]
        Inspection.ownStates = [
            ObjectIdentifier($places.storage),
            ObjectIdentifier($collapsed.storage),
            ObjectIdentifier($paused.storage),
            ObjectIdentifier($revision.storage),
            ObjectIdentifier($selected.storage),
            ObjectIdentifier($showingComplaints.storage),
        ]
        Inspection.landed = { [unowned self] in self.landed() }
        // A complaint comes on any thread; the inspectors hear of it on theirs.
        SaidOnce.shared.onSaid { libraryTask { InspectorModel.shared.landed() } }

        if !Inspection.recording && !paused {
            Inspection.start()
        }
    }

    /// Stops recording once no inspector shows any more.
    func settle() {
        guard !showing else { return }

        selected = nil
        SaidOnce.shared.onSaid(nil)
        Inspection.stop()
    }

    /// A pass landed, the host reported on one, or the library complained: asks
    /// for the views to be built again, once for however many arrive in the pace.
    func landed() {
        guard !asking else { return }

        asking = true

        libraryTask { [self] in
            try? await Task.sleep(for: .milliseconds(Inspector.pace))
            asking = false
            revision &+= 1
        }
    }
}
