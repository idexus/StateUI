// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) extension SplitVariant: HostRepresentable {
    /// The variant as its number: 0 landscape, 1 portrait.
    public var memberValue: MemberValue { .enumeration(self == .landscape ? 0 : 1) }

    /// Reads a variant's number.
    public init?(memberValue: MemberValue) {
        switch memberValue {
        case .enumeration(0): self = .landscape
        case .enumeration(1): self = .portrait
        default: return nil
        }
    }
}
