// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// A versioned answer for a symbol in the project's StateUI checkout.
public struct SymbolExplanation: Codable, Sendable {
    let schema: Int
    let revision: String?
    let version: String
    let fingerprint: String
    let receiver: String
    let symbol: String
    /// The declarations a name written for the receiver stands by - an alias of it, the functions making it - none
    /// where the receiver is written as itself.
    let written: [ReferenceIndex.Symbol]
    let arguments: [ReferenceIndex.Symbol]
    let members: [String: [String]]
    let context: String
    let direction: [String]
    let host: [String]
    let support: [String: String]
    let example: ReferenceIndex.Example?
    let test: String?
    let testSource: String?
    let run: String?
    let evidence: [String]
    let limits: [String]
    let related: [String]
    let hints: [String]?
    let verification: ReferenceIndex.Manifest

    /// A short reference or the complete page, with the same evidence as the JSON response.
    public func text(full: Bool) -> String {
        var lines: [String] = []
        func section(_ title: String, _ content: [String]) {
            guard !content.isEmpty else { return }
            if !lines.isEmpty { lines.append("") }
            lines.append(title)
            lines += content.flatMap { $0.components(separatedBy: "\n").map { $0.isEmpty ? "" : "  " + $0 } }
        }
        let doc = arguments.compactMap(\.documentation)
        let summary = doc.first?.components(separatedBy: "\n\n").first?.replacingOccurrences(of: "\n", with: " ")
            .components(separatedBy: ". ").first
        section("NAME", [symbol + (summary.map { " — " + $0 } ?? "")])
        if let hints { section("HINT", hints) }
        section("WRITTEN", written.map { "\($0.signature)  - stands for \(receiver)" })
        if !members.isEmpty {
            for owner in members.keys.sorted(by: { ($0 == receiver ? 0 : 1, $0) < ($1 == receiver ? 0 : 1, $1) }) {
                section(owner == receiver ? "MEMBERS" : "FROM \(owner)", members[owner] ?? [])
            }
        } else {
            section("SYNOPSIS", arguments.map { item in
                let inherited = item.receiver == receiver ? "" : "  [\(item.receiver)]"
                return item.signature + inherited
            })
        }
        if full {
            var seen = Set<String>()
            section("DESCRIPTION", doc.filter { seen.insert($0).inserted })
            section("SEMANTICS", [context] + direction)
        }
        section("EXAMPLE", [example.map { full ? $0.compiled : $0.source } ?? "No verified handbook example for this symbol."])
        if full || host.count == 1 {
            section("PLATFORMS", host.map { "\($0)  \(support[$0] ?? "No recorded result.")" })
            section("LIMITS", limits)
        }
        if arguments.contains(where: { $0.member == "isEnabled" && ["VisualElement", "VisualElementProperties"].contains($0.receiver) }) {
            section("READ IN A TEST", ["try element.value(EnabledElementContract.isEnabled)"])
        }
        if let test, let testSource, let run {
            let code = testSource.components(separatedBy: "\n")
            var check = [test]
            if full {
                check.append(testSource)
            } else if let act = code.firstIndex(where: { $0.contains(".perform(") }) {
                check.append(code[act].trimmingCharacters(in: .whitespaces))
                if let result = code.dropFirst(act + 1).first(where: { $0.contains("XCTAssert") }) {
                    check.append(result.trimmingCharacters(in: .whitespaces))
                }
            }
            section("TESTING", check + [run])
        } else {
            section("TESTING", ["No linked test recipe."])
        }
        if full {
            section("SEE ALSO", evidence + related)
            section("VERSION", ["StateUI \(version)  \(revision ?? fingerprint)", verification.swift, verification.target])
        }
        return lines.joined(separator: "\n")
    }
}

