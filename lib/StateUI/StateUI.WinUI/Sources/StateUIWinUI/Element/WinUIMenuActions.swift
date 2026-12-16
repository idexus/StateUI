// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A flyout keeps the handlers it opened with. Each element handler holds its target weakly.
/// Design: docs/design/platforms/winui/pages.md#menus
@MainActor
final class WinUIMenuActions {
    private let actions: [() -> Void]

    init(_ actions: [() -> Void]) {
        self.actions = actions
    }

    func choose(_ index: Int) {
        if actions.indices.contains(index) { actions[index]() }
    }
}
