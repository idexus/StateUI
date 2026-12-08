// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// How a driver says the bar it reads (`HostDriver.bar(of:at:)`), the same for every host: the leading groups, "|", the
/// trailing groups, "|", the overflow - a group its actions in brackets, the bar's room `~` bare, `~12` 12 wide,
/// groups and actions apart by a space.
@_spi(Host) @MainActor public enum BarTranscript {
    /// `leading`, `trailing` and `overflow` said: `"[filter]|[save add] ~ [home]|more"`.
    public static func said(leading: [[String]], trailing: [[String]], overflow: [String]) -> String {
        let group = { (group: [String]) in group.count == 1 && group[0].hasPrefix("~") ? group[0] : "[" + group.joined(separator: " ") + "]" }
        let groups = { (groups: [[String]]) in groups.map(group).joined(separator: " ") }
        return groups(leading) + "|" + groups(trailing) + "|" + overflow.joined(separator: " ")
    }

    /// The bar's room as a group of its own says it: `~` flexible, `~12` 12 wide.
    public static func room(width: Double?) -> [String] {
        [width.map { "~" + ($0.rounded() == $0 ? String(Int($0)) : String($0)) } ?? "~"]
    }

    /// An action as the bar says it: its id, else its words - "!" before one that cannot be chosen.
    public static func word(_ element: MountedElement, enabled: Bool) -> String {
        let name: String
        if case .named(let id) = element.id { name = id } else { name = element.value(.text)?.string ?? "" }
        return enabled ? name : "!" + name
    }
}
