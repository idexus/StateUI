// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What this runtime says about itself, written to lib/StateUI/exports/ and held to it (`UIKitExports`): the registrations are
// the declaration, so nothing here can disagree with the code.

import Foundation
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance
import XCTest

@MainActor
final class UIKitDeclarationExportTests: XCTestCase {
    /// The export is what the registry says, to the line.
    @MainActor
    func testWhatThisHostDeclaresIsWhatItExports() throws {
        try UIKitExports.hold(UIKitRealization.declaration.text, at: "uikit.txt")
    }

    /// The export is deterministic: the same registry writes the same text.
    @MainActor
    func testTheSameRegistryWritesTheSameText() {
        XCTAssertEqual(UIKitRealization.declaration.text, UIKitRealization.declaration.text)
    }

    /// Every name in the export is one the contracts declare.
    @MainActor
    func testEveryNameInTheExportIsOneTheContractsKnow() {
        let unknown = UIKitRealization.declaration.undeclared

        XCTAssertTrue(
            unknown.isEmpty,
            "the UIKit export names what no contract declares: "
                + unknown.map { "\($0.element).\($0.member)" }.joined(separator: ", "))
    }

    /// Every entry the host shows as unsupported is one its realization says it realizes none of, and none the
    /// registry makes is.
    @MainActor
    func testWhatThisHostShowsAsUnsupportedItSaysItRealizesNoneOf() {
        // A closure, not a key path: a key path through an existential metatype crashes Swift 6.4's SILGen.
        let types = LibraryContracts.elements.map { $0.nodeType }
        let unsupported = Set(types.filter { UIKitRegistrations.registry.showsUnsupported($0) }.map(\.name))
        let made = Set(UIKitRegistrations.registry.realization.elements.map(\.name))
        let unrealized = Set(UIKitRealization.unrealized.map { $0.name })

        XCTAssertEqual(unsupported.subtracting(unrealized).sorted(), [])
        XCTAssertEqual(made.intersection(unrealized).sorted(), [])
    }

    /// The marks recorded of this host say what its register does today: a member realized since, in part, or no
    /// more, moves its mark with no change to the cases.
    /// Design: docs/design/contracts/dictionary.md#a-mark-the-register-moves
    @MainActor
    func testTheRecordedMarksAreWhatTheRegisterSaysToday() {
        let driver = UIKitDriver()
        XCTAssertEqual(
            Conformance.outdated(
                on: "uikit", by: driver.register, byHost: driver.byHost, revisions: UIKitExports.revisions,
                reading: UIKitExports.marks),
            [], "run each family named again: stateui repo conformance run --host uikit --family <name> --record")
    }

    /// What this host wrote of its register by hand is true of the contracts: no record names what its owner does
    /// not declare, none is written twice, a partial one says what is missing and a never says why.
    @MainActor
    func testTheRegisterThisHostWroteIsTrueOfTheContracts() {
        XCTAssertEqual(UIKitRealization.register.problems, [])
    }
}
