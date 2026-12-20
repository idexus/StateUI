// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import XCTest

/// The tests a filter's names select in a host's test application: a class, a class's one test, a conformance family.
final class TestSelectionTests: XCTestCase {
    /// A conformance part has an ASCII decimal suffix.
    func testAFamilyPartUsesASCIIDigits() {
        let selection = TestSelection("Button")
        XCTAssertTrue(selection.selects("UIKitConformanceTests.testButton2"))
        XCTAssertFalse(selection.selects("UIKitConformanceTests.testButton²"), "superscript selected on device")
    }

    /// A joiner belongs to the name after a delimiter.
    func testASelectorSeparatorIsOneScalar() {
        let name = "Case/\u{200D}test"
        XCTAssertTrue(TestSelection(name).selects("Case.\u{200D}test"), "a listed method was lost")
        XCTAssertTrue(TestSelection("OneTests,\u{200D}PriceTests").selects("OneTests.testValue"), "two selectors merged")
    }

    /// No name selects every test.
    func testNoNameSelectsEveryTest() {
        XCTAssertTrue(TestSelection("").selects("UIKitPagesTests.testOne"))
        XCTAssertTrue(TestSelection(" , ").selects("UIKitPagesTests.testOne"))
    }

    /// A class's name selects its tests and no test of a class its name is a part of.
    func testAClassSelectsItsOwnTestsAlone() {
        let selection = TestSelection("UIKitPagesTests")
        XCTAssertTrue(selection.selects("UIKitPagesTests.testOne"))
        XCTAssertFalse(selection.selects("UIKitPagesTestsMore.testOne"), "a longer class")
        XCTAssertFalse(selection.selects("OtherUIKitPagesTests.testOne"), "a class ending so")
    }

    /// A class and a test select that test alone.
    func testAClassAndATestSelectThatTest() {
        let selection = TestSelection("UIKitPagesTests/testOne")
        XCTAssertTrue(selection.selects("UIKitPagesTests.testOne"))
        XCTAssertFalse(selection.selects("UIKitPagesTests.testOneMore"))
        XCTAssertFalse(selection.selects("UIKitMotionTests.testOne"))
    }

    /// A family's name selects its conformance test and each of its parts - never a family whose name begins so.
    func testAFamilySelectsItsConformanceTestAndItsParts() {
        let selection = TestSelection("Button, Stack")
        XCTAssertTrue(selection.selects("UIKitConformanceTests.testButton"))
        XCTAssertTrue(selection.selects("AndroidConformanceTests.testStack@2/3"), "a part of a long family")
        XCTAssertTrue(selection.selects("WebConformanceTests.testStack2"), "a numbered part")
        XCTAssertFalse(selection.selects("UIKitConformanceTests.testButtonMenu"), "a family beginning so")
        XCTAssertFalse(selection.selects("UIKitButtonViewTests.testButton"), "no conformance class")
    }

    /// The conformance class whole is a class as any.
    func testTheConformanceClassIsAClass() {
        let selection = TestSelection("AndroidConformanceTests,AndroidDeclarationExportTests")
        XCTAssertTrue(selection.selects("AndroidConformanceTests.testButton@1/2"))
        XCTAssertTrue(selection.selects("AndroidDeclarationExportTests.testTheHostsDeclarationsStand"))
        XCTAssertFalse(selection.selects("AndroidPagesTests.testOne"))
    }
}
