// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension Registration where Realized == SpacerContract {
    /// A spacer's preferred lengths, which its stack reads into the host layer's arithmetic as it measures and places
    /// its children (`LayoutValues.askedLength(along:)`); the spacer's own view holds nothing of them.
    /// Design: docs/design/host/layout.md#a-spacer
    @_spi(Host) public func realizesPreferredLengthsThroughItsStack() {
        property(SpacerContract.preferredWidth) { _, _ in }
        property(SpacerContract.preferredHeight) { _, _ in }
    }
}
