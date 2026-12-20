// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class AndroidSuiteTests: XCTestCase {
    /// Quoted examples, unrelated arrays and local functions supply no registrations.
    func testAListBelongsToTheRegistryItDeclares() throws {
        let source = ##"""
            final class PriceTests: XCTestCase {
                static let samples = [("testTax", testTax)]
                static let allTests = [/* outer /* nested */ ("testTax", testTax) */]
                let example = #"""
                    func testGhost() {}
                    ("testTax", testTax)
                    """#
                func helper() { func testLocal() {} }
            }
            extension PriceTests { func testTax() {} }
            """##
        let runner = #"""
            let example = "testCase(PriceTests.allTests)"
            let unused = [testCase(PriceTests.allTests)]
            let testCases: [XCTestCaseEntry] = []
            """#
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), ["testTax", "PriceTests"])
    }

    /// An extension can supply the method in another source file.
    func testAListMatchesTheMethodsOfItsExtensions() throws {
        var registry = AndroidTestRegistry()
        try registry.read("extension Prices { func testTax() {} func testPrice() {} }")
        try registry.read(#"class Prices: XCTestCase { static let allTests = [("testTax", /* rate */ testTax)] }"#)
        try registry.read("let testCases = [testCase( Prices /* list */ . allTests )]", runner: true)
        XCTAssertEqual(try registry.missing, ["testPrice"])
    }

    /// Only live entries in the list and runner register a test.
    func testACommentCannotRegisterAMethodOrClass() throws {
        let source = """
            final class PriceTests: XCTestCase {
                static var allTests: [(String, (PriceTests) -> () throws -> Void)] {
                    [
                        ("testPrice", testPrice),
                        // ("testTax", testTax),
                    ]
                }
                func testPrice() {}
                func testTax() {}
            }
            """
        let runner = "testCase(PriceTests.allTests)"
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), ["testTax"],
                       "the commented tuple hid an unregistered method")
        let full = source.replacingOccurrences(of: "// ", with: "")
        XCTAssertEqual(try AndroidSuite.unlisted(in: full, runner: runner), [])
        XCTAssertEqual(try AndroidSuite.unlisted(in: full, runner: "// " + runner), ["PriceTests"],
                       "the commented class would never run")
    }

    /// Both missing registrations are reported together.
    func testACommentCannotSupplyBothRegistrations() throws {
        let source = """
            final class Price$Tests: XCTestCase {
                static let allTests = [
                    ("testValue", testValue),
                    // ("testPrice$USD", testPrice$USD),
                ]
                func testValue() {}
                func testPrice$USD() {}
            }
            """
        let runner = "// testCase(Price$Tests.allTests),"
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), ["testPrice$USD", "Price$Tests"],
                       "commented entries supplied both registrations")
    }

    /// A sibling class can declare the same method.
    func testARegistrationBelongsToItsOwnClass() throws {
        let source = """
            final class EastTests: XCTestCase {
                static let allTests = [("testPrice$USD", testPrice$USD)]
                func testPrice$USD() {}
            }
            final class WestTests: XCTestCase {
                static let allTests = [("testPrice", testPrice)]
                func testPrice() {}
                func testPrice$USD() {}
            }
            """
        let runner = "testCase(EastTests.allTests), testCase(WestTests.allTests)"
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), ["testPrice$USD"],
                       "the other class supplied the registration")
    }

    /// Comments between tokens leave the declarations visible.
    func testADeclarationCanHaveTrivia() throws {
        let source = "final class Price$Tests /* billing */ : XCTestCase { func testPrice$USD /* legacy */ () {} }"
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: ""), ["testPrice$USD", "Price$Tests"],
                       "an inline comment hid both declarations")
    }

    /// Commented examples introduce no tests.
    func testACommentCannotDeclareAMethod() throws {
        let source = """
            final class PriceTests: XCTestCase {
                static let allTests = [("testValue", testValue)]
                func testValue() {}
                // func testPrice$USD() {}
            }
            """
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: "testCase(PriceTests.allTests)"), [],
                       "a comment blocked the suite")
    }

    /// Spacing between tokens is immaterial in both lists.
    func testARegistrationAllowsSwiftWhitespace() throws {
        let source = """
            final class PriceTests: XCTestCase {
                static let allTests = [("testPrice$USD",testPrice$USD)]
                func testPrice$USD() {}
            }
            """
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: "testCase( PriceTests.allTests )"), [],
                       "valid registrations were rejected")
    }

    /// A computed list can use compact tuples.
    func testACompactComputedListRegistersItsMethods() throws {
        let source = """
            final class PriceTests: XCTestCase {
                static var allTests: [(String, (PriceTests) -> () throws -> Void)] {
                    [("testPrice$USD",testPrice$USD)]
                }
                func testPrice$USD() {}
            }
            """
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: "testCase(PriceTests.allTests)"), [],
                       "a registered test blocked the suite")
    }

    /// Executable shell fixtures retain the interpreter and both provenance lines.
    func testAShellFixtureCarriesBothSPDXLines() throws {
        let root = RepositoryPlanTests.root.appendingPathComponent("tools/StateUI.CLI/Tests/Fixtures/Android")
        for path in ["platform-tools/adb", "build-tools/1/aapt2"] {
            let file = root.appendingPathComponent(path)
            #if !os(Windows)
            XCTAssertTrue(FileManager.default.isExecutableFile(atPath: file.path))
            #endif
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
            XCTAssertEqual(lines.first, "#!/bin/sh")
            XCTAssertTrue(lines.dropFirst().starts(with: [
                "# SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors",
                "# SPDX-License-Identifier: Apache-2.0"
            ]), "missing SPDX lines in " + path)
        }
    }

    /// The registry scans complete Swift identifiers in both declarations.
    func testAnAndroidRegistryFindsUnlistedTests() throws {
        for (type, method) in [("Price$Tests", "testPrice$USD"), ("\u{200D}PriceTests", "test²\u{600}"),
                               ("Price\u{600}", "testPrice\u{200B}")] {
            let source = "final class \(type): XCTestCase { func \(method)() {} }"
            XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: ""), [method, type])
            let listed = source + " extension \(type) { static var allTests: [Entry] { [(\"\(method)\", \(method))] } }"
            XCTAssertEqual(try AndroidSuite.unlisted(in: listed, runner: "testCase(\(type).allTests)"), [])
        }
    }

    #if os(macOS) || os(Linux)
    /// The device shell passes the selected method to instrumentation verbatim.
    @MainActor func testADeviceShellReceivesTheLiteralFilter() async throws {
        let root = RepositoryPlanTests.root
        let mock = root.appendingPathComponent("tools/StateUI.CLI/Tests/Fixtures/Android")
        let suite = AndroidSuite(plan: try HostTestPlan(root, .android), checkout: root,
                                 tools: ToolResolver(), permit: BuildPermit(),
                                 android: AndroidTools(environment: ["ANDROID_HOME": mock.path]),
                                 destinations: { [Destination(id: "offline", udid: "offline", name: "fixture",
                                                              kind: .device, version: "0", architecture: .arm64)] })
        for method in ["testPrice", "testPrice$USD"] {
            let result = try await suite.run(device: "offline", filter: TestFilter("PriceTests/" + method),
                                             buildOnly: false, architecture: nil, artifact: mock,
                                             environment: .inherited, reporter: BuildReporter(output: { _ in }))
            XCTAssertEqual(result.phases.first?.status.rawValue, "passed", method)
        }
    }
    #endif

    /// A test its file's `allTests` leaves out, and a case the runner does not name, would never run: both are found.
    func testWhatNoListNamesIsFound() throws {
        let source = """
            final class AndroidSliderTests: XCTestCase {
                static let allTests = [("testValue", testValue)]
                func testValue() {}
                func testForgotten() {}
            }
            final class AndroidLostTests: XCTestCase {}
            """
        let runner = "testCase(AndroidSliderTests.allTests),"
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), ["testForgotten", "AndroidLostTests"])
    }

    /// Two verdict files compare by their verdicts, whatever revision each stood at.
    func testVerdictsCompareWithoutTheirRevision() {
        XCTAssertEqual(AndroidSuite.verdicts("# revision 2.1\nButton.title ✅\n"), AndroidSuite.verdicts("# revision 3.1\nButton.title ✅\n"))
        XCTAssertNotEqual(AndroidSuite.verdicts("Button.title ✅"), AndroidSuite.verdicts("Button.title ❌"))
    }

    /// An emulator shows no system error dialog while its tests run - an "isn't responding" one would take the tests'
    /// window's focus, and the clipboard with it - and a phone's settings stay its owner's.
    func testAnEmulatorShowsNoErrorDialogAndAPhoneKeepsItsSettings() {
        XCTAssertEqual(AndroidSuite.settings(beforeTestsOn: "emulator-5554"), [["settings", "put", "global", "hide_error_dialogs", "1"]])
        XCTAssertEqual(AndroidSuite.settings(beforeTestsOn: "190a991d"), [])
    }

    /// THE REGISTRY IS THE FILE THE MANIFEST NAMES: one whose name only ends the same accounts for no class, and a
    /// registry missing is said, never read as listing nothing.
    func testTheRegistryIsTheFileTheManifestNamesWhole() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("registry-\(UUID().uuidString)")
        let support = root.appendingPathComponent("Support")
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("final class DeskTests: XCTestCase {}".utf8).write(to: root.appendingPathComponent("DeskTests.swift"))
        try Data("testCase(DeskTests.allTests)".utf8).write(to: root.appendingPathComponent("OldDeskRegistry.swift"))
        try Data().write(to: support.appendingPathComponent("DeskRegistry.swift"))
        XCTAssertEqual(try AndroidSuite.unlisted(in: root, registry: "DeskRegistry.swift"), ["DeskTests"], "the decoy lists it")
        try Data("testCase(DeskTests.allTests)".utf8).write(to: support.appendingPathComponent("DeskRegistry.swift"))
        try Data().write(to: root.appendingPathComponent("OldDeskRegistry.swift"))
        XCTAssertEqual(try AndroidSuite.unlisted(in: root, registry: "DeskRegistry.swift"), [], "the registry lists it")
        XCTAssertThrowsError(try AndroidSuite.unlisted(in: root, registry: "GoneRegistry.swift"))
    }

    /// A REGISTRY NAMED BY ITS PATH WINS: the file at the manifest's path is the registry beside a namesake nested
    /// elsewhere, and a bare name two files bear is refused rather than guessed.
    func testARegistryAtItsPathWinsOverANestedNamesake() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("registry-\(UUID().uuidString)")
        let other = root.appendingPathComponent("Archive")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("final class DeskTests: XCTestCase {}".utf8).write(to: root.appendingPathComponent("DeskTests.swift"))
        try Data("testCase(DeskTests.allTests)".utf8).write(to: other.appendingPathComponent("DeskRegistry.swift"))
        try Data().write(to: root.appendingPathComponent("DeskRegistry.swift"))
        XCTAssertEqual(try AndroidSuite.unlisted(in: root, registry: "DeskRegistry.swift"), ["DeskTests"], "the root registry lists nothing")
        try FileManager.default.removeItem(at: root.appendingPathComponent("DeskRegistry.swift"))
        let support = root.appendingPathComponent("Support")
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        try Data().write(to: support.appendingPathComponent("DeskRegistry.swift"))
        XCTAssertThrowsError(try AndroidSuite.unlisted(in: root, registry: "DeskRegistry.swift"), "two files bear the name")
    }

    private let runner = "let testCases = [testCase(PriceTests.allTests)]"

    /// A nested type has its own registrations.
    func testANestedExtensionCannotListAnOuterMethod() throws {
        let source = """
            final class PriceTests: XCTestCase {
                struct Helper {}
                func testTax() {}
                func testTotal() {}
                static var allTests: [(String, (PriceTests) -> () -> Void)] { [("testTotal", testTotal)] }
            }
            """
        let nested = """

            extension PriceTests.Helper {
                func testTax() {}
                static var allTests: [(String, (PriceTests.Helper) -> () -> Void)] { [("testTax", testTax)] }
            }
            """
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), ["testTax"])
        XCTAssertEqual(try AndroidSuite.unlisted(in: source + nested, runner: runner), ["testTax"],
                       "the nested helper supplied the outer class's missing tuple")
    }

    /// A quote in a regex leaves subsequent methods visible.
    func testARegexCannotHideADeclaration() throws {
        XCTAssertNotNil("\"".firstMatch(of: #/"/#))
        let source = ##"""
            final class PriceTests: XCTestCase {
                static var allTests: [(String, (PriceTests) -> () -> Void)] { [("testTotal", testTotal)] }
                func testTotal() { _ = #/"/# }
                func testTax() {}
            }
            """##
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), ["testTax"],
                       "a regex swallowed the unregistered method")
    }

    /// A quote in a regex leaves the literal list visible.
    func testARegexCannotHideARegistration() throws {
        let source = ##"""
            final class PriceTests: XCTestCase {
                func testTotal() { _ = #/"/# }
                static var allTests: [(String, (PriceTests) -> () -> Void)] { [("testTotal", testTotal)] }
            }
            """##
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), [],
                       "a regex hid a live registration")
    }

    /// A read-only property can spell out its getter.
    func testAGetterCanReturnTheLiteralList() throws {
        let source = """
            final class PriceTests: XCTestCase {
                func testTotal() {}
                static var allTests: [(String, (PriceTests) -> () -> Void)] {
                    get { return [("testTotal", testTotal)] }
                }
            }
            """
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), [],
                       "an explicit getter returning the literal list was rejected")
    }

    /// A stored list can declare its isolation after static.
    func testAStaticListAllowsFurtherModifiers() throws {
        let source = """
            final class PriceTests: XCTestCase {
                func testTotal() {}
                static nonisolated(unsafe) let allTests = [("testTotal", testTotal)]
            }
            """
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), [],
                       "a declaration modifier hid the stored list")
    }

    /// Only a method of the declaring type can supply the tuple.
    func testAQualifiedMethodNamesItsOwner() throws {
        let source = """
            final class PriceTests: XCTestCase {
                static var allTests: [(String, (PriceTests) -> () -> Void)] {
                    [("testQualified", PriceTests.testQualified), ("testPlain", testPlain)]
                }
                func testQualified() {}
                func testPlain() {}
            }
            """
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: runner), [])
        let foreign = source.replacingOccurrences(of: "PriceTests.testQualified", with: "Other.testQualified")
        XCTAssertEqual(try AndroidSuite.unlisted(in: foreign, runner: runner), ["testQualified"])
    }

    /// Quotes, delimiters and apparent declarations inside literals never enter either list.
    func testALiteralIsOpaqueInEachRegistryFile() throws {
        let literals = ###"""
            let a = /"/
            let b = ##/" /# { /* " /##
            let c = #/
                " [ { func testGhost() {}
                /#
            let d = "\(String(describing: #/"/#))"
            let e = #"""
                testCase(PriceTests.allTests) " } /* func testExtra() {}
                """#
            let f = 6 / 3 / 2
            let g = 6/3/2
            let h = /a\/"/
            """###
        let source = """
            class PriceTests: XCTestCase {
                \(literals)
                func testTax() {}
                static let allTests = []
            }
            """
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: literals + "\n" + runner), ["testTax"])
        XCTAssertEqual(try AndroidSuite.unlisted(in: source, runner: literals + "\nlet testCases = []"),
                       ["testTax", "PriceTests"])
    }

    /// Unsupported source and dynamic lists stop preflight with the source path.
    func testARegistryRejectsUnreadableSource() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("Registry.swift")
        for text in ["let r = #/unfinished", "let testCases = makeCases()",
                     "let testCases = [testCase(PriceTests.allTests)].filter { _ in false }",
                     "class PriceTests: XCTestCase { func testTax() {} static var allTests: [Entry] { get { return makeList() } } }",
                     "class PriceTests: XCTestCase { func testTax() {} static let allTests = [makeEntry()] }",
                     "class PriceTests: XCTestCase { func `test value`() {} }",
                     "#if DEBUG\nlet testCases = []\n#endif"] {
            let source = text.hasPrefix("class ") ? text + "\n" + runner : text
            try Data(source.utf8).write(to: file)
            XCTAssertThrowsError(try AndroidSuite.unlisted(in: root, registry: file.lastPathComponent), text) { error in
                XCTAssertTrue((error as? ToolingError)?.message.contains("Registry.swift: Cannot read") == true)
            }
        }
    }

    /// A generated walk has no test methods until an extension declares one.
    func testAGeneratedWalkStillChecksItsExtensions() throws {
        var registry = AndroidTestRegistry()
        try registry.read("class PriceTests: XCTestCase { static var allTests: [Entry] { parts.map(makeEntry) } }")
        try registry.read(runner, runner: true)
        XCTAssertEqual(try registry.missing, [])
        try registry.read("extension PriceTests { func testTax() {} }")
        XCTAssertThrowsError(try registry.missing)
    }
}
