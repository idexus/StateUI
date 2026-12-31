// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The inspector of a window's scene, opened, closed and moved from the window.
// Design: docs/design/views/inspector.md#what-it-shows

extension WindowSession {
    /// Where the inspector of this window's scene shows - along the bottom or the side, or in the scene's own
    /// inspector window - nil while it shows nowhere. Writing a place shows it there, docked in this window where
    /// it docks, and records from now on; writing nil hides it, wherever it shows. It is the scene's place, which
    /// every window of the scene reads, so it lends no binding.
    ///
    ///     @Environment(\.window) private var window
    ///
    ///     Button("Inspect") { window.debugInspector = .side }
    ///
    /// Design: docs/design/views/inspector.md#where-it-docks
    public var debugInspector: DebugInspector.Place? {
        get { scene.flatMap { InspectorModel.shared.places[$0.id] } }
        set {
            guard let scene else { return }

            if let place = newValue { Inspector.show(in: scene, place, window: key) } else { Inspector.hide(in: scene) }
        }
    }

    /// Shows the inspector of this window's scene docked in this window, folded along the bottom - moving it here
    /// from another window of the scene - and hides it where it shows here already: what an application's own ⓘ
    /// button does, on a page or on its bar.
    ///
    ///     @Environment(\.window) private var window
    ///
    ///     Button("ⓘ") { window.toggleDebugInspector() }
    public func toggleDebugInspector() {
        guard let scene else { return }

        if let docking = scene.dockedInspector, docking.window != key {
            let folded = InspectorModel.shared.collapsed.contains(scene.id)
            Inspector.show(in: scene, docking.place, folded: folded, window: key)
        } else if Inspector.showing(in: scene) {
            Inspector.hide(in: scene)
        } else {
            Inspector.show(in: scene, .bottom, folded: true, window: key)
        }
    }
}