extension ReferenceIndex {
    func answer(_ asked: String, hosts: [String], revision: String?) throws -> SymbolExplanation {
        let types = Set(declarations.filter { ["swift.struct", "swift.class", "swift.enum", "swift.protocol",
            "swift.typealias", "swift.actor"].contains($0.kind) }.map(\.name))
        let head = asked.components(separatedBy: ".")[0]
        let standing = self.standing(for: head)
        let name = standing.map { $0.type + asked.dropFirst(head.count) } ?? asked
        let receiver = types.contains(name) ? name : name.split(separator: ".").dropLast().joined(separator: ".")
        let requested = String(name.dropFirst(receiver.count + 1))
        guard types.contains(receiver) else {
            throw Self.issue("UNKNOWN_SYMBOL", "No public receiver named \(receiver.isEmpty ? name : receiver) in StateUI \(manifest.version).")
        }
        if let reason = evidence.unavailable[name.components(separatedBy: "(")[0]] {
            throw Self.issue("UNSUPPORTED_CONTEXT", reason)
        }
        var owners: Set<String> = [receiver]
        for row in declarations where row.kind == "swift.conformance" && row.spelling == receiver {
            guard row.signature.hasPrefix("StateUI.") else { continue }
            owners.insert(String(row.signature.dropFirst("StateUI.".count).prefix { $0 != " " }))
        }
        for row in declarations where row.kind == "swift.protocol" && row.name == receiver {
            if let start = row.signature.range(of: " : ") {
                let parents = row.signature[start.upperBound...].components(separatedBy: " where ")[0]
                owners.formUnion(parents.components(separatedBy: ", "))
            }
        }
        var available: [String: Set<String>] = [:]
        var signatures: [Symbol] = []
        for record in declarations where record.kind != "swift.conformance" {
            if record.name == receiver, requested.isEmpty { signatures.append(record) }
            let owner = record.receiver
            guard owners.contains(owner), !record.member.isEmpty else { continue }
            if owner != receiver, let whereClause = record.signature.range(of: " in extension where Self") {
                let clauses = record.signature[whereClause.lowerBound...].dropFirst(" in extension where ".count).components(separatedBy: ", ")
                if clauses.contains(where: { $0.hasPrefix("Self : ") && !owners.contains(String($0.dropFirst("Self : ".count))) }) { continue }
                if clauses.contains("Self.Modified == ModifiedContent<Self>"), owners.contains("ElementView") { continue }
            }
            if evidence.unavailable[receiver + "." + record.member] != nil { continue }
            if owner == receiver, let fixed = standing?.fixed, Self.constrained(record, otherwiseThan: fixed) { continue }
            let label = String(record.spelling.dropFirst(owner.count + 1))
            available[owner, default: []].insert(label)
            if !requested.isEmpty, requested == record.member || requested == label { signatures.append(record) }
        }
        guard !signatures.isEmpty else {
            let words = Set(available.values.flatMap { $0 }).sorted().joined(separator: ", ")
            throw Self.issue("UNKNOWN_SYMBOL", "\(receiver) has no public member \(requested) in this checkout. See stateui explain \(receiver).\n\(words)")
        }
        func order(_ item: Symbol) -> (Int, Int, String, String) {
            (item.receiver == receiver ? 0 : 1, item.signature.contains("Binding<") ? 1 : 0, item.name, item.signature)
        }
        signatures.sort { order($0) < order($1) }
        let key = name.components(separatedBy: "(")[0]
        let contract = evidence.contracts[key]
        let proof = evidence.marks[contract?.key ?? key] ?? [:]
        let recipe = evidence.recipes[key]
        let example = evidence.exampleFor[key].flatMap { evidence.examples[$0] }
        var links = signatures.compactMap { symbol -> String? in
            guard let file = symbol.source, let line = symbol.line else { return nil }
            return "\(file):\(line)"
        }
        if let contract { links.append("\(contract.document):\(contract.line)") }
        if let example { links.append("\(example.document):\(example.line)") }
        if let recipe { links.append(recipe.guide) }
        links += (evidence.gallery[key] ?? []).prefix(3).map { "stateui-gallery://sample/\($0)" }
        var limits: [String] = []
        if hosts.contains(where: { proof[$0]?.hasPrefix("☑️") == true }) {
            limits.append("Partial support is for the member. No separate verdict for an individual value.")
        }
        let context = contract.map { "\($0.kind) · \($0.layer) · \($0.key)" } ?? "Public \(signatures[0].kind)"
        let directions = Set(signatures.map { item in
            if item.member == "onChanged" && item.receiver == "ModifiableElement" {
                return "State observation (including application writes)"
            }
            if item.member == "onSelectionChanged" && item.receiver == "TextInput" {
                return "User event (application writes do not fire it)"
            }
            if item.member == "isEnabled" {
                return item.signature.contains("Binding<") ? "Read from state" : "Set a value"
            }
            if contract?.kind == "event" { return "Event handler" }
            if item.signature.contains("Binding<") {
                return item.documentation?.contains("both ways") == true ? "Two-way binding" : "Binding"
            }
            if item.receiver == "TestElement" && item.member == "value" { return "Read a property" }
            if item.receiver == "Binding" && item.member == "wrappedValue" { return "Read and write" }
            if item.signature.contains(" async") { return "Asynchronous operation" }
            if contract?.kind == "property", item.kind == "swift.method" { return "Set a value" }
            return "Value or declaration"
        }).sorted()
        let siblings = evidence.contracts.keys.filter { other in
            other != key && other.hasPrefix(receiver + ".") && contract != nil && evidence.contracts[other]?.layer == contract?.layer
        }.sorted()
        let related = siblings.sorted { ($0.hasPrefix(key) ? 0 : 1, $0) < ($1.hasPrefix(key) ? 0 : 1, $1) }
        let pathHint = ["Path", "PathGeometry", "Draw.strokePath", "Draw.fillPath"].contains(key)
            && types.contains("PathGeometry")
            && declarations.contains { $0.name == "Path.init(_:)" && $0.signature.contains("PathGeometry") }
        return SymbolExplanation(
            schema: Self.schema, revision: revision, version: manifest.version, fingerprint: manifest.fingerprint,
            receiver: receiver, symbol: asked, written: standing?.by ?? [], arguments: signatures, members: requested.isEmpty ? available.mapValues { $0.sorted() } : [:],
            context: context, direction: directions, host: hosts, support: proof.filter { hosts.contains($0.key) },
            example: example, test: recipe?.test, testSource: recipe?.code, run: recipe?.run, evidence: Array(Set(links)).sorted(), limits: limits,
            related: Array(related.prefix(8)),
            hints: pathHint ? ["Build a PathGeometry from points. To convert SVG path data, run stateui path import --file mark.d."] : nil,
            verification: manifest)
    }

