// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A tabbed view's row of tabs: the host's `StateUITabs`, a tap on a tab handed on by its place.
@MainActor
final class AndroidTabsView: AndroidView {
    /// What the row does when the user taps a tab.
    var onSelectionChanged: ((Int) -> Void)?

    init() {
        super.init { number in
            Java.new(JavaAPI.tabs, JavaAPI.newTabs, .object(AndroidRuntime.context), .long(number), .bool(false))
        }
    }

    /// Shows `row`'s tabs, `selected` in its own color.
    func show(_ row: AndroidTabView.Row, selected: Int) {
        write(row.tabs, natural: .top, selected: selected, writesSelection: true)
        Java.call(
            reference, JavaAPI.setTabColors, .int(row.background.flatMap(Self.argb) ?? 0),
            .int(row.color.flatMap(Self.argb) ?? 0), .int(row.selectedColor.flatMap(Self.argb) ?? 0))
    }

    override func chose(_ place: Int) {
        onSelectionChanged?(place)
    }

    override func detach() {
        super.detach()
        onSelectionChanged = nil
    }
}
