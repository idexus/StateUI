// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// One filter on every host: names a comma apart, each a class, a class's test or a conformance family.
final class TestFilterTests: XCTestCase {
    /// Two spellings in one report remain independently selectable in either order.
    func testAReportKeepsEveryDistinctScalarSpelling() throws {
        let names = ["Caf\u{E9}Tests", "Cafe\u{301}Tests"]
        let lines = names.map { "Test Case '\($0).testPrice' passed" }
        let reports = TestReport(lines, runner: .android).names
        XCTAssertEqual(reports.count, 2)
        let first = try TestFilter(names[0])
        XCTAssertNotEqual(first, try TestFilter(names[1]))
        XCTAssertFalse(first.names(class: names[1]))
        XCTAssertEqual(first.unmatched(by: TestReport([lines[1]], runner: .android).names), [names[0]])
        for name in names {
            let filter = try TestFilter(name)
            XCTAssertTrue(filter.unmatched(by: reports).isEmpty)
            let pattern = filter.expression(conformance: "HostConformanceTests")
            let regex = try NSRegularExpression(pattern: pattern)
            for candidate in names {
                let id = "M." + candidate + "/testPrice"
                XCTAssertEqual(regex.firstMatch(in: id, range: NSRange(id.startIndex..., in: id)) != nil,
                               name.utf8.elementsEqual(candidate.utf8))
            }
        }
    }

    /// Only the exact scalar sequence supplies coverage.
    func testAMethodRequiresTheSelectedSpelling() throws {
        let selected = "PriceTests/testCaf\u{E9}"
        let other = "PriceTests/testCafe\u{301}"
        let filter = try TestFilter(selected)
        enum DistinctNames {
            static func testCafé() -> Int { 1 }
            static func testCafé() -> Int { 2 }
        }
        XCTAssertEqual(DistinctNames.testCafé(), 1)
        XCTAssertEqual(DistinctNames.testCafé(), 2)
        let pattern = filter.expression(conformance: "AndroidConformanceTests")
        let regex = try NSRegularExpression(pattern: pattern)
        for name in [selected, other] {
            let id = "M." + name
            XCTAssertEqual(regex.firstMatch(in: id, range: NSRange(id.startIndex..., in: id)) != nil,
                           name.utf8.elementsEqual(selected.utf8))
        }
        XCTAssertNil(("M." + other).range(of: pattern, options: .regularExpression))
        let lines = ["Test Case 'PriceTests.testCafe\u{301}' passed"]
        let reports = TestReport(lines, runner: .android).names
        XCTAssertEqual(reports.first?.id.unicodeScalars.map(\.value), other.unicodeScalars.map(\.value))
        XCTAssertEqual(filter.unmatched(by: reports), [selected], "another Swift declaration covered the selected method")
    }

    /// A joiner cannot hide an extra module in a device record.
    func testAnAndroidRecordHasExactlyOneTypeComponent() {
        let line = "Test Case 'M.\u{200D}PriceTests.testValue' passed"
        XCTAssertTrue(TestReport([line], runner: .android).names.isEmpty, "a second dot supplied coverage")
    }

    /// The closing bracket can share a grapheme with the last scalar of the method.
    func testAnAppleClosingBracketIsAScalar() throws {
        let name = "PriceTests/testValue\u{600}"
        let apple = "Test Case '-[M.PriceTests testValue\u{600}]' passed (0.001 seconds)."
        let portable = "Test Case 'M.PriceTests.testValue\u{600}' passed (0.001 seconds)"
        XCTAssertEqual(TestReport([portable]).names.map(\.id), ["M." + name])
        XCTAssertEqual(TestReport([apple]).names.map(\.id), ["M." + name], "Apple lost the same XCTest ID")
    }

    /// The package fallback for an unqualified case cannot strip another module before a joiner.
    func testAJoinerCannotHideAPackageQualification() {
        let line = "Test Case 'M.\u{200D}PriceTests.testValue' passed (0.001 seconds)"
        let selected = ["Other.M.\u{200D}PriceTests/testValue"]
        XCTAssertTrue(PackageTests.results(selected, lines: [line], succeeded: true).contains { $0.status == .failed })
    }

    /// The same joiner can start either component of a second selector.
    func testAJoinerLeavesBothSelectorsIntact() throws {
        let filter = try TestFilter("OneTests,\u{200D}PriceTests/\u{200D}test")
        let lines = ["Test Case 'OneTests.testValue' passed", "Test Case '\u{200D}PriceTests.\u{200D}test' passed"]
        XCTAssertEqual(filter.unmatched(by: TestReport(lines, runner: .android).names), [])
    }

