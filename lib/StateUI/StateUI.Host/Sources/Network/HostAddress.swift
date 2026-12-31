// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What the host layer reads of an address, alike on every host.
/// Design: docs/design/host/runtime.md#a-link-chosen
@_spi(Host) public enum HostAddress {
    /// Whether `address` names its scheme - `https:`, `mailto:`, `tel:` - before anything else: what a launch opens,
    /// and what a request needs where no page stands to read it against. An empty address names none.
    public static func namesItsScheme(_ address: String) -> Bool {
        guard let colon = address.firstIndex(of: ":"), colon != address.startIndex else { return false }
        return address[..<colon].allSatisfy { $0.isLetter || $0.isNumber || "+-.".contains($0) }
            && address.first?.isLetter == true
    }
}
