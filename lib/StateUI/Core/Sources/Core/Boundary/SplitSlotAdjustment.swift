// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A panel's declared length and the length chosen by its divider.
@_spi(Host) public struct SplitSlotAdjustment: Equatable, Sendable, HostRepresentable {
    /// The panel's renderer identity.
    public let element: ElementID
    /// The authored length at the time of the adjustment.
    public let declared: GridLength
    /// A point preference for automatic sizing, or an adjusted proportional share.
    public let value: GridLength

    /// Creates a panel's adjustment.
    public init(element: ElementID, declared: GridLength, value: GridLength) {
        self.element = element
        self.declared = declared
        self.value = value
    }

    /// The panel identity followed by the two lengths.
    public var memberValue: MemberValue {
        .values([element.memberValue, declared.memberValue, value.memberValue])
    }

    /// Reads an adjustment with a finite, nonnegative point preference or share.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 3,
              let element = ElementID(memberValue: parts[0]), let declared = GridLength(memberValue: parts[1]),
              let value = GridLength(memberValue: parts[2]) else { return nil }
        switch (declared, value) {
        case (.automatic, .fixed(let amount)) where amount.isFinite && amount >= 0: break
        case (.proportional(let weight), .proportional(let amount))
            where weight.isFinite && weight > 0 && amount.isFinite && amount >= 0: break
        case (.automatic, .proportional(let weight)) where weight.isFinite && weight >= 0: break
        default: return nil
        }
        self.init(element: element, declared: declared, value: value)
    }
}
