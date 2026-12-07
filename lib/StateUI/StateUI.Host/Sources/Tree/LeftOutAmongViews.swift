// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What an element among views leaves out of what was written on it, said once a process alike on every host: a
/// toggle's pictures, which only a menu's entry and a bar's item show.
/// Design: docs/design/host/pages.md#words-beside-a-picture
@_spi(Host) @MainActor public enum LeftOutAmongViews {
    /// What is said of a toggle among views given a picture.
    public static let togglePicture = "A Toggle among views shows its words alone: its icon was left out - a toggle's "
        + "picture stands in a menu and on a bar"

    /// Says what `patch` gives an element among views that it leaves out.
    static func complain(after patch: HostPatch) {
        if givesAToggleAPicture(patch) { Complaints.say(togglePicture) }
    }

    /// Whether `patch` gives a toggle among views a picture: a `.toggle` is always one - a menu's and a bar's are
    /// other elements.
    static func givesAToggleAPicture(_ patch: HostPatch) -> Bool {
        (patch.type == .toggle && (patch.properties[.icon] != nil || patch.properties[.offIcon] != nil))
            || patch.children.contains(where: givesAToggleAPicture)
    }
}
