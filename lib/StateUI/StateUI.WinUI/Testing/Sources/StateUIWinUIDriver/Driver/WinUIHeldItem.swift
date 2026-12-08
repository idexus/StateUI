// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI

/// A native item of a menu a test holds to choose later, let go as the test lets go of it.
final class WinUIHeldItem {
    /// The item, held by the relay for the test.
    let item: StateUIObjectRef

    /// Holds `item`, which the relay handed out held.
    init(_ item: StateUIObjectRef) {
        self.item = item
    }

    deinit {
        stateui_winui_release(item)
    }
}
