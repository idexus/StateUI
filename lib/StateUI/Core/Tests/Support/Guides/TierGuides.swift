// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of the capabilities many elements share, a file a group beside this one.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let tierGuides: [Guide] = [
        tierViewGuides, tierTextGuides, tierInputGuides, tierActionGuides, tierLookGuides, tierPageGuides,
    ].flatMap { $0 }
}
