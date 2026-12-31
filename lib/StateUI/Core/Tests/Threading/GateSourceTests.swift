// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// A gate is written only where a handler awaits: a step goes down to its storage by step roads, never through a
/// gated twin with `policy: .runConcurrently`.
/// Design: docs/design/core/runs.md#a-step
@MainActor
final class GateSourceTests: XCTestCase {
    /// No source of the library, a host or an application writes `policy: .runConcurrently` before a body with no `await`.
    func testAGateStandsOnlyWhereItsBodyAwaits() throws {
        var found: [String] = []

        for (path, text) in try Self.sources() {
            found += Self.gatesWithNoAwait(in: text).map { "\(path):\($0)" }
        }

        XCTAssertEqual(found, [], "a step is kept with no gate - GatedHandler(step:), GatedValueHandler(step:), a step overload")
    }

    /// The reading finds a step forwarded through a gate - the policy alone or after the event's arguments - and
    /// leaves a body that awaits, and a shared gate made, alone.
    func testTheReadingFindsAStepForwardedThroughAGate() {
        let forwarded = "func a() {\n    onTapped(policy: .runConcurrently) { try handler() }\n}\n"
        let after = "func a() {\n    onChanged(x, policy: .runConcurrently) { try handler() }\n}\n"
        let awaiting = "func a() {\n    onTapped(policy: .runConcurrently) {\n        try await save()\n    }\n}\n"
        let made = "let uploads = Gate(.runConcurrently)\nfunc a() { try handler() }\n"
        let named = "func a() {\n    Button(\"Go\", policy: .runConcurrently, action: go)\n    Button(\"Back\") {}\n}\n"
            + "private func go() async throws {\n    try await save()\n}\n"
        let namedStep = "func a() {\n    Button(\"Go\", policy: .runConcurrently, action: go)\n    Task { await later() }\n}\n"
            + "private func go() throws {\n    try save()\n}\n"

        XCTAssertEqual(Self.gatesWithNoAwait(in: forwarded), [2])
        XCTAssertEqual(Self.gatesWithNoAwait(in: after), [2])
        XCTAssertEqual(Self.gatesWithNoAwait(in: awaiting), [])
        XCTAssertEqual(Self.gatesWithNoAwait(in: made), [])
        XCTAssertEqual(Self.gatesWithNoAwait(in: named), [], "a function of its own that awaits")
        XCTAssertEqual(Self.gatesWithNoAwait(in: namedStep), [2], "a function of its own that awaits nothing")
    }

    /// The lines of `text` whose policy `.runConcurrently` - `policy: .runConcurrently` - stands before a body with no
    /// `await`: the body from the first brace after it to the brace that closes it, or the function handed as
    /// `action:`, declared with no `async`.
    static func gatesWithNoAwait(in text: String) -> [Int] {
        let bytes = Array(text.utf8)
        let labeled = Array("policy: .runConcurrently".utf8)
        var lines: [Int] = []
        var line = 1
        var index = 0

        while index < bytes.count {
            if bytes[index] == UInt8(ascii: "\n") { line += 1 }

            let length = bytes[index...].starts(with: labeled) ? labeled.count : 0
            if length > 0 {
                // A function handed as `action:` is read where it is declared: an `async` one awaits.
                let rest = String(decoding: bytes[(index + length)...].prefix(80), as: UTF8.self)
                if let named = rest.firstMatch(of: /^\s*,\s*action:\s*(\w+)\s*\)/)?.1 {
                    let signature = text.firstMatch(of: try! Regex("func " + named + #"\([^{]*\{"#))
                    if !(signature.map { String(text[$0.range]).contains("async") } ?? false) { lines.append(line) }
                } else if let body = body(after: index + length, in: bytes),
                   !String(decoding: body, as: UTF8.self).contains("await") {
                    lines.append(line)
                }
                index += length
                continue
            }
            index += 1
        }

        return lines
    }

    /// The braced body that opens first at or after `start`, braces inside it matched.
    private static func body(after start: Int, in bytes: [UInt8]) -> ArraySlice<UInt8>? {
        guard let open = bytes[start...].firstIndex(of: UInt8(ascii: "{")) else { return nil }

        var depth = 0
        for index in open..<bytes.count {
            if bytes[index] == UInt8(ascii: "{") { depth += 1 }
            if bytes[index] == UInt8(ascii: "}") { depth -= 1 }
            if depth == 0 { return bytes[open...index] }
        }

        return nil
    }

    /// The Swift sources of the library, the hosts and the applications.
    private static func sources() throws -> [(path: String, text: String)] {
        var found = try SourceTree.allSources()
        found += try SourceTree.runtimeSources().filter { !$0.path.hasPrefix("StateUI.Host/") }

        for application in try SourceTree.applications() {
            for name in SourceTree.files(under: application) where name.hasSuffix(".swift") {
                let text = try String(contentsOf: application.appendingPathComponent(name), encoding: .utf8)
                found.append((path: application.lastPathComponent + "/" + name, text: text))
            }
        }

        return found
    }
}
