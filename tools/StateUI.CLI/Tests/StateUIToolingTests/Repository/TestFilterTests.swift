// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// One filter on every host: names a comma apart, each a class, a class's test or a conformance family.
final class TestFilterTests: XCTestCase {
    /// The names are read as written, spaces around them dropped.
    func testNamesAreReadACommaApart() throws {
        let filter = try TestFilter("AppKitPageTests, Button ,AppKitPageTests/testOne")
        XCTAssertEqual(filter.names, ["AppKitPageTests", "Button", "AppKitPageTests/testOne"])
        XCTAssertEqual(filter.written, "AppKitPageTests,Button,AppKitPageTests/testOne")
    }

    /// `swift test` is handed an expression matching the names alone: a class by its whole name, a test to its end,
    /// a family with its numbered parts and no family beginning so.
    func testTheExpressionMatchesTheNamesAlone() throws {
        let expression = try TestFilter("AppKitPageTests,AppKitPageTests/testOne,Button").expression(conformance: "AppKitConformanceTests")
        XCTAssertEqual(expression, #"\.AppKitPageTests/|\.AppKitPageTests/testOne$|\.AppKitConformanceTests/testButton[0-9]*$"#)
        let matches = { (test: String) in test.range(of: expression, options: .regularExpression) != nil }
        XCTAssertTrue(matches("StateUIAppKitTests.AppKitPageTests/testTwo"))
        XCTAssertFalse(matches("StateUIAppKitTests.OtherAppKitPageTests/testTwo"), "a class ending so")
        XCTAssertFalse(matches("StateUIAppKitTests.AppKitPageTestsMore/testTwo"), "a longer class")
        XCTAssertTrue(matches("StateUIAppKitTests.AppKitConformanceTests/testButton"))
        XCTAssertTrue(matches("StateUIAppKitTests.AppKitConformanceTests/testButton2"), "a numbered part")
        XCTAssertFalse(matches("StateUIAppKitTests.AppKitConformanceTests/testButtonMenu"), "a family beginning so")
    }

    /// An expression, as `swift test --filter` would take it, is refused with the names to write.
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
}
