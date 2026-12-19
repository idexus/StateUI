// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import XCTest

final class AndroidSuiteTests: XCTestCase {
    /// A test its file's `allTests` leaves out, and a case the runner does not name, would never run: both are found.
    func testWhatNoListNamesIsFound() {
        let source = """
            final class AndroidSliderTests: XCTestCase {
                static let allTests = [("testValue", testValue)]
                func testValue() {}
                func testForgotten() {}
            }
            final class AndroidLostTests: XCTestCase {}
            """
        let runner = "testCase(AndroidSliderTests.allTests),"
        XCTAssertEqual(AndroidSuite.unlisted(in: source, runner: runner), ["testForgotten", "AndroidLostTests"])
        XCTAssertEqual(AndroidSuite.unlisted(in: "func testOne() {} (\"testOne\", testOne)", runner: ""), [])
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
}
