// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A workspace slot's declared length and the length chosen by its divider.
@_spi(Host) public struct SplitNodeAdjustment: Equatable, Sendable, HostRepresentable {
    /// The group, branch or region slot being sized.
    public let node: SplitNodeID
    /// The slot's declared length when the adjustment began.
    public let declared: GridLength
    /// A point preference for an automatic slot, or a working share.
    public let value: GridLength

    /// Creates a slot's adjustment.
    public init(node: SplitNodeID, declared: GridLength, value: GridLength) {
        self.node = node
        self.declared = declared
        self.value = value
    }

    /// The slot identity followed by the two lengths.
    public var memberValue: MemberValue {
        .values([node.memberValue, declared.memberValue, value.memberValue])
    }

    /// Reads an adjustment whose value can adjust its declaration.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 3, let node = SplitNodeID(memberValue: parts[0]),
              let declared = GridLength(memberValue: parts[1]), let value = GridLength(memberValue: parts[2]),
              value.adjusts(declared) else { return nil }
        self.init(node: node, declared: declared, value: value)
    }
}

extension GridLength {
    /// Whether a divider can record this length for a slot declared as `declared`.
    func adjusts(_ declared: GridLength) -> Bool {
        switch (declared, self) {
        case (.automatic, .fixed(let amount)): amount.isFinite && amount >= 0
        case (.proportional(let weight), .proportional(let amount)): weight.isFinite && weight > 0 && amount.isFinite && amount >= 0
        case (.automatic, .proportional(let weight)): weight.isFinite && weight >= 0
        default: false
        }
    }
}
