// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a host declares about itself, read off its runtime and written to
// lib/StateUI/exports/, and what that declaration MEANS against the contracts.
//
// The division is the point: a runtime knows which members it realizes and a
// contract knows who declares them, so neither states the other's half. The
// join is here, and an owner it works out is an owner nobody typed.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class HostDeclarationTests: XCTestCase {

    /// A declaration written as text reads back whole, shared machinery and
    /// acts included.
    func testADeclarationReadsBackAsItWasWritten() {
        var sample = Self.sample
        sample.shared = HostDeclaration.DeclaredElement(members: ["opacity"], events: ["tapped"])
        sample.acts = ["focus"]

        XCTAssertEqual(HostDeclaration(text: sample.text), sample)
    }

    /// The text is the same whatever order it was gathered in: the sets are
    /// written sorted.
    func testTheSameDeclarationIsTheSameText() {
        let same = HostDeclaration(elements: [
            "Slider": HostDeclaration.DeclaredElement(
                members: ["value", "minimum", "maximum"], events: ["valueChanged"]),
            "Text": HostDeclaration.DeclaredElement(members: ["maximumLines", "fontSize"]),
        ])

        XCTAssertEqual(same.text, Self.sample.text)
    }

    /// A text that is not a declaration is refused whole rather than half read.
    func testATextThatIsNotADeclarationIsRefused() {
        let whole = Self.sample.text

        XCTAssertNotNil(HostDeclaration(text: whole))
        XCTAssertNil(HostDeclaration(text: ""), "no shared machinery and no acts")
        XCTAssertNil(
            HostDeclaration(text: whole.replacingOccurrences(of: "(acts)\n", with: "")),
            "the acts left out")
        XCTAssertNil(HostDeclaration(text: "  opacity\n" + whole), "a member under nothing")
        XCTAssertNil(HostDeclaration(text: "Text\n" + whole), "an element said twice")
        XCTAssertNil(HostDeclaration(text: whole + "Text\n"), "an element after the shared machinery")
        XCTAssertNil(HostDeclaration(text: whole + "  opacity\n"), "a member among the acts")
    }

    /// THE JOIN: a member is named under the contract DECLARING it - the
    /// element's own where the element declares it, and the tier's where a
    /// tier does. This is what a host cannot say and what nobody now types.
    func testAMembersOwnerComesFromTheContractAndNotFromTheHost() {
        let realization = Self.sample.realization

        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Text", owner: "Text", member: "maximumLines")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Text", owner: "FontElement", member: "fontSize")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: "Slider", owner: "RangeElement", member: "valueChanged")))
    }

    /// What the shared machinery realizes is a tier's member: an element that declares a member of the same name
    /// of its own - a window's `width` - and registers nothing takes nothing from it, so a realization read back
    /// through its declaration is the realization it was.
    func testASharedNameReachesOnlyTheWearersOfItsTier() {
        let realization = HostRealization(
            elements: ["Window", "Button"],
            members: [HostRealizedMember(element: "Button", owner: "VisualElement", member: "width")])

        let back = HostDeclaration(realization: realization, shared: ["width"], acts: []).realization

        XCTAssertFalse(back.members.contains(HostRealizedMember(element: "Window", owner: "Window", member: "width")))
        XCTAssertEqual(back.members, realization.members)
    }

    /// The elements it declares are the elements it realizes, and the core
    /// answers from them.
    func testTheJoinedRealizationIsWhatTheCoreAnswersFrom() {
        HostBoundary.setRealization(Self.sample.realization)
        defer { HostBoundary.setRealization(HostRealization()) }

        XCTAssertTrue(HostBoundary.realizes(TextContract.self))
        XCTAssertTrue(HostBoundary.realizes(TextContract.maximumLines))
        XCTAssertTrue(HostBoundary.realizes(FontElementContract.fontSize))
        XCTAssertFalse(HostBoundary.realizes(ButtonContract.self))
    }

    /// A member no contract declares is NOT quietly given the element as its
    /// owner: it is a host and the contracts disagreeing, and it is named.
    func testAMemberNoContractDeclaresIsNamedRatherThanGuessedAt() {
        let wrong = HostDeclaration(elements: [
            "Text": HostDeclaration.DeclaredElement(members: ["maximumLines", "nosuchmember"]),
        ])

        XCTAssertFalse(wrong.realization.members.contains { $0.member.name == "nosuchmember" })
        XCTAssertEqual(wrong.undeclared.map(\.member), ["nosuchmember"])
    }

    /// THE EXPORTS THEMSELVES: what each host's runtime wrote is read here,
    /// joined with the contracts, and every name in it is one the contracts
    /// know.
    ///
    /// This is the guard that replaces reading a hand-written declaration: the
    /// runtime says what it realizes, and a name it invents fails HERE rather
    /// than becoming a row nobody can explain.
    func testEveryHostsExportJoinsWithTheContracts() throws {
        for (host, path) in Self.exports.sorted(by: { $0.key < $1.key }) {
            let declaration = try XCTUnwrap(
                HostDeclaration(text: try String(
                    contentsOf: SourceTree.repository.appendingPathComponent(path), encoding: .utf8)),
                "\(path) did not read. Write it again with STATEUI_UPDATE_EXPORTS=1 through \(host)'s suite.")

            XCTAssertTrue(
                declaration.undeclared.isEmpty,
                "The \(host) export names what no contract declares: "
                + declaration.undeclared.map { "\($0.element).\($0.member)" }.joined(separator: ", "))

            let realization = declaration.realization

            // A host's first slice already has a button: its own member reaches it through its own contract.
            XCTAssertTrue(realization.elements.contains("Button"), "\(host) realizes no Button")
            XCTAssertTrue(realization.members.contains(
                HostRealizedMember(element: "Button", owner: "ClickElement", member: "clicked")))

            // The drift this road exists to end: `contentMode` reaches an Image
            // through the tier declaring it, whatever the host called the member.
            XCTAssertTrue(realization.members.contains(
                HostRealizedMember(element: "Image", owner: "ContentModeElement", member: "contentMode")))
        }
    }

    /// Where each host's suite writes what its runtime realizes, by the host's name.
    private static let exports = [
        "AppKit": "lib/StateUI/exports/appkit.txt", "UIKit": "lib/StateUI/exports/uikit.txt", "Android Views": "lib/StateUI/exports/android.txt",
        "WinUI 3": "lib/StateUI/exports/winui.txt", "GTK 4": "lib/StateUI/exports/gtk.txt",
    ]

    /// A registry's realization says each member on every element; its declaration says an element's
    /// own there, the shared machinery once, and leaves an application's own element to the application.
    func testARegistryDeclaresTheSharedMachineryOnce() {
        let realization = HostRealization(
            elements: ["Text", "Slider", "Doodle"],
            members: [
                HostRealizedMember(element: "Text", owner: "Text", member: "maximumLines"),
                HostRealizedMember(element: "Text", owner: "VisualElement", member: "opacity"),
                HostRealizedMember(element: "Slider", owner: "RangeElement", member: "valueChanged"),
                HostRealizedMember(element: "Slider", owner: "VisualElement", member: "opacity"),
                HostRealizedMember(element: "Slider", owner: "View", member: "tapped"),
                HostRealizedMember(element: "Doodle", owner: "Doodle", member: "ink"),
            ])

        let declaration = HostDeclaration(realization: realization, shared: ["opacity", "tapped"], acts: ["focus"])

        XCTAssertEqual(declaration.elements, [
            "Text": HostDeclaration.DeclaredElement(members: ["maximumLines"]),
            "Slider": HostDeclaration.DeclaredElement(events: ["valueChanged"]),
        ])
        XCTAssertEqual(declaration.shared, HostDeclaration.DeclaredElement(members: ["opacity"], events: ["tapped"]))
        XCTAssertEqual(declaration.acts, ["focus"])
        XCTAssertTrue(
            declaration.realization.members.contains(
                HostRealizedMember(element: "Slider", owner: "FocusElement", member: "focus")),
            "an act is found by its name among the contracts its element wears")
        XCTAssertEqual(declaration.text, """
            Slider
              valueChanged()
            Text
              maximumLines
            (every element)
              opacity
              tapped()
            (acts)
              focus()

            """)
    }

    // MARK: - Support

    /// A host declaring a label with a member of its own and one of a tier it
    /// wears, and a slider with the value a user moves.
    private static let sample = HostDeclaration(elements: [
        "Text": HostDeclaration.DeclaredElement(members: ["fontSize", "maximumLines"]),
        "Slider": HostDeclaration.DeclaredElement(
            members: ["maximum", "minimum", "value"], events: ["valueChanged"]),
    ])
}
