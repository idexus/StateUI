// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import XCTest

final class WebSuiteTests: XCTestCase {
    /// A browser or Node selector requires the inventory's actual scalar spelling.
    func testAWebMethodCannotSelectItsCanonicalEquivalent() throws {
        let web = try selection
        for type in ["PriceTests", try XCTUnwrap(web.inBrowser.first)] {
            let selected = type + "/testCaf\u{E9}"
            let other = web.plan.product + "." + type + "/testCafe\u{301}"
            XCTAssertEqual(try web.resolve([other], filter: TestFilter(selected)).missing, [selected])
        }
    }

    /// A configured browser class and its exact selectors use the names already accepted by Node.
    func testABrowserClassUsesTheSameNameAsTheListing() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try RepositoryPlanTests.copyPlan(to: root)
        let plan = try HostTestPlan(root, .web)
        let browser = plan.package.appendingPathComponent(try XCTUnwrap(plan.entry.browser))
        try FileManager.default.createDirectory(at: browser.deletingLastPathComponent(), withIntermediateDirectories: true)
        try #"{"schemaVersion":1,"classes":["Price$Tests"]}"#.write(to: browser, atomically: true, encoding: .utf8)
        let prefix = plan.product + "."
        let name = "Price$Tests/testPrice$USD"
        let listed = [prefix + plan.conformance + "/testOne", prefix + name]
        XCTAssertEqual(try selection.resolve(listed, filter: nil).runs.node, [prefix + name])
        let web = try WebTestSelection(plan)
        XCTAssertEqual(web.resolve(listed, filter: nil).missing, [])
        XCTAssertTrue(web.resolve(listed, filter: nil).runs.browser.contains(prefix + "Price$Tests"))
        XCTAssertEqual(try web.resolve(listed, filter: TestFilter(name)).runs.browser, [prefix + name])
    }

    /// The exact spelling of a listed method also selects it.
    func testAnExactWebSelectorCanAskForALegalListedMethod() throws {
        let web = try selection
        for name in ["PriceTests/testPrice$USD", "Price$Tests/testValue", "²Tests/test²", "Case/\u{200D}test"] {
            let id = web.plan.product + "." + name
            XCTAssertEqual(web.resolve([id], filter: nil).runs.node, [id])
            XCTAssertEqual(try web.resolve([id], filter: TestFilter(name)).runs.node, [id])
        }
    }

    /// The compiler accepts a dollar after the head of either name in an XCTest ID.
    func testADollarInPrice$USD() throws {
        let web = try selection
        let prefix = web.plan.product + "."
        let others = ([web.plan.conformance] + web.inBrowser).map { prefix + $0 + "/testFirst" }
        let method = String(#function.dropLast(2))
        XCTAssertEqual(method, "testADollarInPrice$USD")
        let ids = [prefix + "PriceTests/" + method, prefix + "Price$Tests/testValue"]
        let result = web.resolve(others + ids, filter: nil)
        XCTAssertEqual(result.missing, [])
        XCTAssertEqual(result.runs.node.map { Array($0.utf8) }, ids.map { Array($0.utf8) })
    }

    /// An invalid byte cannot supply the only method of a configured browser class.
    func testAnInvalidByteCannotSupplyABrowserMethod() throws {
        let web = try selection
        let type = try XCTUnwrap(web.inBrowser.first)
        let prefix = web.plan.product + "."
        let others = ([web.plan.conformance] + web.inBrowser.filter { $0 != type }).map { prefix + $0 + "/testFirst" }
        var lines = OutputLines()
        let invalid = try XCTUnwrap(lines.take(Array((prefix + type + "/").utf8) + [0xFF, 0x0A]).first)
        XCTAssertEqual(invalid, prefix + type + "/\u{FFFD}")
        let result = web.resolve(others + [invalid], filter: nil)
        XCTAssertEqual(result.missing, [invalid, type])
        XCTAssertFalse(result.runs.browser.contains(prefix + type))
    }

    /// XCTest discovers a compiled Swift name containing a superscript. Node receives its original bytes.
    func testAreaInM²() throws {
        let web = try selection
        let method = String(#function.dropLast(2))
        XCTAssertEqual(method, "testAreaInM²")
        let id = "\(web.plan.product).AreaTests/\(method)"
        let others = ([web.plan.conformance] + web.inBrowser).map { "\(web.plan.product).\($0)/testFirst" }
        let result = web.resolve(others + [id], filter: nil)
        XCTAssertEqual(result.missing, [], "a Swift method was rejected")
        XCTAssertEqual(result.runs.node.map { Array($0.utf8) }, [Array(id.utf8)], "Node lost the method")
    }

    /// Swift heads can join the preceding separator in a grapheme. Combining marks need a head.
    func testASwiftNameStartsAtTheScalarAfterTheSeparator() throws {
        let web = try selection
        let valid = ["Case/\u{FFF8}", "Case/\u{1FFFD}", "²Tests/test²", "Case/test\u{20D0}", "Case/\u{200D}test", "\u{200D}Case/test"]
        let invalid = ["$Case/test", "Case/$test", "Case/\u{FFF9}", "Case/a\u{FFFD}",
                       "Case/\u{301}bad", "Case/\u{20D0}bad", "Case/\u{1FFFE}", "Case/_"]
        let prefix = web.plan.product + "."
        let others = ([web.plan.conformance] + web.inBrowser).map { prefix + $0 + "/testFirst" }
        let result = web.resolve(others + (valid + invalid).map { prefix + $0 }, filter: nil)
        XCTAssertEqual(result.missing, invalid.map { prefix + $0 })
        XCTAssertEqual(result.runs.node.map { Array($0.utf8) }, valid.map { Array((prefix + $0).utf8) })
    }

    /// A parenthesized empty argument list alone names no test method.
    func testABrowserClassNeedsAMethodIdentifier() throws {
        let web = try selection
        let name = try XCTUnwrap(web.inBrowser.first(where: { $0.hasSuffix("Tests") }))
        let id = "\(web.plan.product).\(name)/()"
        let filter = try TestFilter(name)
        let result = web.resolve([id], filter: filter)
        XCTAssertEqual(result.missing, [name], "punctuation supplied the missing class")
        XCTAssertTrue(result.runs.browser.isEmpty, "a class without a method was scheduled")
        let controls = ([web.plan.conformance] + web.inBrowser.filter { $0 != name }).map {
            "\(web.plan.product).\($0)/testReal"
        }
        let all = web.resolve(controls + [id], filter: nil)
        XCTAssertTrue(all.missing.contains(id))
        XCTAssertTrue(all.missing.contains(name), "an unfiltered run credited an empty method")
    }

    /// Node receives the listed scalars even when a precomposed spelling compares equal.
    func testADecomposedNameReachesNodeByteForByte() throws {
        let web = try selection
        let id = "\(web.plan.product).E\u{301}cranTests/testE\u{301}cran"
        let result = web.resolve([id], filter: nil)
        XCTAssertEqual(result.runs.node.map { Array($0.utf8) }, [Array(id.utf8)])
    }

    /// Discovery preserves the Unicode spelling of each listed Node method.
    func testAnUnfilteredNodeSuiteKeepsAUnicodeClass() throws {
        let plan = try HostTestPlan(RepositoryPlanTests.root, .web)
        let web = try WebTestSelection(plan)
        let methods = ["ÉcranTests/testPaint", "画面/描画", "🎨Tests/testColor"].map { "\(plan.product).\($0)" }
        let listed = methods + ["\(plan.product).\(plan.conformance)/testButton"]
            + web.inBrowser.map { "\(plan.product).\($0)/testOther" }
        let result = web.resolve(listed, filter: nil)
        XCTAssertEqual(result.missing, [])
        XCTAssertEqual(result.runs.node, methods, "a listed Node class disappeared")
    }

    /// A malformed method in the product listing cannot silently disappear from an unfiltered run.
    func testAnUnroutableMethodIsReportedByID() throws {
        let web = try selection
        let product = web.plan.product
        let ids = ["/testA", "Cases/", "Cases/testA/extra", "Cases/testA,testB", "()/testA",
                   "Cases/testA()", "Cases/12", "1Bad/testA", "Cases/a-b", "Cases/!!!"].map { "\(product).\($0)" }
        let listed = ([web.plan.conformance] + web.inBrowser).map { "\(product).\($0)/testOne" }
        let result = web.resolve(listed + ids, filter: nil)
        XCTAssertEqual(result.missing, ids)
        XCTAssertTrue(result.runs.node.isEmpty)
    }

    private var selection: WebTestSelection {
        get throws { try WebTestSelection(HostTestPlan(RepositoryPlanTests.root, .web)) }
    }

    func testOneToolReadsEachCheckoutsOwnBrowserAndDocumentationTests() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try RepositoryPlanTests.copyPlan(to: root)
        let manifest = root.appendingPathComponent(TestManifest.name)
        let original = try String(contentsOf: manifest, encoding: .utf8)
        let plan = try HostTestPlan(root, .web)
        try FileManager.default.createDirectory(at: plan.package, withIntermediateDirectories: true)
        let browser = plan.package.appendingPathComponent(try XCTUnwrap(plan.entry.browser))
        for name in ["FirstTests", "SecondTests", "Price$Tests"] {
            try original.replacingOccurrences(of: "ControlDictionaryTests", with: name)
                .write(to: manifest, atomically: true, encoding: .utf8)
            try #"{"schemaVersion":1,"classes":["\#(name)"]}"#.write(to: browser, atomically: true, encoding: .utf8)
            let current = try WebTestSelection(plan)
            let test = "\(plan.product).\(name)/testOne"
            let selected = try current.resolve([test], filter: TestFilter(name)).runs
            XCTAssertEqual(selected.browser, ["\(plan.product).\(name)"])
            XCTAssertTrue(selected.node.isEmpty)
            let expression = try XCTUnwrap(TestManifest(root).check("docs.check").arguments.last)
            XCTAssertNotNil(test.range(of: expression, options: .regularExpression), expression)
        }
    }

    private let listed = [
        "StateUIWebTests.WebRelayTests/testOne", "StateUIWebTests.WebLookTests/testPaint",
        "StateUIWebTests.WebConformanceTests/testButton", "StateUIWebTests.WebConformanceTests/testSlider",
    ]

    /// Unfiltered, Node runs the host's own tests a page with a DOM enough for; a browser runs every conformance
    /// family and the host's classes that run a host.
    func testTheTestsSplitWhereTheyRun() throws {
        let (node, browser) = try selection.resolve(listed, filter: nil).runs
        XCTAssertEqual(node, ["StateUIWebTests.WebRelayTests/testOne"])
        XCTAssertTrue(browser.starts(with: ["StateUIWebTests.WebConformanceTests/testButton", "StateUIWebTests.WebConformanceTests/testSlider"]))
        XCTAssertTrue(browser.contains("StateUIWebTests.WebLookTests"))
    }

    /// Every family, as `conformance run --all` asks for the class whole, runs each in a program of its own: one
    /// program holding them all strands the handlers its later families resume.
    func testEveryFamilyRunsApartWhenTheClassIsAskedWhole() throws {
        XCTAssertTrue(try selection.resolve(listed, filter: try TestFilter(HostTestPlan(RepositoryPlanTests.root, .web).filter(nil))).runs == ([], [
            "StateUIWebTests.WebConformanceTests/testButton", "StateUIWebTests.WebConformanceTests/testSlider"]))
    }

    /// A run says what it was asked for and lists nothing of - a family, a class, a test none of the listed - and a
    /// listing that came back empty, as a failed or a timed-out one does, lacks every family: no test ran, so the
    /// run cannot pass.
    func testWhatIsListedNothingOfIsSaid() throws {
        let browser = try selection.inBrowser.map { "StateUIWebTests.\($0)/testOne" }
        XCTAssertEqual(try selection.resolve(listed + browser, filter: nil).missing, [])
        XCTAssertEqual(try selection.resolve(listed, filter: try TestFilter("Button,WebLookTests,WebRelayTests/testOne")).missing, [])
        XCTAssertEqual(try selection.resolve(listed, filter: try TestFilter("Bogus,Slider")).missing, ["Bogus"])
        XCTAssertEqual(try selection.resolve([], filter: nil).missing, try ["WebConformanceTests"] + selection.inBrowser)
        XCTAssertEqual(try selection.resolve([], filter: try TestFilter(HostTestPlan(RepositoryPlanTests.root, .web).filter(["Button"]))).missing, ["Button"])
    }

    /// A name is listed only whole: a family, class or test whose name another's begins with stands in for nothing.
    func testANameIsListedOnlyWhole() throws {
        let listed = ["StateUIWebTests.WebConformanceTests/testButtonMenu2", "StateUIWebTests.WebLookTestsExtra/testPaint",
                      "StateUIWebTests.WebRelayTests/testOneMore"]
        let missing = try selection.resolve(listed, filter: try TestFilter("Button,WebLookTests,WebRelayTests/testOne,ButtonMenu")).missing
        XCTAssertEqual(Set(missing), ["Button", "WebLookTests", "WebRelayTests/testOne"])
    }

    /// A browser class's test, named whole, runs in the browser, and a Node class whose name begins the same in Node.
    func testATestNamedWholeRunsWhereItsClassRuns() throws {
        let (browser, node) = ("StateUIWebTests.WebLookTests/testPaint", "StateUIWebTests.WebLookTestsExtra/testOther")
        let listed = [browser, "StateUIWebTests.WebLookTests/testColors", node]
        let filter = try TestFilter("WebLookTests/testPaint, WebLookTestsExtra/testOther")
        XCTAssertEqual(try selection.resolve(listed, filter: filter).missing, [])
        XCTAssertTrue(try selection.resolve(listed, filter: filter).runs == ([node], [browser]))
    }

    /// A filter names a family, a class or a test, which runs where it belongs.
    func testAFilterRunsWhereItBelongs() throws {
        XCTAssertTrue(try selection.resolve(listed, filter: try TestFilter("Button")).runs == ([], ["StateUIWebTests.WebConformanceTests/testButton"]))
        XCTAssertTrue(try selection.resolve(listed, filter: try TestFilter("WebLookTests")).runs == ([], ["StateUIWebTests.WebLookTests"]))
        XCTAssertTrue(try selection.resolve(listed, filter: try TestFilter("WebRelayTests/testOne")).runs == (["StateUIWebTests.WebRelayTests/testOne"], []))
        // Families, a list of them: each its test, or its parts.
        let parted = listed + ["StateUIWebTests.WebConformanceTests/testVisualElement1", "StateUIWebTests.WebConformanceTests/testVisualElement2",
                               "StateUIWebTests.WebConformanceTests/testButtonMenu"]
        XCTAssertTrue(try selection.resolve(parted, filter: try TestFilter("Button,VisualElement")).runs == ([], [
            "StateUIWebTests.WebConformanceTests/testButton", "StateUIWebTests.WebConformanceTests/testVisualElement1",
            "StateUIWebTests.WebConformanceTests/testVisualElement2"]))
    }

    /// AN UNFILTERED RUN LACKS NO BROWSER CLASS UNSEEN: a class the manifest's browser order names and the package
    /// no longer lists is missing, as the conformance class is, never run as none.
    func testAnUnfilteredListingLacksABrowserClassItHoldsNot() throws {
        let plan = try HostTestPlan(RepositoryPlanTests.root, .web)
        let selection = try WebTestSelection(plan)
        let first = try XCTUnwrap(selection.inBrowser.first)
        let listed = ["\(plan.product).\(plan.conformance)/testButton"]
        XCTAssertEqual(selection.resolve(listed, filter: nil).missing, selection.inBrowser)
        let whole = listed + selection.inBrowser.map { "\(plan.product).\($0)/testOne" }
        XCTAssertEqual(selection.resolve(whole, filter: nil).missing, [], "every class listed: \(first) among them")
    }

    /// A CLASS THE BROWSER RUNS IS A CLASS: a conformance test named like a missing browser class stands in for none.
    func testABrowserClassIsNoConformanceTestOfItsName() throws {
        let plan = try HostTestPlan(RepositoryPlanTests.root, .web)
        let selection = try WebTestSelection(plan)
        let missing = try XCTUnwrap(selection.inBrowser.first)
        var listed = selection.inBrowser.dropFirst().map { "\(plan.product).\($0)/testOther" }
        listed.append("\(plan.product).\(plan.conformance)/test\(missing)")
        XCTAssertEqual(selection.resolve(listed, filter: nil).missing, [missing])
    }

    /// A CLASS A FILTER NAMES STAYS A CLASS: missing, it is said - never stood in for by a conformance test of its name -
    /// and listed, it runs, not that test.
    func testAClassAFilterNamesStaysAClass() throws {
        let plan = try HostTestPlan(RepositoryPlanTests.root, .web)
        let web = try WebTestSelection(plan)
        let name = try XCTUnwrap(web.inBrowser.first)
        let filter = try TestFilter(name)
        let method = "\(plan.product).\(plan.conformance)/test\(name)"
        XCTAssertEqual(web.resolve([method], filter: filter).missing, [name], "an explicit class is missing")
        let requested = "\(plan.product).\(name)"
        XCTAssertEqual(web.resolve([method, requested + "/testReal"], filter: filter).runs.browser,
                       [requested], "run the actual class when both exist")
    }

    /// A CLASS IS LISTED BY ITS TESTS: a heading with no test under it lists none.
    func testAClassHeadingAloneListsNoTest() throws {
        let plan = try HostTestPlan(RepositoryPlanTests.root, .web)
        let web = try WebTestSelection(plan)
        let name = try XCTUnwrap(web.inBrowser.first)
        let listed = ["\(plan.product).\(plan.conformance)/testButton", "\(plan.product).\(name)"]
            + web.inBrowser.dropFirst().map { "\(plan.product).\($0)/testOther" }
        XCTAssertEqual(web.resolve(listed, filter: nil).missing, [name], "the class has no listed method")
    }

    /// A listed class needs a method after the slash.
    func testASeparatorAloneListsNoMethod() throws {
        let plan = try HostTestPlan(RepositoryPlanTests.root, .web)
        let web = try WebTestSelection(plan)
        let name = try XCTUnwrap(web.inBrowser.first)
        let listed = ["\(plan.product).\(name)/"]
        let result = web.resolve(listed, filter: try TestFilter(name))
        XCTAssertEqual(result.missing, [name], "the method name is empty")
        XCTAssertTrue(result.runs.browser.isEmpty)
    }

    /// A configured class has its own inventory even when a family shares its name.
    func testAnUnfilteredBrowserEntryIsAlwaysAClass() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("web-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try RepositoryPlanTests.copyPlan(to: root)
        let plan = try HostTestPlan(root, .web)
        try FileManager.default.createDirectory(at: plan.package, withIntermediateDirectories: true)
        let file = plan.package.appendingPathComponent(try XCTUnwrap(plan.entry.browser))
        try Data(#"{"schemaVersion":1,"classes":["Paint"]}"#.utf8).write(to: file)
        let web = try WebTestSelection(plan)
        let live = "\(plan.product).\(plan.conformance)/testButton"
        let family = "\(plan.product).\(plan.conformance)/testPaint"
        let paint = "\(plan.product).Paint/testColors"
        XCTAssertEqual(web.resolve([live, paint], filter: nil).missing, [], "the configured class has a method")
        XCTAssertEqual(web.resolve([live, family], filter: nil).missing, ["Paint"], "a family hid the missing browser class")
        XCTAssertEqual(try web.resolve([live, family], filter: TestFilter("Paint")).missing, [])
    }
}