    /// A zero width space survives selection and both forms of reporting.
    func testAZeroWidthSpaceIsAnIdentifierScalar() throws {
        let name = "PriceTests/testValue\u{200B}"
        let id = "Desk." + name
        XCTAssertEqual(try TestFilter(name).written, name)
        XCTAssertEqual(TestReport(["[1/1] Testing " + id]).names.map(\.id), [id])
        XCTAssertEqual(TestReport(["Test Case 'Desk.PriceTests.testValue\u{200B}' passed (0.001 seconds)"]).names.map(\.id), [id])
    }

    /// Progress, timed XCTest and Android reports agree on ordinary Swift components.
    func testAProgressRecordCanNameTheSameTestAsATimedCase() throws {
        for name in ["PriceTests/testPrice$USD", "Price$Tests/testValue", "²Tests/test²", "Case/\u{200D}test"] {
            let id = "Desk." + name
            let dotted = name.unicodeScalars.split(separator: "/").map(String.init).joined(separator: ".")
            let timed = "Test Case 'Desk.\(dotted)' passed (0.001 seconds)"
            XCTAssertEqual(TestReport([timed]).names.map(\.id), [id])
            XCTAssertEqual(TestReport(["[1/1] Testing " + id]).names.map(\.id), [id])
            XCTAssertEqual(TestReport(["Test Case '\(dotted)' passed"], runner: .android).names.map(\.id), [name])
        }
        for name in ["_/_", "1Tests/test", "A/1test", "A/\u{301}test", "A/test()", "A/test/extra"] {
            XCTAssertTrue(TestReport(["[1/1] Testing Desk." + name]).names.isEmpty)
            XCTAssertThrowsError(try TestFilter(name))
        }
    }

    /// SwiftPM filters match literal dollars in the class, method and conformance class.
    func testASelectorEscapesItsComponentsForSwiftPM() throws {
        let expression = try TestFilter("Price$Tests,TaxTests/test$USD,Button").expression(conformance: "UI$Tests")
        for id in ["M.Price$Tests/test", "M.TaxTests/test$USD", "M.UI$Tests/testButton2"] {
            XCTAssertNotNil(id.range(of: expression, options: .regularExpression), id)
        }
        XCTAssertNil("M.UI$Tests/testButton²".range(of: expression, options: .regularExpression))
        let filter = try TestFilter("Button")
        let said = TestReport(["[1/1] Testing M.UI$Tests/testButton²"]).names
        XCTAssertEqual(filter.unmatched(by: said, conformance: "UI$Tests"), ["Button"])
    }

    /// Impossible progress proves neither execution nor coverage.
    func testAProgressCountCannotExceedTheTotal() throws {
        let line = "[2/1] Testing M.MissingTests/testGone"
        XCTAssertFalse(TestRun.ranAny([line]), "impossible progress proved a run")
        XCTAssertFalse(TestRun.matched(try TestFilter("MissingTests"), by: ReportedTest.reported(in: [line]),
                                       BuildReporter()), "impossible progress covered a missing check")
    }

    /// Only a part the Android runner can emit answers its family.
    func testANumberedAndroidPartMustExist() throws {
        let filter = try TestFilter("Button")
        for (number, valid) in [(1, true), (2, true), (3, false)] {
            let line = "Test Case 'AndroidConformanceTests.testButton@\(number)/2' passed"
            let report = ReportedTest.reported(in: [line], runner: .android)
            XCTAssertEqual(filter.unmatched(by: report, conformance: "AndroidConformanceTests").isEmpty,
                           valid, "part \(number) of 2")
        }
    }

    /// Only the complete Apple case answers a host filter.
    func testAnAppleCaseRequiresItsFinalPeriod() throws {
        let text = "Test Case '-[M.MissingTests testGone]' passed (0.001 seconds)"
        XCTAssertTrue(ReportedTest.reported(in: [text + "."]).count == 1)
        XCTAssertFalse(TestRun.matched(try TestFilter("MissingTests"), by: ReportedTest.reported(in: [text]),
                                       BuildReporter()), "the Apple case lost its final period")
    }

    /// Progress and Android parts share the same positive, representable bounds.
    func testACounterMustFitWithinItsRun() {
        let overflow = String(UInt.max)
        for pair in ["0/1", "1/0", "1/\(overflow)", "\(overflow)/\(overflow)"] {
            XCTAssertFalse(TestRun.ranAny(["[\(pair)] Testing M.Cases/testOne"]), pair)
            let line = "Test Case 'AndroidConformanceTests.testButton@\(pair)' passed"
            XCTAssertTrue(ReportedTest.reported(in: [line], runner: .android).isEmpty, pair)
        }
        XCTAssertTrue(TestRun.ranAny(["[2/2] Testing M.Cases/testOne"]))
    }

