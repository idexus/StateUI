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

    private func write(_ version: String, to root: URL, adding extra: [(String, String, String)] = []) throws {
        let base = root.appendingPathComponent(ReferenceIndex.location)
        let symbols = [
            ("swift.struct", "Field", "struct Field"),
            ("swift.conformance", "Field", "StateUI.Words"),
            ("swift.conformance", "Field", "StateUI.Visible"),
            ("swift.method", "Words.color(_:)", "func color(_ value: Color) -> Self"),
            ("swift.method", "Words.color(_:)", "func color(_ state: Binding<Color>) -> Self in extension where Self : Visible"),
            ("swift.method", "Words.secret()", "func secret() -> Self in extension where Self : Elsewhere"),
            ("swift.struct", "Scoped", "struct Scoped<Target, Scope> where Target : Words"),
            ("swift.method", "Scoped.whole()", "func whole() -> Self in extension where Scope == Scopes.Whole"),
            ("swift.method", "Scoped.part()", "func part() -> Self in extension where Scope == Scopes.Part"),
            ("swift.method", "Scoped.either()", "func either() -> Self"),
            ("swift.typealias", "Whole", "typealias Whole<Target> = Scoped<Target, Scopes.Whole> where Target : Words"),
            ("swift.func", "Row()", "func Row() -> Field"),
            ("swift.func", "Row(content:)", "func Row<Content>(content: () -> Content) -> Field where Content : Words"),
        ] + extra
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
            schema: ReferenceIndex.schema, version: version,
            fingerprint: try ReferenceIndex.fingerprint(root),
            files: [ReferenceIndex.symbols: SHA256.hex(lines), "evidence.json": SHA256.hex(content)],
            swift: "test", target: "test", tool: "test", features: [], conditions: [])
        try lines.write(to: base.appendingPathComponent(ReferenceIndex.symbols))
        try content.write(to: base.appendingPathComponent("evidence.json"))
        try encoder.encode(manifest).write(to: base.appendingPathComponent("manifest.json"))
    }

    func testDrawingHintsUseTheSelectedCheckoutsDeclarations() async throws {
        let root = try fixture()
        let figures = [
            ("swift.struct", "Rectangle", "struct Rectangle"),
            ("swift.struct", "Path", "struct Path"),
        ]
        let tool = ToolingService()
        for typed in [false, true] {
            let extra = typed ? [
                ("swift.method", "Rectangle.cornerRadius(_:)", "func cornerRadius(_ value: Double) -> Rectangle"),
                ("swift.struct", "PathGeometry", "struct PathGeometry"),
                ("swift.init", "Path.init(_:)", "init(_ geometry: PathGeometry)"),
            ] : []
            try write(typed ? "new" : "old", to: root, adding: figures + extra)
            let path = try await tool.explain("Path", in: root, checkout: root, host: nil)
            XCTAssertEqual(path.text(full: false).contains("stateui path import"), typed)
            let json = String(decoding: try JSONEncoder().encode(path), as: UTF8.self)
            XCTAssertEqual(json.contains("stateui path import"), typed)
            do {
                _ = try await tool.explain("Rectangle.shape", in: root, checkout: root, host: nil)
                XCTFail("An unavailable modifier must remain an error")
            } catch let failure as ToolingError {
                XCTAssertEqual(failure.message.contains(".cornerRadius(12)"), typed)
            }
        }
    }

    /// AN ANSWER NAMES NO REVISION BUT THE ONE ITS CHECKOUT STANDS AT: the records are committed after the change
    /// they describe, so one they were made at holds other inputs. Where Git says none, the fingerprint names them.
    func testAnAnswerNamesNoRevisionTheRecordsWereMadeAt() async throws {
        let root = try fixture()
        try write("one", to: root)
        let place = root.appendingPathComponent(ReferenceIndex.location).appendingPathComponent("manifest.json")
        var manifest = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: place)) as? [String: Any])
        manifest["revision"] = "6ff61dd81"
        try JSONSerialization.data(withJSONObject: manifest).write(to: place)

        let answer = try await ToolingService().explain("Field.color", in: root, checkout: root, host: nil)
        XCTAssertNil(answer.revision)
        XCTAssertTrue(answer.text(full: true).contains(answer.fingerprint), "the inputs, by what identifies them")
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

    /// A name written for a type answers as that type and says how it stands for it: an alias, with the arguments it
    /// fixes - a member constrained to another scope left out - and a function making one.
    func testAnAliasAndAFunctionAnswerAsTheTypeTheyName() throws {
        let root = try fixture()
        try write("one", to: root)
        let index = try ReferenceIndex.load(root)
        let whole = try index.answer("Whole.whole", hosts: [], revision: nil)
        XCTAssertEqual(whole.receiver, "Scoped")
        XCTAssertEqual(whole.arguments.map(\.name), ["Scoped.whole()"])
        XCTAssertEqual(whole.written.map(\.name), ["Whole"])
        XCTAssertTrue(whole.text(full: false).contains("typealias Whole<Target> = Scoped<Target, Scopes.Whole>"))
        XCTAssertThrowsError(try index.answer("Whole.part", hosts: [], revision: nil), "another scope's member") { error in
            XCTAssertTrue((error as? ToolingError)?.message.contains("See stateui explain Scoped") == true)
        }
        XCTAssertEqual(try index.answer("Whole", hosts: [], revision: nil).members["Scoped"], ["either()", "whole()"])
        XCTAssertEqual(try index.answer("Scoped", hosts: [], revision: nil).members["Scoped"], ["either()", "part()", "whole()"])
        let row = try index.answer("Row.color", hosts: [], revision: nil)
        XCTAssertEqual(row.receiver, "Field")
        XCTAssertEqual(row.arguments.count, 2)
        XCTAssertEqual(row.written.map(\.name), ["Row()", "Row(content:)"])
        XCTAssertEqual(try index.answer("Row", hosts: [], revision: nil).members["Words"], ["color(_:)"])
        XCTAssertTrue(try index.answer("Field.color", hosts: [], revision: nil).written.isEmpty, "written as the type")
    }

    /// Every name the record has standing for a type - an alias of one, a function making one - answers as that type,
    /// with a member of it: the spellings an application writes most (`Style<Button>()`, `VStack { }`) included.
    func testEveryNameStandingForATypeAnswersWithItsMembers() throws {
        let repository = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let index = try ReferenceIndex.load(repository)
        let types = Set(index.declarations.filter {
            ["swift.struct", "swift.class", "swift.enum", "swift.protocol", "swift.actor"].contains($0.kind)
        }.map(\.name))
        var names: [String: String] = [:]
        for symbol in index.declarations where !symbol.name.contains(".") {
            let mark = symbol.kind == "swift.typealias" ? " = " : symbol.kind == "swift.func" ? " -> " : nil
            guard let mark, let made = symbol.signature.components(separatedBy: mark).last?
                .prefix(while: { $0.isLetter || $0.isNumber || $0 == "_" }), types.contains(String(made)) else { continue }
            names[symbol.name.components(separatedBy: "(")[0]] = String(made)
        }
        XCTAssertEqual(names["Style"], "Styling")
        XCTAssertEqual(names["HStack"], "Stack")
        XCTAssertEqual(names["VStack"], "Stack")
        for (name, type) in names.sorted(by: { $0.key < $1.key }) {
            let whole = try index.answer(name, hosts: [], revision: nil)
            XCTAssertEqual(whole.receiver, type, name)
            let nested = Set(index.declarations.filter { $0.kind == "swift.typealias" }.map(\.name)).union(types)
            let own = (whole.members[type] ?? whole.members.values.first ?? []).filter { !nested.contains(type + "." + $0) }
            let member = try XCTUnwrap(own.first, name)
            XCTAssertEqual(try index.answer(name + "." + member, hosts: [], revision: nil).receiver, type, name + "." + member)
        }
        XCTAssertNoThrow(try index.answer("Style.controlState", hosts: [], revision: nil))
        XCTAssertNoThrow(try index.answer("Style.textColor", hosts: [], revision: nil))
        XCTAssertNoThrow(try index.answer("VStack.alignment", hosts: [], revision: nil))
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

    /// A MODIFIER ANSWERS WITH ITS EVENT'S VERDICTS: `TextEditor.onKeyPressed` reads the hosts' marks of the event it
    /// hears, `keyPressed`, which its dictionary row names it by.
    func testAModifierAnswersWithItsEventsVerdicts() throws {
        let index = try ReferenceIndex.load(ProjectReaderTests.repository)
        let expected = try XCTUnwrap(index.evidence.marks["TextEditor.keyPressed"]?["appkit"])
        let answer = try index.answer("TextEditor.onKeyPressed", hosts: ["appkit"], revision: nil)
        XCTAssertEqual(answer.support["appkit"], expected)
    }
}
