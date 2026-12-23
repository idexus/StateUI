// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// Only a resolved reference from the compiler can connect a handbook example to a receiver.
enum ReferenceCalls {
    /// The modules whose declarations the index holds.
    static let modules = ["StateUI", "StateUIFoundation", "StateUITesting"]

    static func symbols(in ast: String) -> String {
        var found: Set<String> = []
        for line in ast.split(separator: "\n") {
            let start = modules.lazy.compactMap { line.range(of: "decl=\"\($0).(file).") }.first
            guard let start else { continue }
            let path = line[start.upperBound...].prefix { $0 != "@" && $0 != "\"" }
                .replacingOccurrences(of: " extension.", with: ".").components(separatedBy: "(")[0]
            guard let dot = path.lastIndex(of: ".") else { continue }
            let owner = String(path[..<dot])
            let member = String(path[path.index(after: dot)...])
            if member == "init" { found.insert(owner) }
            found.insert(path)
            if let type = line.range(of: "type=\"(") {
                let name = line[type.upperBound...].drop(while: { $0 == "@" }).prefix { $0.isLetter || $0.isNumber }
                if name.first?.isUppercase == true { found.insert("\(name).\(member)") }
            }
        }
        return found.sorted().joined(separator: "\n")
    }
}
