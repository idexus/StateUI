// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import XCTest

final class WebSuiteTests: XCTestCase {
    private let listed = [
        "StateUIWebTests.WebRelayTests/testOne", "StateUIWebTests.WebLookTests/testPaint",
        "StateUIWebTests.WebConformanceTests/testButton", "StateUIWebTests.WebConformanceTests/testSlider",
    ]

    /// Unfiltered, Node runs the host's own tests a page with a DOM enough for; a browser runs every conformance
    /// family and the host's classes that run a host.
    func testTheTestsSplitWhereTheyRun() {
        let (node, browser) = WebSuite.split(listed, filter: nil)
        XCTAssertEqual(node, ["StateUIWebTests.WebRelayTests/testOne"])
        XCTAssertTrue(browser.starts(with: ["StateUIWebTests.WebConformanceTests/testButton", "StateUIWebTests.WebConformanceTests/testSlider"]))
        XCTAssertTrue(browser.contains("StateUIWebTests.WebLookTests"))
    }

    /// Every family, as `conformance run --all` asks for the class whole, runs each in a program of its own: one
    /// program holding them all strands the handlers its later families resume.
    func testEveryFamilyRunsApartWhenTheClassIsAskedWhole() throws {
        XCTAssertTrue(WebSuite.split(listed, filter: try TestFilter(ConformanceRun.filter(for: .web, families: nil))) == ([], [
            "StateUIWebTests.WebConformanceTests/testButton", "StateUIWebTests.WebConformanceTests/testSlider"]))
    }

    /// A run says what it was asked for and lists nothing of - a family, a class, a test none of the listed - and a
    /// listing that came back empty, as a failed or a timed-out one does, lacks every family: no test ran, so the
    /// run cannot pass.
    func testWhatIsListedNothingOfIsSaid() throws {
        XCTAssertEqual(WebSuite.missing(listed, filter: nil), [])
        XCTAssertEqual(WebSuite.missing(listed, filter: try TestFilter("Button,WebLookTests,WebRelayTests/testOne")), [])
        XCTAssertEqual(WebSuite.missing(listed, filter: try TestFilter("Bogus,Slider")), ["Bogus"])
        XCTAssertEqual(WebSuite.missing([], filter: nil), ["WebConformanceTests"])
        XCTAssertEqual(WebSuite.missing([], filter: try TestFilter(ConformanceRun.filter(for: .web, families: ["Button"]))), ["Button"])
    }

    /// A name is listed only whole: a family, class or test whose name another's begins with stands in for nothing.
    func testANameIsListedOnlyWhole() throws {
        let listed = ["StateUIWebTests.WebConformanceTests/testButtonMenu2", "StateUIWebTests.WebLookTestsExtra/testPaint",
                      "StateUIWebTests.WebRelayTests/testOneMore"]
        let missing = WebSuite.missing(listed, filter: try TestFilter("Button,WebLookTests,WebRelayTests/testOne,ButtonMenu"))
        XCTAssertEqual(Set(missing), ["Button", "WebLookTests", "WebRelayTests/testOne"])
    }

    /// A browser class's test, named whole, runs in the browser, and a Node class whose name begins the same in Node.
    func testATestNamedWholeRunsWhereItsClassRuns() throws {
        let (browser, node) = ("StateUIWebTests.WebLookTests/testPaint", "StateUIWebTests.WebLookTestsExtra/testOther")
        let listed = [browser, "StateUIWebTests.WebLookTests/testColors", node]
        let filter = try TestFilter("WebLookTests/testPaint, WebLookTestsExtra/testOther")
        XCTAssertEqual(WebSuite.missing(listed, filter: filter), [])
        XCTAssertTrue(WebSuite.split(listed, filter: filter) == ([node], [browser]))
    }

    /// A filter names a family, a class or a test, which runs where it belongs.
    func testAFilterRunsWhereItBelongs() throws {
        XCTAssertTrue(WebSuite.split(listed, filter: try TestFilter("Button")) == ([], ["StateUIWebTests.WebConformanceTests/testButton"]))
        XCTAssertTrue(WebSuite.split(listed, filter: try TestFilter("WebLookTests")) == ([], ["StateUIWebTests.WebLookTests"]))
        XCTAssertTrue(WebSuite.split(listed, filter: try TestFilter("WebRelayTests/testOne")) == (["StateUIWebTests.WebRelayTests/testOne"], []))
        // Families, a list of them: each its test, or its parts.
        let parted = listed + ["StateUIWebTests.WebConformanceTests/testVisualElement1", "StateUIWebTests.WebConformanceTests/testVisualElement2",
                               "StateUIWebTests.WebConformanceTests/testButtonMenu"]
        XCTAssertTrue(WebSuite.split(parted, filter: try TestFilter("Button,VisualElement")) == ([], [
            "StateUIWebTests.WebConformanceTests/testButton", "StateUIWebTests.WebConformanceTests/testVisualElement1",
            "StateUIWebTests.WebConformanceTests/testVisualElement2"]))
    }
}