    /// The names are read as written, spaces around them dropped.
    func testNamesAreReadACommaApart() throws {
        let filter = try TestFilter("AppKitPageTests, Button ,AppKitPageTests/testOne")
        XCTAssertEqual(filter.names, ["AppKitPageTests", "Button", "AppKitPageTests/testOne"])
        XCTAssertEqual(filter.written, "AppKitPageTests,Button,AppKitPageTests/testOne")
    }

    /// SwiftPM receives an expression matching the names alone: a class by its whole name, a test to its end,
    /// a family with its numbered parts and no family beginning so.
    func testTheExpressionMatchesTheNamesAlone() throws {
        let expression = try TestFilter("AppKitPageTests,AppKitPageTests/testOne,Button").expression(conformance: "AppKitConformanceTests")
        XCTAssertEqual(expression, #"(?u)\.AppKitPageTests/|\.AppKitPageTests/testOne$|\.AppKitConformanceTests/testButton[0-9]*$"#)
        let matches = { (test: String) in test.range(of: expression, options: .regularExpression) != nil }
        XCTAssertTrue(matches("StateUIAppKitTests.AppKitPageTests/testTwo"))
        XCTAssertFalse(matches("StateUIAppKitTests.OtherAppKitPageTests/testTwo"), "a class ending so")
        XCTAssertFalse(matches("StateUIAppKitTests.AppKitPageTestsMore/testTwo"), "a longer class")
        XCTAssertTrue(matches("StateUIAppKitTests.AppKitConformanceTests/testButton"))
        XCTAssertTrue(matches("StateUIAppKitTests.AppKitConformanceTests/testButton2"), "a numbered part")
        XCTAssertFalse(matches("StateUIAppKitTests.AppKitConformanceTests/testButtonMenu"), "a family beginning so")
    }

    /// A regular expression is refused with the names to write.
    func testAnExpressionIsRefused() {
        for written in ["A|B", "AppKitPageTests/test(One|Two)", "Button.*", "", " , "] {
            XCTAssertThrowsError(try TestFilter(written), written) { error in
                XCTAssertEqual((error as? ToolingError)?.code, .invalidConfiguration)
            }
        }
        XCTAssertThrowsError(try TestFilter("AppKitPageTests|AppKitMotionTests")) { error in
            XCTAssertTrue("\(error)".contains("write A,B"), "\(error)")
        }
    }

    /// What a run holds by its names: the conformance records where a family or the conformance class is asked.
    func testTheNamesSayWhetherConformanceIsAsked() throws {
        XCTAssertTrue(try TestFilter("Button,AndroidDeclarationExportTests").namesConformance("AndroidConformanceTests"))
        XCTAssertTrue(try TestFilter("AndroidConformanceTests").namesConformance("AndroidConformanceTests"))
        XCTAssertFalse(try TestFilter("AndroidPagesTests,AndroidPagesTests/testOne").namesConformance("AndroidConformanceTests"))
        XCTAssertTrue(try TestFilter("Button,AndroidDeclarationExportTests").names(class: "AndroidDeclarationExportTests"))
        XCTAssertFalse(try TestFilter("Button").names(class: "AndroidDeclarationExportTests"))
    }

    /// A round's families are named the same way on every host, the host's declarations held with them where it
    /// writes any.
    func testARoundNamesFamiliesAlikeOnEveryHost() throws {
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .appkit).filter(["Button", "Stack"]), "Button,Stack,AppKitDeclarationExportTests")
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .android).filter(["Button"]), "Button,AndroidDeclarationExportTests")
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .uikit).filter(nil), "UIKitConformanceTests,UIKitDeclarationExportTests")
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .web).filter(["Button"]), "Button")
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .web).filter(nil), "WebConformanceTests")
    }

    /// EVERY NAME ANSWERS A TEST THE RUN REPORTED: XCTest's two forms and SwiftPM's progress each name a test by its
    /// class and method; a class is answered by any of its tests, `Class/test` by that one, a family by its numbered
    /// parts in the conformance class - and never by a longer name that begins with it.
    func testEveryNameAnswersATestTheRunReported() throws {
        let reported = ReportedTest.reported(in: [
            "Test Case '-[StateUIAppKitTests.AppKitColorTests testRed]' passed (0.01 seconds).",
            "Test Case 'GTKConformanceTests.testButton2' passed (0.001 seconds)",
            "[3/9] Testing StateUIWinUITests.WinUIItemsViewTests/testARowIsNamed",
            "Executed 4 tests, with 0 failures",
        ]).union(ReportedTest.reported(in: ["Test Case 'AndroidConformanceTests.testShortcutElement@1/2' passed"], runner: .android))
        XCTAssertEqual(reported.count, 4)
        let bare = ["Test Case 'SampleTests.testOne' passed"]
        XCTAssertTrue(ReportedTest.reported(in: bare).isEmpty)
        XCTAssertEqual(ReportedTest.reported(in: bare, runner: .android).count, 1)
        XCTAssertTrue(ReportedTest.reported(in: [bare[0] + "."], runner: .android).isEmpty)
        let filter = try TestFilter(
            "AppKitColorTests,WinUIItemsViewTests/testARowIsNamed,Button,Toggle,AbsentTests,AppKitColorTests/testBlue")
        XCTAssertEqual(filter.unmatched(by: reported, conformance: "GTKConformanceTests"),
                       ["Toggle", "AbsentTests", "AppKitColorTests/testBlue"])
        XCTAssertEqual(try TestFilter("ShortcutElement").unmatched(by: reported, conformance: "AndroidConformanceTests"), [])
        let longer = ReportedTest.reported(in: ["Test Case 'GTKConformanceTests.testButtonElement' passed (0.01 seconds)"])
        XCTAssertEqual(try TestFilter("Button").unmatched(by: longer, conformance: "GTKConformanceTests"), ["Button"])
    }

    /// A RECORD QUOTED IN A TEST'S OUTPUT ANSWERS NO NAME: only a runner's record whole at its line's start says a
    /// test ran - for a host's filter and a manifest's check alike.
    func testARecordQuotedInATestsOutputAnswersNoName() throws {
        let lines = [
            "Test Case '-[M.LiveTests testOutput]' started.",
            "captured example: Test Case '-[M.MissingTests testGone]' failed (0.01 seconds).",
            "Test Case '-[M.LiveTests testOutput]' passed (0.01 seconds).",
            "Executed 1 test, with 0 failures",
        ]
        let names = try TestFilter("LiveTests,MissingTests")
        let said = ReportedTest.reported(in: lines)
        XCTAssertEqual(said.map(\.type), ["LiveTests"])
        XCTAssertFalse(TestRun.matched(names, by: said, conformance: "ConformanceTests", BuildReporter()), "a host's filter")
        XCTAssertFalse(TestRun.matched(names, by: said, BuildReporter()), "a manifest's check")
    }

    /// A RECORD IS A WHOLE LINE: words after a case's outcome - a diagnostic that begins like one - answer no name, on a
    /// host's filter or a manifest's check; the records each runner writes do.
    func testARecordIsAWholeLine() throws {
        let said = ReportedTest.reported(in: [
            "Test Case '-[M.MissingTests testGone]' passed last week but was not selected today.",
            "Test Case 'M.LoadTests.testLoad' failed to load the fixture and was never run.",
            "Test Case '-[M.LiveTests testOutput]' passedness",
            "Test Case '-[M.AppleTests testA]' passed (0.010 seconds).",
            "Test Case 'LinuxTests.testB' failed (0.012 seconds)",
            "[3/9] Testing StateUIWinUITests.WinUITests/testC",
        ]).union(ReportedTest.reported(in: ["Test Case 'AndroidConformanceTests.testButton@1/2' passed"], runner: .android))
        XCTAssertEqual(Set(said.map(\.type)), ["AppleTests", "LinuxTests", "AndroidConformanceTests", "WinUITests"])
        XCTAssertFalse(TestRun.matched(try TestFilter("MissingTests"), by: said, conformance: "ConformanceTests", BuildReporter()))
        XCTAssertFalse(TestRun.matched(try TestFilter("LoadTests"), by: said, BuildReporter()))
    }

    /// A time placeholder supplies no evidence for a requested host class.
    func testAHostRecordNeedsADuration() throws {
        let lines = ["Test Case '-[M.LiveTests testReal]' passed (0.001 seconds).",
                     "Test Case '-[M.MissingTests testGone]' passed (... seconds).",
                     "Executed 1 test, with 0 failures"]
        XCTAssertFalse(TestRun.matched(try TestFilter("LiveTests,MissingTests"), by: ReportedTest.reported(in: lines),
                                        conformance: "ConformanceTests", BuildReporter()), "a placeholder is not a time")
    }

    /// An untimed sentence cannot cover a missing SwiftPM check.
    func testAManifestCheckRequiresATimedResult() throws {
        let lines = ["Test Case 'LiveTests.testReal' passed (0.001 seconds)",
                     "Test Case 'MissingTests.testGone' passed.",
                     "Executed 1 test, with 0 failures"]
        XCTAssertFalse(TestRun.matched(try TestFilter("LiveTests,MissingTests"), by: ReportedTest.reported(in: lines),
                                        BuildReporter()), "an untimed sentence covered a missing check")
    }
}