    /// The type `written` stands for where it is no type itself: an alias's target, with the arguments it fixes by
    /// the target's own parameter names, or the type every function of that name makes; and the declarations it
    /// stands by. Nil for any other name.
    /// Design: docs/design/tooling/explain.md#a-name-written-for-a-type
    private func standing(for written: String) -> (type: String, fixed: [String: String], by: [Symbol])? {
        let nominal = Set(declarations.filter { ["swift.struct", "swift.class", "swift.enum", "swift.protocol",
            "swift.actor"].contains($0.kind) }.map(\.name))
        if let alias = declarations.first(where: { $0.kind == "swift.typealias" && $0.name == written }) {
            guard let target = alias.signature.components(separatedBy: " = ").dropFirst().first else { return nil }
            let type = String(target.prefix { $0.isLetter || $0.isNumber || $0 == "_" })
            guard nominal.contains(type) else { return nil }
            let declared = declarations.first { $0.name == type && nominal.contains($0.name) && $0.kind != "swift.conformance" }
            let parameters = declared.map { Self.arguments(after: type, in: $0.signature) } ?? []
            let given = Self.arguments(after: type, in: target)
            var fixed: [String: String] = [:]
            for (parameter, argument) in zip(parameters, given) where parameter != argument { fixed[parameter] = argument }
            return (type, fixed, [alias])
        }
        let makers = declarations.filter { $0.kind == "swift.func" && !$0.name.contains(".")
            && $0.name.components(separatedBy: "(")[0] == written }
        let made = Set(makers.compactMap { maker in
            maker.signature.components(separatedBy: " -> ").last.map { String($0.prefix { $0.isLetter || $0.isNumber || $0 == "_" }) }
        })
        guard made.count == 1, let type = made.first, nominal.contains(type) else { return nil }
        return (type, [:], makers.sorted { $0.name < $1.name })
    }

    /// The generic arguments written after `type` in `text`, at the top level of its angle brackets.
    private static func arguments(after type: String, in text: String) -> [String] {
        guard let start = text.range(of: type + "<") else { return [] }
        var depth = 0
        var current = ""
        var found: [String] = []
        for character in text[start.upperBound...] {
            switch character {
            case "<": depth += 1
            case ">" where depth == 0:
                found.append(current.trimmingCharacters(in: .whitespaces))
                return found
            case ">": depth -= 1
            case "," where depth == 0:
                found.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
                continue
            default: break
            }
            current.append(character)
        }
        return []
    }

    /// Whether `record` is declared in an extension requiring one of `fixed`'s parameters to be another argument.
    private static func constrained(_ record: Symbol, otherwiseThan fixed: [String: String]) -> Bool {
        guard let clause = record.signature.range(of: " in extension where ") else { return false }
        return record.signature[clause.upperBound...].components(separatedBy: ", ").contains { requirement in
            fixed.contains { requirement.hasPrefix($0.key + " == ") && requirement != $0.key + " == " + $0.value }
        }
    }
}
