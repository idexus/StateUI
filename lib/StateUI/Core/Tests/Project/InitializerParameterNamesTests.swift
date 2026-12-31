// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// A public initializer names each parameter for what it holds where it stands beside another - its words `text`,
/// its value `isOn`, its `layout` - as a value and as a state alike; `state` is the name of the one binding an
/// initializer takes alone. The names are no author's spelling at a call, but they stand in the editor's hint.
final class InitializerParameterNamesTests: XCTestCase {
    /// EVERY RECORDED INITIALIZER OF MORE THAN ONE PARAMETER NAMES NO BINDING AMONG THEM `state`; a value that is a
    /// state by its meaning - a battery's - keeps the word.
    func testAParameterBesideAnotherIsNamedForWhatItHolds() throws {
        var unnamed: [String] = []
        for line in try APISurfaceTests.recorded().split(separator: "\n") where line.hasPrefix("swift.init ") {
            guard let colon = line.range(of: ": "),
                  let parameters = Self.parameters(of: String(line[colon.upperBound...])), parameters.count > 1,
                  parameters.contains(where: { Self.name(of: $0) == "state" && $0.contains(": Binding<") })
            else { continue }
            unnamed.append(String(line.dropFirst("swift.init ".count)))
        }
        XCTAssertEqual(unnamed, [], "a binding beside another parameter says what it holds, never `state`")
    }

    /// THE READER SPLITS A SIGNATURE AT ITS OWN COMMAS, whatever its parameters' types hold.
    func testASignatureIsSplitAtItsOwnCommas() {
        let signature = "@MainActor init<Content>(_ state: Binding<String>, policy: GatePolicy, "
            + "action: @escaping @MainActor () throws -> Void, @ViewBuilder content: @escaping (Face<A, B>) -> Content) where Content : Views"
        let parameters = Self.parameters(of: signature) ?? []
        XCTAssertEqual(parameters.map(Self.name(of:)), ["state", "policy", "action", "content"])
        XCTAssertEqual(Self.parameters(of: "init(_ isOn: Bool)")?.map(Self.name(of:)), ["isOn"])
        XCTAssertEqual(Self.parameters(of: "init()"), [])
    }

    /// The parameters the initializer `signature` declares, split at its top-level commas; nil where it is none.
    static func parameters(of signature: String) -> [String]? {
        guard let keyword = signature.range(of: "init") else { return nil }
        let text = Array(signature[keyword.upperBound...])
        var index = 0
        var depth = 0
        // Its generic parameters stand before its own parenthesis.
        if index < text.count, text[index] == "<" {
            repeat {
                if text[index] == "<" { depth += 1 } else if text[index] == ">" { depth -= 1 }
                index += 1
            } while index < text.count && depth > 0
        }
        guard index < text.count, text[index] == "(" else { return nil }

        var (parameters, current): ([String], String) = ([], "")
        depth = 0
        while index < text.count {
            let character = text[index]
            let arrow = character == ">" && index > 0 && text[index - 1] == "-"
            if "(<[".contains(character) { depth += 1 } else if ")>]".contains(character), !arrow { depth -= 1 }
            if depth == 0 { break }
            if character == ",", depth == 1 {
                parameters.append(current)
                current = ""
            } else if !(character == "(" && depth == 1 && current.isEmpty) {
                current.append(character)
            }
            index += 1
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty { parameters.append(current) }
        return parameters.map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// A parameter's own name: the last word before its colon.
    static func name(of parameter: String) -> String {
        let head = parameter.split(separator: ":", maxSplits: 1).first.map(String.init) ?? ""
        return head.split(separator: " ").last.map(String.init) ?? ""
    }
}
