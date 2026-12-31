// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One dictionary row before overloads sharing a spelling are separated by their callback types.
/// Design: docs/design/tooling/explain.md#lookup
struct ContractRow {
    let contract: ReferenceIndex.Contract
    let payload: String

    func matches(_ method: ReferenceIndex.Symbol) -> Bool {
        contract.kind == "event" && (method.signature.contains("(\(payload)) throws -> Void")
            || method.signature.contains("ValueEventHandler<\(payload)>"))
    }
}

extension ReferenceBuilder {
    static func index(
        _ rows: [String: [ContractRow]], declarations: [ReferenceIndex.Symbol]
    ) throws -> [String: ReferenceIndex.Contract] {
        let methods = Dictionary(grouping: declarations.filter { $0.kind == "swift.method" }, by: \.member)
        var contracts: [String: ReferenceIndex.Contract] = [:]
        for name in rows.keys.sorted() {
            guard let entries = rows[name], let first = entries.first else { continue }
            if entries.count == 1 {
                contracts[name] = first.contract
                continue
            }
            let member = String(name.split(separator: ".").last ?? "")
            for row in entries {
                let matches = (methods[member] ?? []).filter(row.matches)
                guard !matches.isEmpty else {
                    throw ReferenceIndex.issue("UNMATCHED_CONTRACT", "No handler for \(row.contract.key) in \(name).")
                }
                for method in matches {
                    let labels = method.spelling.dropFirst(method.receiver.count + 1 + member.count)
                    let key = name + labels
                    if let other = contracts[key], other.key != row.contract.key {
                        throw ReferenceIndex.issue("AMBIGUOUS_CONTRACT", "\(key) names both \(other.key) and \(row.contract.key).")
                    }
                    contracts[key] = row.contract
                }
            }
        }
        return contracts
    }
}
