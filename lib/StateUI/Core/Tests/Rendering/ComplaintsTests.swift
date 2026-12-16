// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization
import XCTest
@_spi(Host) @testable import StateUI

/// What the library says when an application hands it something it cannot use.
@MainActor
final class ComplaintsTests: XCTestCase {
    func testWindowCaptureIsBoundedAndIndependentOfRouting() {
        let captured = WindowDiagnostics()
        captured.observing {
            for _ in 0..<1010 { complain("Repeated window complaint") }
        }
        XCTAssertEqual(captured.complaints.count, 1001)
        XCTAssertTrue(captured.complaints.last?.message.contains("dropped") == true)
        XCTAssertTrue(WindowDiagnostics().complaints.isEmpty)
    }

    /// An application routes the complaints where it wants them - each said once - and nil sends them back to the
    /// host's log, else the standard output.
    func testAComplaintGoesWhereTheApplicationRoutesIt() {
        let heard = Mutex<[String]>([])
        Complaints.route { complaint in heard.withLock { $0.append(complaint.message) } }
        defer { Complaints.route(to: nil) }

        complain("ComplaintsTests: routed once")
        complain("ComplaintsTests: routed once")

        XCTAssertEqual(heard.withLock { $0 }, ["ComplaintsTests: routed once"])
    }

    /// A complaint the application routes nowhere goes to the host's log; one it routes goes there alone.
    func testAComplaintTheApplicationRoutesNowhereGoesToTheHostsLog() {
        let host = Mutex<[String]>([])
        let application = Mutex<[String]>([])
        Complaints.routeByDefault { complaint in host.withLock { $0.append(complaint.message) } }
        defer { Complaints.routeByDefault(to: nil) }

        complain("ComplaintsTests: to the host's log")
        Complaints.route { complaint in application.withLock { $0.append(complaint.message) } }
        complain("ComplaintsTests: to the application")
        Complaints.route(to: nil)

        XCTAssertEqual(host.withLock { $0 }, ["ComplaintsTests: to the host's log"])
        XCTAssertEqual(application.withLock { $0 }, ["ComplaintsTests: to the application"])
    }

    /// A complaint reaches its route as a value: its code where it has one - written before its words - and nil
    /// with the words alone where the library has given it none yet.
    func testAComplaintCarriesItsCode() {
        let heard = Mutex<[Complaint]>([])
        Complaints.route { complaint in heard.withLock { $0.append(complaint) } }
        defer { Complaints.route(to: nil) }

        complain("ComplaintsTests: coded", code: .repeatedIdentity)
        complain("ComplaintsTests: with no code")

        let said = heard.withLock { $0 }
        XCTAssertEqual(said.map(\.code), [.repeatedIdentity, nil])
        XCTAssertEqual(said.map(\.message), ["ComplaintsTests: coded", "ComplaintsTests: with no code"])
        XCTAssertEqual(
            said.map(\.description), ["[REPEATED_IDENTITY] ComplaintsTests: coded", "ComplaintsTests: with no code"])
    }

    /// One code is said with many words - a new value in each: every one is heard, and the same words once.
    func testOneCodeIsSaidWithManyWordsEachOnce() {
        let heard = Mutex<[Complaint]>([])
        Complaints.route { complaint in heard.withLock { $0.append(complaint) } }
        defer { Complaints.route(to: nil) }

        complain("ComplaintsTests: element 1 gone", code: .elementGone)
        complain("ComplaintsTests: element 2 gone", code: .elementGone)
        complain("ComplaintsTests: element 1 gone", code: .elementGone)

        let said = heard.withLock { $0 }
        XCTAssertEqual(said.map(\.message), ["ComplaintsTests: element 1 gone", "ComplaintsTests: element 2 gone"])
        XCTAssertEqual(said.map(\.code), [.elementGone, .elementGone])
    }

    /// What the library itself says carries its code: two siblings of one identity, as the differ meets them.
    func testARepeatedIdentityIsSaidUnderItsCode() {
        let heard = Mutex<[Complaint]>([])
        Complaints.route { complaint in heard.withLock { $0.append(complaint) } }
        defer { Complaints.route(to: nil) }

        Renders().render(VStack {
            ForEach(["ComplaintsTests twin", "ComplaintsTests twin"]) { name in Text(name) }
        }.node)

        XCTAssertEqual(heard.withLock { $0 }.map(\.code), [.repeatedIdentity])
    }

    /// Every code is written its own way, as its member is named, and the handbook's table lists the codes the
    /// library declares - no other, none missing.
    func testEveryCodeIsItsOwnAndStandsInTheHandbook() throws {
        let declaration = /public static let ([A-Za-z]+) = Code\("([A-Z_]+)"\)/
        let declared = try SourceTree.text(in: "ComplaintCode.swift").matches(of: declaration)
            .map { (member: String($0.1), code: String($0.2)) }
        XCTAssertFalse(declared.isEmpty)
        XCTAssertEqual(Set(declared.map(\.code)).count, declared.count, "two codes are written alike")
        for (member, code) in declared {
            let spelled = code.split(separator: "_").enumerated()
                .map { $0.offset == 0 ? $0.element.lowercased() : $0.element.capitalized }.joined()
            XCTAssertEqual(member, spelled, "`\(code)` is the code of a member named otherwise")
        }

        let handbook = try String(
            contentsOf: SourceTree.repository.appendingPathComponent("docs/interface/composition-and-identity.md"),
            encoding: .utf8)
        let listed = handbook.matches(of: /\n\| `([A-Z_]+)` \|/).map { String($0.1) }
        XCTAssertEqual(listed.sorted(), declared.map(\.code).sorted(), "the handbook's table and the declared codes")
    }

    /// The things said are held to a number, so complaints naming ever new values cannot grow without end: past it,
    /// that is said once, and nothing more.
    func testWhatIsSaidStopsAtItsCap() {
        let heard = Mutex<[String]>([])
        let said = SaidOnce(cap: 2)
        said.route { complaint in heard.withLock { $0.append(complaint.message) } }

        for index in 0..<5 { said.say("complaint \(index)") }
        said.say("complaint 0")

        let lines = heard.withLock { $0 }
        XCTAssertEqual(lines.prefix(2), ["complaint 0", "complaint 1"])
        XCTAssertEqual(lines.count, 3, "the two, then one line saying the rest is not said")
        XCTAssertTrue(lines.last?.contains("not said") == true, lines.last ?? "")
    }

    /// A grid's cell that names none - a row or a column before the first, a span of none - is said once; the host
    /// stands the view in the nearest cell there is.
    func testACellNoGridHasIsSaid() {
        _ = Text("Before").gridRow(-1).gridColumn(-2).gridRowSpan(0).gridColumnSpan(-1)

        XCTAssertTrue(hasComplained("`gridRow(-1)` names none of a grid's rows"))
        XCTAssertTrue(hasComplained("`gridColumn(-2)` names none of a grid's columns"))
        XCTAssertTrue(hasComplained("`gridRowSpan(0)` spans no row"))
        XCTAssertTrue(hasComplained("`gridColumnSpan(-1)` spans no column"))
    }
}
