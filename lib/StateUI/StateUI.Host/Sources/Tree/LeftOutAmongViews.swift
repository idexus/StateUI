// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What an element among views leaves out of what was written on it, said once a process alike on every host: a
/// switch's or a box's pictures, which a toggle's button, a menu's entry and a bar's item show.
/// Design: docs/design/host/pages.md#words-beside-a-picture
@_spi(Host) @MainActor public enum LeftOutAmongViews {
    /// What is said of a switch or a box among views given a picture.
    public static let togglePicture = "A Toggle among views shows its picture only as a button (.kind(.button)): a "
        + "switch's or a check box's icon is left out - its picture stands in a menu and on a bar"

    /// Says what the tree under `root` leaves out once `patch` is taken, where `patch` writes a toggle's picture or
    /// its form.
    static func complain(in root: MountedElement?, after patch: HostPatch) {
        guard let root, touched(by: patch), leavesAPictureOut(under: root) else { return }
        Complaints.say(togglePicture)
    }

    /// Whether a toggle among views under `root` holds a picture its form leaves out: every form but a button's - a
    /// menu's and a bar's settings are other elements.
    static func leavesAPictureOut(under root: MountedElement) -> Bool {
        if root.type == .toggle, root.value(.icon) != nil || root.value(.offIcon) != nil,
           root.value(ToggleContract.kind.token).flatMap(ToggleKind.init(memberValue:)) != .button {
            return true
        }
        return root.held.contains(where: leavesAPictureOut(under:))
    }

    private static func touched(by patch: HostPatch) -> Bool {
        (patch.type == .toggle && [PropertyKey.icon, .offIcon, ToggleContract.kind.token].contains {
            patch.properties[$0] != nil || patch.clearedProperties.contains($0)
        }) || patch.children.contains(where: touched(by:))
    }
}
