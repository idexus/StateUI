// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TextFieldElementContract` on a host, on a text field and a search field alike: whether the field shows the button
/// that empties it.
@_spi(Host) public enum TextFieldElementFamily: ConformanceFamily {
    public static let name = "TextFieldElement"

    public static var cases: [ConformanceCase] {
        [TextFieldContract.nodeType.name, SearchFieldContract.nodeType.name].map { element in
            MemberCases.holds(TextFieldElementContract.showsClearButton, on: element, true, then: false)
        }
    }
}
