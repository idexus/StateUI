// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One group of the bar's actions standing together - a lone item's own too: the look the application gives the
/// group it stands for, the room between its buttons, and the pointer over it told to that group.
/// Design: docs/design/platforms/web/pages.md#a-bars-items-in-the-applications-look
@MainActor
final class WebBarGroup: WebDOMView {
    /// The group the view stands for.
    private(set) weak var group: MountedElement?

    init() {
        super.init(tag: "div")
        attribute("class", "stateui-bar-group")
        attribute("role", "group")
        for (said, event) in [("pointerenter", EventKey.pointerEntered), ("pointerleave", .pointerExited)] {
            listen(said) { [weak self] in (self?.group?.native as? WebElement)?.hearOnBar(event) }
        }
    }

    /// Stands for `group`, the group of the items it holds.
    func show(_ group: MountedElement?) {
        self.group = group
        showBarLook { group?.value($0) }
        style("gap", WebCSS.pixels(group?.value(ToolbarGroupContract.spacing.token)?.number))
    }

    /// Lets go of the `groups` and the `buttons` standing for nothing of `runs`, a bar's groups of items - before what stays is
    /// stood, which would be moved past them and let go of a press on it.
    static func release(
        _ groups: inout [WebBarGroup], _ buttons: inout [ObjectIdentifier: WebBarButton], standingForNoneOf runs: [[MountedElement]]
    ) {
        let items = Set(runs.joined().map(ObjectIdentifier.init))
        for (item, button) in buttons where !items.contains(item) {
            button.release()
            buttons[item] = nil
        }
        groups.removeAll { group in
            let goes = !runs.contains { $0.first?.parent === group.group }
            if goes { group.release() }
            return goes
        }
    }

    /// The view standing for the group of `items`, taken out of `pool`; one made where none does. A group keeps its view, so
    /// a button in it keeps the keyboard as other groups come and go.
    static func standing(for items: [MountedElement], from pool: inout [WebBarGroup]) -> WebBarGroup {
        let group = items.first?.parent
        let view = pool.firstIndex { $0.group === group }.map { pool.remove(at: $0) } ?? WebBarGroup()
        view.show(group)
        return view
    }
}
