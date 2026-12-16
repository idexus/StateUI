// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class PackageTestsTests: XCTestCase {
    let a = TestEntry(id: "M.OneTests/testA", name: "OneTests/testA", selectors: ["OneTests", "OneTests/testA"])
    let b = TestEntry(id: "M.OtherOneTests/testB", name: "OtherOneTests/testB", selectors: ["OtherOneTests", "OtherOneTests/testB"])

    func testEverySelectorMustMatch() throws {
        XCTAssertThrowsError(try PackageTests.select([a, b], names: ["OneTests", "Bogus"], ids: nil))
        XCTAssertEqual(try PackageTests.select([a, b], names: ["OneTests", "OneTests/testA"], ids: nil), [a.id])
        XCTAssertEqual(try PackageTests.select([a, b], names: nil, ids: [b.id]), [b.id])
        XCTAssertThrowsError(try PackageTests.select([a, a], names: nil, ids: [a.id]))
        let other = TestEntry(id: "N.OneTests/testA", name: a.name, selectors: a.selectors)
        XCTAssertThrowsError(try PackageTests.select([a, other], names: ["OneTests"], ids: nil))
        XCTAssertThrowsError(try PackageTests.select([a, b], names: nil, ids: ["missing"]))
    }

    func testEverySelectedTestMustFinishExactlyOnce() {
        let darwin = "Test Case '-[M.OneTests testA]' passed (0 seconds)"
        let portable = "Test Case 'OtherOneTests.testB' passed (0 seconds)"
        let ids = [a.id, b.id]
        XCTAssertTrue(PackageTests.results(ids, lines: [darwin, portable], succeeded: true).allSatisfy(\.passed))
        for lines in [[darwin], [darwin, darwin], [darwin, portable, portable], [darwin, "Test Case 'OtherOneTests.testB' skipped"]] {
            XCTAssertFalse(PackageTests.results(ids, lines: lines, succeeded: true).allSatisfy(\.passed))
        }
        let event = #"{"payload":{"kind":"testEnded","testID":"M.OneTests/testA/File.swift:8:2"}}"#
        XCTAssertTrue(PackageTests.results([a.id], lines: [], succeeded: true, events: event).allSatisfy(\.passed))
    }
}
