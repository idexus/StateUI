// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) @testable import StateUIConformance
import XCTest

/// A family of the cases a test hands it.
private enum Judged: ConformanceFamily {
    static let name = "Judged"
    nonisolated(unsafe) static var cases: [ConformanceCase] = []
}

/// A recorded mark and the register it was recorded under, moved apart.
@MainActor
final class RecordedMarksTests: XCTestCase {
    private let isOn = VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)
    private let toggled = VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)

    private func outdated(
        _ recorded: String..., by records: [HostRecord], mayProveAbsence: Bool = false
    ) throws -> [String] {
        Judged.cases = [
            ConformanceCase("reads", proves: [isOn]) { _ in },
            ConformanceCase("hears", proves: [toggled], needs: [isOn], mayProveAbsence: mayProveAbsence) { _ in },
        ]
        let verdicts = try XCTUnwrap(HostVerdict.read(recorded.joined(separator: "\n")))
        return Conformance.outdated(verdicts, of: Judged.self, by: HostRegister(records: records))
    }

    /// A GAP THE HOST FILLED IS NO GAP: the file still says "not realized", and what waited still waits.
    func testAMemberRealizedSinceIsNamed() throws {
        XCTAssertEqual(
            try outdated("Toggle.isOn: not realized", "Toggle.toggled: waits on Toggle.isOn",
                         by: [.complete(ToggleElementContract.isOn), .complete(ToggleElementContract.toggled)]),
            ["Toggle.isOn: not realized - and the register says Toggle.isOn: ✅",
             "Toggle.toggled: waits on Toggle.isOn - and the register says Toggle.toggled: ✅"])
    }

    /// A MEMBER REALIZED NO MORE KEEPS NO PROOF, whatever a run said of it.
    func testAMemberRealizedNoMoreIsNamed() throws {
        XCTAssertEqual(
            try outdated("Toggle.isOn: ✓ a copy", "Toggle.toggled: ✅", by: [.complete(ToggleElementContract.toggled)]),
            ["Toggle.isOn: ✓ a copy - and the register says Toggle.isOn: not realized",
             "Toggle.toggled: ✅ - and the register says Toggle.toggled: waits on Toggle.isOn"])
    }

    /// WHAT IS MISSING IS THE REGISTER'S TO SAY: a proof whole over a member realized in part, and one in part over
    /// other words.
    func testWhatIsMissingFollowsTheRegister() throws {
        let sound = HostRecord.partial(ToggleElementContract.toggled, missing: "A sound.")
        XCTAssertEqual(
            try outdated("Toggle.isOn: ✅", "Toggle.toggled: ✅", by: [.complete(ToggleElementContract.isOn), sound]),
            ["Toggle.toggled: ✅ - and the register says Toggle.toggled: ☑️ A sound."])
        XCTAssertEqual(
            try outdated("Toggle.isOn: ✅", "Toggle.toggled: ☑️ A light.", by: [.complete(ToggleElementContract.isOn), sound]),
            ["Toggle.toggled: ☑️ A light. - and the register says Toggle.toggled: ☑️ A sound."])
    }

    /// A RUN'S OWN WORD STANDS where its case runs still: failed, never here, or not to be read is no register's.
    func testWhatOnlyARunSaysStands() throws {
        let both: [HostRecord] = [.complete(ToggleElementContract.isOn), .complete(ToggleElementContract.toggled)]
        for word in ["❌ it failed", "cannot tap", "◐ cannot tap", "✓ a copy", "does not apply - nothing", "– never here"] {
            XCTAssertEqual(
                try outdated("Toggle.isOn: ✅", "Toggle.toggled: \(word)", by: both, mayProveAbsence: true), [], word)
        }
    }

    /// A MEMBER LEFT OUT, OR ONE NO CASE COVERS, IS NAMED.
    func testARecordOfOtherCasesIsNamed() throws {
        XCTAssertEqual(
            try outdated("Toggle.isOn: ✅", "Toggle.text: ✅",
                         by: [.complete(ToggleElementContract.isOn), .complete(ToggleElementContract.toggled)]),
            ["Toggle.text: ✅ - and no case of the family covers it", "Toggle.toggled: ✅ - and nothing is recorded"])
    }

    /// WHAT THE DRIVER READS THE HOST'S OWN WAY IS NO PROOF WHOLE where one case alone reads it back, and what it once read so for
    /// a reason it gives no more is no such proof either: each is named though the register says nothing of it.
    func testAMarkTheDriverReadsItsOwnWayIsNamed() throws {
        func outdated(_ recorded: String, beside: Bool = false, byHost: @escaping (String) -> String?) throws -> [String] {
            Judged.cases = [ConformanceCase("Toggle.isOn.\(ConformanceCase.readsBack)", proves: [isOn]) { _ in }]
                + (beside ? [ConformanceCase("turnsUnderTheHand", proves: [isOn]) { _ in }] : [])
            return Conformance.outdated(try XCTUnwrap(HostVerdict.read(recorded)), of: Judged.self, byHost: byHost)
        }
        let own: (String) -> String? = { $0 == "read isOn of Toggle" ? "a copy" : nil }

        XCTAssertEqual(try outdated("Toggle.isOn: ✅", byHost: own), ["Toggle.isOn: ✅ - and the driver says a copy"])
        XCTAssertEqual(try outdated("Toggle.isOn: ✅", beside: true, byHost: own), [], "the other case proves it")
        XCTAssertEqual(try outdated("Toggle.isOn: ✓ read isOn of Toggle: a copy", byHost: own), [])
        XCTAssertEqual(try outdated("Toggle.isOn: ✓ read isOn of Toggle: a photograph", byHost: own).count, 1)
        XCTAssertEqual(try outdated("Toggle.isOn: ✓ read isOn of Toggle: a copy", byHost: { _ in nil }).count, 1)
    }

    /// EVERY FAMILY'S FILES ARE READ, a family's parts to the last; one at another revision says so itself.
    func testEveryFamilysFilesAreRead() {
        var asked: [String] = []
        let named = Conformance.outdated(on: "nowhere", by: HostRegister(records: []), byHost: { _ in nil }, revisions: "") { name in
            asked.append(name)
            return ["Button-1", "Button-2"].contains(name) ? "# revision 7.7\nButton: ✅\n" : nil
        }

        XCTAssertEqual(asked.filter { $0.hasPrefix("Button-") }, ["Button-1", "Button-2", "Button-3"])
        XCTAssertEqual(named.count, Families.all.count - 1, "each family with no file, and never the stale one")
        XCTAssertTrue(named.contains("Spinner: no verdict is recorded"))
    }

    /// A NEVER REALIZED SINCE IS NAMED, and so is a proof by the host's own road over a member realized in part, and
    /// what waited on a member realized since: each is the register's word though a case runs now.
    func testARegistersWordIsNamedThoughItsCaseRunsNow() throws {
        let isOn = HostRecord.complete(ToggleElementContract.isOn)
        let sound = HostRecord.partial(ToggleElementContract.toggled, missing: "A sound.")
        XCTAssertEqual(
            try outdated("Toggle.isOn: ✅", "Toggle.toggled: – No sound here.", by: [isOn, sound]),
            ["Toggle.toggled: – No sound here. - and the register says Toggle.toggled: ☑️ A sound."])
        XCTAssertEqual(
            try outdated("Toggle.isOn: ✅", "Toggle.toggled: ✓ a copy", by: [isOn, sound]),
            ["Toggle.toggled: ✓ a copy - and the register says Toggle.toggled: ☑️ A sound."])
        for word in ["◐ waits on Toggle.isOn", "does not apply - its case covers Toggle.isOn too, which this host never has"] {
            XCTAssertEqual(
                try outdated("Toggle.isOn: ✅", "Toggle.toggled: \(word)", by: [isOn, .complete(ToggleElementContract.toggled)]),
                ["Toggle.toggled: \(word) - and the register says Toggle.toggled: ✅"])
        }
    }
}
