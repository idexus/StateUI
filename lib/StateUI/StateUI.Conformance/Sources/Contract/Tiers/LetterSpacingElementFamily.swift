// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `LetterSpacingElementContract` on a host: words stand with the spacing between their letters the tree gives them,
/// and the one it changes it to - on every element wearing the tier.
@_spi(Host) public enum LetterSpacingElementFamily: ConformanceFamily {
    public static let name = "LetterSpacingElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(LetterSpacingElementContract.self).map { element in
            MemberCases.holds(LetterSpacingElementContract.letterSpacing, on: element, 0, then: 2,
                with: Words.on(element))
        }
    }
}
