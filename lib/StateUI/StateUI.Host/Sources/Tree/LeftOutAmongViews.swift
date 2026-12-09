// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What an element among views leaves out of what was written on it, said once a process alike on every host: a
/// switch's or a box's pictures, which a toggle's button, a menu's entry and a bar's item show, and the box and the
/// picture's placement a toggle's button stands in.
/// Design: docs/design/host/pages.md#words-beside-a-picture
@_spi(Host) @MainActor public enum LeftOutAmongViews {
    /// What is said of a switch or a box among views given a picture.
    public static let togglePicture = "A Toggle among views shows its picture only as a button (.kind(.button)): a "
        + "switch's or a check box's icon is left out - its picture stands in a menu and on a bar"

    /// What is said of a switch or a box among views given a box's look or a picture's placement.
    public static let toggleBox = "A Toggle among views stands in a box and places its picture only as a button "
        + "(.kind(.button)): a switch's or a check box's stroke, lineWidth, shape, padding, iconSide, iconSpacing and "
        + "iconSize are left out - they draw their own control"

    /// The members only a toggle's button wears among views: its box's outline, shape and room, its picture's
    /// placement.
    private static let buttonsOwn: [PropertyKey] = [
        BorderElementContract.stroke.token, BorderElementContract.lineWidth.token, .shape, .padding, .iconSide,
        .iconSpacing, .iconSize,
    ]

    /// Says what the tree under `root` leaves out once `patch` is taken, where `patch` writes a toggle's picture, its
    /// box or its form.
    static func complain(in root: MountedElement?, after patch: HostPatch) {
        guard let root else { return }
        if touched(by: patch, [.icon, .offIcon]), leavesAPictureOut(under: root) { Complaints.say(togglePicture) }
        if touched(by: patch, buttonsOwn), leavesABoxOut(under: root) { Complaints.say(toggleBox) }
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

    /// Whether a toggle among views under `root` holds a box's look or a picture's placement its form leaves out.
    static func leavesABoxOut(under root: MountedElement) -> Bool {
        if root.type == .toggle, buttonsOwn.contains(where: { root.value($0) != nil }),
           root.value(ToggleContract.kind.token).flatMap(ToggleKind.init(memberValue:)) != .button {
            return true
        }
        return root.held.contains(where: leavesABoxOut(under:))
    }

    /// Whether `patch` writes one of `keys` on a toggle, or its form.
    private static func touched(by patch: HostPatch, _ keys: [PropertyKey]) -> Bool {
        (patch.type == .toggle && (keys + [ToggleContract.kind.token]).contains {
            patch.properties[$0] != nil || patch.clearedProperties.contains($0)
        }) || patch.children.contains { touched(by: $0, keys) }
    }
}
