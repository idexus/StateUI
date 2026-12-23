// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAndroid
@_spi(Host) import StateUIConformance
import XCTest

/// What this host declares, written where the stateui tool reads it from and holds `lib/StateUI/exports/` to it.
final class AndroidDeclarationExportTests: XCTestCase {
    static var allTests: [(String, (AndroidDeclarationExportTests) -> () throws -> Void)] {
        [
            ("testWhatThisHostDeclaresIsWrittenForTheExport", testWhatThisHostDeclaresIsWrittenForTheExport),
            ("testTheRegisterThisHostWroteIsTrueOfTheContracts", testTheRegisterThisHostWroteIsTrueOfTheContracts),
            ("testTheRecordedMarksAreWhatTheRegisterSaysToday", testTheRecordedMarksAreWhatTheRegisterSaysToday),
        ]
    }

    /// The registry's declaration, every name one the contracts know, written as text.
    func testWhatThisHostDeclaresIsWrittenForTheExport() throws {
        try onMainActor {
            let declaration = AndroidRealization.declaration

            XCTAssertTrue(
                declaration.undeclared.isEmpty,
                "the Android export names what no contract declares: "
                    + declaration.undeclared.map { "\($0.element).\($0.member)" }.joined(separator: ", "))
            XCTAssertEqual(declaration.text, declaration.text)

            try TestFiles.write(declaration.text, to: "android.txt")
        }
    }

    /// The marks recorded of this host - the stateui tool lays them beside the tests, as the device reads no
    /// repository - say what its register does today: a member realized since, in part, or no more, moves its mark
    /// with no change to the cases.
    /// Design: docs/design/contracts/dictionary.md#a-mark-the-register-moves
    func testTheRecordedMarksAreWhatTheRegisterSaysToday() throws {
        try onMainActor {
            let revisions = try XCTUnwrap(TestFiles.read("recorded/revisions.txt"), "run through stateui, which lays the marks here")
            XCTAssertEqual(
                Conformance.outdated(
                    on: "android", by: AndroidRealization.register, byHost: AndroidDriver().byHost, revisions: revisions
                ) {
                    TestFiles.read("recorded/android/\($0).txt")
                }, [], "run each family named again: stateui repo conformance run --host android --family <name> --record")
        }
    }

    /// What this host wrote of its register by hand is true of the contracts: no record names what its owner does
    /// not declare, none is written twice, a partial one says what is missing and a never says why.
    func testTheRegisterThisHostWroteIsTrueOfTheContracts() {
        onMainActor {
            XCTAssertEqual(AndroidRealization.register.problems, [])
        }
    }
}
