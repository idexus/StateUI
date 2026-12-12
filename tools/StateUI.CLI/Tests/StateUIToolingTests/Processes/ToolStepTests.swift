// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class ToolStepTests: XCTestCase {
    /// A step that failed is told by how it ended: its status, the signal, the limit it ran past, or its cancellation.
    func testAFailedStepSaysHowItEnded() {
        XCTAssertEqual(ToolStep.ending(ProcessResult(termination: .exited(3)), limit: .seconds(5)), "it exited with status 3")
        XCTAssertEqual(ToolStep.ending(ProcessResult(termination: .signaled(9)), limit: .seconds(5)), "signal 9 ended it")
        XCTAssertEqual(
            ToolStep.ending(ProcessResult(termination: .signaled(9), stop: .timeout), limit: .seconds(300)),
            "it ran past \(Duration.seconds(300))")
        XCTAssertEqual(
            ToolStep.ending(ProcessResult(termination: .signaled(15), stop: .cancellation), limit: .seconds(5)),
            "it was cancelled")
    }

    /// A step that fails saying nothing still says how it ended.
    func testAStepFailingInSilenceSaysHowItEnded() async throws {
        #if os(Windows)
        throw XCTSkip("the silent program is a shell's")
        #else
        do {
            try await ToolStep.run(.path("/bin/sh"), ["-c", "exit 3"])
            XCTFail("a failing step passed")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .toolFailed)
            XCTAssertTrue(error.message.hasPrefix("sh -c refused - it exited with status 3"), error.message)
        }
        #endif
    }

    /// A step that succeeds hands back what it printed to its standard output, a line each, and nothing of its errors.
    func testAStepHandsBackItsStandardOutput() async throws {
        #if os(Windows)
        throw XCTSkip("the printing program is a shell's")
        #else
        let said = try await ToolStep.run(.path("/bin/sh"), ["-c", "echo one; echo noise >&2; echo two"])
        XCTAssertEqual(said, "one\ntwo")
        #endif
    }

    /// A step is named by its program and what it was asked first; xcrun's by the program it ran and what that was
    /// asked; adb's past the device it was pointed at, its shell's by the program the shell ran.
    func testAStepIsNamedByWhatItWasAsked() {
        XCTAssertEqual(ToolStep.name("codesign", asked: ["--sign", "-", "App.app"]), "codesign --sign")
        XCTAssertEqual(ToolStep.name("xcrun", asked: ["simctl", "boot", "iPhone"]), "xcrun simctl boot")
        XCTAssertEqual(ToolStep.name("adb", asked: ["-s", "emulator-5554", "install", "-r", "app.apk"]), "adb install")
        XCTAssertEqual(
            ToolStep.name("adb", asked: ["-s", "190a991d", "shell", "am", "start", "-W", "-n", "dev.app/.Main"]),
            "adb shell am")
        XCTAssertEqual(ToolStep.name("adb", asked: ["devices"]), "adb devices")
    }

    /// A step xcrun runs is named by the program it ran and what that was asked.
    func testAStepOfXcrunIsNamedByItsProgram() async throws {
        #if os(macOS)
        do {
            try await ToolStep.run(.name("xcrun"), ["simctl", "spawn", "no-such-device", "true"])
            XCTFail("a failing step passed")
        } catch let error as ToolingError {
            XCTAssertTrue(error.message.hasPrefix("xcrun simctl spawn refused - it exited with status"), error.message)
        }
        #else
        throw XCTSkip("xcrun is a Mac's")
        #endif
    }
}
