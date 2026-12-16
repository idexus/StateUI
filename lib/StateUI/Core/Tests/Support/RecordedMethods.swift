// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// Methods offered by a control or style whose modifiers return itself. For Styling, include every target.
struct RecordedMethods {
    private(set) var names: [String: Set<String>] = [:]

    init(of type: String, in record: String) {
        let lines = record.split(separator: "\n")
        let prefix = "swift.conformance \(type): StateUI."
        var owners: Set<String> = [type]
        for line in lines where line.hasPrefix(prefix) {
            owners.insert(String(line.dropFirst(prefix.count).prefix { $0 != " " }))
        }
        for line in lines where line.hasPrefix("swift.method ") {
            let method = line.dropFirst("swift.method ".count)
            guard let dot = method.firstIndex(of: "."), owners.contains(String(method[..<dot])),
                  let colon = method.range(of: ": ") else { continue }
            let name = String(method[method.index(after: dot)..<colon.lowerBound])
            var signature = String(method[colon.upperBound...])
            if let clause = signature.range(of: " in extension where Self") {
                let requirements = signature[clause.lowerBound...].dropFirst(" in extension where ".count)
                guard requirements.components(separatedBy: ", ").allSatisfy({ requirement in
                    requirement == "Self == Self.Modified"
                        || (requirement.hasPrefix("Self : ") && owners.contains(String(requirement.dropFirst("Self : ".count))))
                }) else { continue }
                signature.removeSubrange(clause.lowerBound...)
            }
            names[name, default: []].insert(signature)
        }
    }
}
