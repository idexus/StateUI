// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class ReferenceIndexTests: XCTestCase {
    private func fixture() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("reference-\(UUID().uuidString)")
        for folder in ["lib/StateUI.Head", "apps/HelloWorld", "docs/interface", ReferenceIndex.location] {
            try FileManager.default.createDirectory(at: root.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        for file in ["Package.swift", "apps/HelloWorld/Package.swift", "lib/StateUI.Head/Package.swift"] {
            try Data().write(to: root.appendingPathComponent(file))
        }
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }

    private func write(_ version: String, to root: URL) throws {
        let base = root.appendingPathComponent(ReferenceIndex.location)
        let symbols = [
            ("swift.struct", "Field", "struct Field"),
            ("swift.conformance", "Field", "StateUI.Words"),
            ("swift.conformance", "Field", "StateUI.Visible"),
            ("swift.method", "Words.color(_:)", "func color(_ value: Color) -> Self"),
            ("swift.method", "Words.color(_:)", "func color(_ state: Binding<Color>) -> Self in extension where Self : Visible"),
            ("swift.method", "Words.secret()", "func secret() -> Self in extension where Self : Elsewhere")
        ]
        let encoder = JSONEncoder()
        var lines = Data()
        for (kind, name, signature) in symbols {
            lines.append(try encoder.encode(ReferenceIndex.Symbol(
                module: "StateUI", kind: kind, name: name, signature: signature,
                documentation: "Checked words.", source: "Field.swift", line: 1)))
            lines.append(10)
        }
        var records = ReferenceIndex.Evidence()
        records.unavailable["Field.action"] = "Field cannot perform this action."
        records.marks["Field.color"] = ["appkit": "✅", "uikit": "☑️ Native colors only."]
        let content = try encoder.encode(records)
        let manifest = ReferenceIndex.Manifest(
            schema: ReferenceIndex.schema, version: version, revision: nil,
            fingerprint: try ReferenceIndex.fingerprint(root),
            files: [ReferenceIndex.symbols: SHA256.hex(lines), "evidence.json": SHA256.hex(content)],
            swift: "test", target: "test", tool: "test", features: [], conditions: [])
        try lines.write(to: base.appendingPathComponent(ReferenceIndex.symbols))
        try content.write(to: base.appendingPathComponent("evidence.json"))
        try encoder.encode(manifest).write(to: base.appendingPathComponent("manifest.json"))
    }

    func testOneToolReadsTwoRevisionsAndBackWithoutSharingRecords() async throws {
        let a = try fixture(), b = try fixture()
        try write("one", to: a)
        try write("two", to: b)
        let service = ToolingService()
        for (root, version) in [(a, "one"), (b, "two"), (a, "one")] {
            let item = try await service.explain("Field.color", in: root, checkout: root, host: .uikit)
            XCTAssertEqual(item.version, version)
            XCTAssertEqual(item.arguments.count, 2)
            XCTAssertTrue(item.text(full: true).contains("Native colors only."))
            XCTAssertEqual(item.host, ["uikit"])
            XCTAssertNil(item.example)
            XCTAssertNil(item.test)
            let all = try await service.explain("Field", in: root, checkout: root, host: nil)
            XCTAssertEqual(all.members["Words"], ["color(_:)"])
            XCTAssertEqual(all.host.count, HostFamily.allCases.count)
            let decoded = try JSONDecoder().decode(SymbolExplanation.self, from: JSONEncoder().encode(item))
            XCTAssertEqual(decoded.text(full: true), item.text(full: true))
        }
    }

    func testMissingStaleUnsupportedAndCorruptRecordsAreDifferent() throws {
        let root = try fixture()
        let index = root.appendingPathComponent(ReferenceIndex.location)
        func fails(_ code: String) {
            XCTAssertThrowsError(try ReferenceIndex.load(root), code) { error in
                XCTAssertEqual((error as? ToolingError)?.code.rawValue, "EXPLAIN_" + code)
            }
        }
        fails("NO_INDEX")
        try write("one", to: root)
        let first = try ReferenceIndex.load(root)
        XCTAssertThrowsError(try first.answer("Field.action", hosts: [], revision: nil)) { error in
            XCTAssertEqual((error as? ToolingError)?.code.rawValue, "EXPLAIN_UNSUPPORTED_CONTEXT")
        }
        XCTAssertThrowsError(try first.answer("Field.secret", hosts: [], revision: nil))
        XCTAssertThrowsError(try first.answer("Field.unknown", hosts: [], revision: nil)) { error in
            XCTAssertTrue((error as? ToolingError)?.message.contains("color(_:)") == true)
        }
        try Data("local edit".utf8).write(to: root.appendingPathComponent("docs/interface/sample.md"))
        fails("STALE_INDEX")
        try write("two", to: root)
        try Data().write(to: index.appendingPathComponent(ReferenceIndex.symbols))
        fails("INVALID_INDEX")
        try Data(#"{"schema":999}"#.utf8).write(to: index.appendingPathComponent("manifest.json"))
        fails("UNKNOWN_SCHEMA")
    }
}
