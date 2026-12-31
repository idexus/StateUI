// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ChoiceElementContract` on a host: the list offered, the one chosen shown, and the user's choice heard once and
/// landing on the state - on each element wearing the tier.
@_spi(Host) public enum ChoiceElementFamily: ConformanceFamily {
    public static let name = "ChoiceElement"

    public static var cases: [ConformanceCase] {
        (PickerFamily.written + MenuPickerFamily.written).proving(ChoiceElementContract.self)
    }
}
