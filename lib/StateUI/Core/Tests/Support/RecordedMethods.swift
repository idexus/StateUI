// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// Methods offered by a control or style whose modifiers return itself. For Styling, include every target.
struct RecordedMethods {
    private(set) var names: [String: Set<String>] = [:]

    /// The methods the record names for `type` - for one wrapping another, holding `item`: what it offers that item.
    init(of type: String, holding item: String? = nil, in record: String) {
        let lines = record.split(separator: "\n")
        // The protocols a type wears; one worn where its item says is worn where `item` wears what it asks.
        func worn(by type: String, where holds: (Substring) -> Bool) -> Set<String> {
            let prefix = "swift.conformance \(type): StateUI."
            return Set(lines.compactMap { line -> String? in
                guard line.hasPrefix(prefix) else { return nil }
                let said = line.dropFirst(prefix.count).split(separator: " ", maxSplits: 2)
                guard said.count < 3 || said[2].components(separatedBy: ", ").allSatisfy({ holds(Substring($0)) }) else {
                    return nil
                }
                return String(said[0])
            })
        }
        let items = item.map { worn(by: $0) { _ in true }.union([$0]) } ?? []
        func ofItem(_ requirement: Substring) -> Bool {
            if requirement == "Item == Item.Modified" { return true }
            if requirement.hasPrefix("Item == ") { return requirement.dropFirst("Item == ".count) == item ?? "" }
            return requirement.hasPrefix("Item : ") && items.contains(String(requirement.dropFirst("Item : ".count)))
        }
        let owners = worn(by: type) { item == nil || ofItem($0) }.union([type])
        for line in lines where line.hasPrefix("swift.method ") {
            let method = line.dropFirst("swift.method ".count)
            guard let dot = method.firstIndex(of: "."), owners.contains(String(method[..<dot])),
                  let colon = method.range(of: ": ") else { continue }
            let name = String(method[method.index(after: dot)..<colon.lowerBound])
            var signature = String(method[colon.upperBound...])
            if let clause = signature.range(of: " in extension where ") {
                let requirements = signature[clause.upperBound...]
                let ofSelf = requirements.hasPrefix("Self"), ofItsItem = item != nil && requirements.hasPrefix("Item")
                if ofSelf || ofItsItem {
                    guard requirements.components(separatedBy: ", ").allSatisfy({ requirement in
                        requirement == "Self == Self.Modified"
                            || (requirement.hasPrefix("Self : ") && owners.contains(String(requirement.dropFirst("Self : ".count))))
                            || (ofItsItem && ofItem(Substring(requirement)))
                    }) else { continue }
                    signature.removeSubrange(clause.lowerBound...)
                }
            }
            names[name, default: []].insert(signature)
        }
    }
}
