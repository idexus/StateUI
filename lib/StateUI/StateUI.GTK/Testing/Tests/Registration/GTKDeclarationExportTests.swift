// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What this runtime says about itself, written to lib/StateUI/exports/ and held to it (`GTKExports`): the registrations are
// the declaration, so nothing here can disagree with the code.

import Foundation
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
@_spi(Host) import StateUIConformance
import XCTest

@MainActor
final class GTKDeclarationExportTests: XCTestCase {
    /// The host with its backends, as an application registering them runs it.
    override func setUp() async throws {
        onUIThread { GTKBackends.registered }
    }

    /// The export is what the registry says, to the line.
    @MainActor
    func testWhatThisHostDeclaresIsWhatItExports() throws {
        try GTKExports.hold(GTKRealization.declaration.text, at: "gtk.txt")
    }

    /// The export is deterministic: the same registry writes the same text.
    @MainActor
    func testTheSameRegistryWritesTheSameText() {
        XCTAssertEqual(GTKRealization.declaration.text, GTKRealization.declaration.text)
    }

    /// Every name in the export is one the contracts declare.
    @MainActor
    func testEveryNameInTheExportIsOneTheContractsKnow() {
        let unknown = GTKRealization.declaration.undeclared

        XCTAssertTrue(
            unknown.isEmpty,
            "the GTK export names what no contract declares: "
                + unknown.map { "\($0.element).\($0.member)" }.joined(separator: ", "))
    }

    /// Every entry the host shows as unsupported is one its realization says it realizes none of, and none the
    /// registry makes is.
    @MainActor
    func testWhatThisHostShowsAsUnsupportedItSaysItRealizesNoneOf() {
        // A closure, not a key path: a key path through an existential metatype crashes Swift 6.4's SILGen.
        let types = LibraryContracts.elements.map { $0.nodeType }
        let unsupported = Set(types.filter { GTKRegistrations.registry.showsUnsupported($0) }.map(\.name))
        let made = Set(GTKRegistrations.registry.realization.elements.map(\.name))
        let unmade = Set(GTKRealization.unmade.map { $0.name })

        XCTAssertEqual(unsupported.subtracting(unmade).sorted(), [])
        XCTAssertEqual(made.intersection(unmade).sorted(), [])
    }

    /// The marks recorded of this host say what its register does today: a member realized since, in part, or no
    /// more, moves its mark with no change to the cases.
    /// Design: docs/design/contracts/dictionary.md#a-mark-the-register-moves
    @MainActor
    func testTheRecordedMarksAreWhatTheRegisterSaysToday() {
        let driver = GTKDriver()
        XCTAssertEqual(
            Conformance.outdated(
                on: "gtk", by: driver.register, byHost: driver.byHost, revisions: GTKExports.revisions,
                reading: GTKExports.marks),
            [], "run each family named again: stateui repo conformance run --host gtk --family <name> --record")
    }

    /// What this host wrote of its register by hand is true of the contracts: no record names what its owner does
    /// not declare, none is written twice, a partial one says what is missing and a never says why.
    @MainActor
    func testTheRegisterThisHostWroteIsTrueOfTheContracts() {
        XCTAssertEqual(GTKRealization.register.problems, [])
    }
}
