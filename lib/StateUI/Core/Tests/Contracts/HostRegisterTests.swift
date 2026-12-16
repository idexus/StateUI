// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest
#if canImport(Darwin)
import Darwin
#endif

/// What a host's register says of a member: whether a test of it runs, and what the test's verdict says beside
/// passing - what is missing, or why the host's family never has it.
@MainActor
final class HostRegisterTests: XCTestCase {
    func testPartialSupportIsSpecificToOneWearerAndValue() {
        let register = HostRegister(records: [
            .notPlanned(BarElementContract.barButtonStyle, reason: "Platform appearance"),
            .partial(BarElementContract.barButtonStyle, on: ToolbarContract.self,
                     supporting: [.plain, .glass], missing: "No rounded appearance")
        ])
        for style in [BarButtonStyle.plain, .glass, .rounded] {
            XCTAssertEqual(register.honors(style.rawValue, of: "barButtonStyle", on: "Toolbar", from: "BarElement"),
                           style != .rounded)
            XCTAssertFalse(register.honors(style.rawValue, of: "barButtonStyle", on: "NavigationStack", from: "BarElement"))
        }
    }

    /// A member the runtime realizes is judged whole, so a test of it runs; one realized nowhere runs nothing.
    func testWhatTheRuntimeRealizesRuns() {
        let register = HostRegister(records: []).and([.complete(ToggleElementContract.isOn)])

        XCTAssertEqual(register.judgment(of: "isOn", on: "Toggle", from: "ToggleElement"), .complete)
        XCTAssertTrue(register.realizes("isOn", on: "Toggle", from: "ToggleElement"), "a test of it runs")
        XCTAssertNil(register.judgment(of: "value", on: "Stepper", from: nil))
        XCTAssertFalse(register.realizes("value", on: "Stepper", from: nil), "nothing realized, nothing runs")
    }

    /// A written note about a tier's member judges it on every wearer: the runtime naming the member on one element
    /// does not replace the note.
    func testAWrittenNoteOnATierStaysOnAnElementTheRuntimeNames() {
        let register = HostRegister(records: [.partial(BackgroundElementContract.background, missing: "A color alone.")])
            .and([.complete(BackgroundElementContract.background, on: ButtonContract.self)])

        XCTAssertEqual(
            register.judgment(of: "background", on: "Button", from: "BackgroundElement"), .partial(missing: "A color alone."))
    }

    /// Never is the register's: a member never had says why, an element never had is never on every member with
    /// its reason, and an element realized none of judges nothing and runs nothing.
    func testNeverComesFromTheRegister() {
        let register = HostRegister(
            records: [.complete(TextElementContract.text, on: ButtonContract.self), .notPlanned(ContentModeElementContract.contentMode, on: ButtonContract.self, reason: "No such screen.")],
            unrealized: [MapContract.self], notPlanned: [(MenuBarContract.self, "No bar on a phone.")])

        XCTAssertEqual(register.judgment(of: "contentMode", on: "Button", from: nil), .notPlanned(reason: "No such screen."))
        XCTAssertEqual(register.judgment(of: "text", on: "MenuBar", from: nil), .notPlanned(reason: "No bar on a phone."))
        XCTAssertEqual(register.judgment(ofElement: "MenuBar"), .notPlanned(reason: "No bar on a phone."))
        XCTAssertNil(register.judgment(of: "text", on: "Map", from: nil))
        XCTAssertNil(register.judgment(ofElement: "Map"))
        XCTAssertEqual(register.judgment(ofElement: "Button"), .complete)
        XCTAssertFalse(register.realizes("text", on: "Map", from: nil))
    }

    /// An element left to the application is the application's on itself and on every member, and the host realizes
    /// none of it.
    func testAnElementLeftToTheApplicationIsItsOnEveryMember() {
        let register = HostRegister(
            records: [.complete(VisualElementContract.opacity)], byApplication: [MapContract.self])

        XCTAssertEqual(register.judgment(ofElement: "Map"), .byApplication)
        XCTAssertEqual(register.judgment(of: "region", on: "Map", from: nil), .byApplication)
        XCTAssertEqual(register.judgment(of: "opacity", on: "Map", from: "VisualElement"), .byApplication)
        XCTAssertFalse(register.realizes("region", on: "Map", from: nil))
        XCTAssertEqual(register.and([.complete(TextElementContract.text, on: ButtonContract.self)]).byApplication, [MapContract.nodeType], "kept with the runtime's")
    }

    /// A tier's record reaches every wearer, and each wearer's test is its own.
    func testATiersRecordReachesEveryWearer() {
        let register = HostRegister(records: [.complete(TextElementContract.text)])

        XCTAssertTrue(register.realizes("text", on: "Text", from: "TextElement"))
        XCTAssertTrue(register.realizes("text", on: "Button", from: "TextElement"))
    }

    /// A viewless element - a text span - takes only its own records: no tier's reaches it.
    func testAViewlessElementTakesNoTiersRecord() {
        let register = HostRegister(records: [.complete(VisualElementContract.opacity)])

        XCTAssertFalse(register.realizes("opacity", on: "TextSpan", from: "VisualElement"))
        XCTAssertTrue(register.realizes("opacity", on: "Button", from: "VisualElement"))
    }

    /// An element's unrealized record stands over its tier's: the tier's record still reaches every other wearer, and
    /// the element's member neither runs nor counts as realized.
    func testAnElementsUnrealizedRecordStandsOverItsTiers() {
        let register = HostRegister(records: [
            .complete(AutomationElementContract.accessibilityIdentifier),
            .unrealized(AutomationElementContract.accessibilityIdentifier, on: ToolbarButtonContract.self,
                why: "The toolbar item holds none."),
        ])

        XCTAssertEqual(
            register.judgment(of: "accessibilityIdentifier", on: "ToolbarButton", from: "AutomationElement"),
            .unrealized(reason: "The toolbar item holds none."))
        XCTAssertFalse(register.realizes("accessibilityIdentifier", on: "ToolbarButton", from: "AutomationElement"))
        XCTAssertTrue(register.realizes("accessibilityIdentifier", on: "Button", from: "AutomationElement"))
    }

    /// A member one form of an element never has is never on that form alone: a test of it there does not run, and
    /// the element - each of its other forms - realizes it in part, missing what the form's record says, joined to
    /// what a written record already says is missing.
    func testAFormNeverHavingAMemberLeavesItsElementPartial() {
        let accent = "The switch takes the user's accent color."
        let register = HostRegister(records: [
            .notPlanned(TintElementContract.tint, where: ToggleContract.kind, is: .switch, reason: accent),
        ]).and([.complete(TintElementContract.tint, on: ToggleContract.self)])

        XCTAssertEqual(register.judgment(of: "tint", on: "Toggle", from: "TintElement", form: "switch"),
                       .notPlanned(reason: accent))
        XCTAssertEqual(register.judgment(of: "tint", on: "Toggle", from: "TintElement", form: "checkbox"),
                       .partial(missing: accent))
        XCTAssertEqual(register.judgment(of: "tint", on: "Toggle", from: "TintElement"), .partial(missing: accent))
        XCTAssertEqual(register.problems, [])

        let track = HostRegister(records: [
            .partial(BackgroundElementContract.background, missing: "A color alone."),
            .notPlanned(BackgroundElementContract.background, where: ToggleContract.kind, is: .switch, reason: "Its track."),
        ])
        XCTAssertEqual(track.judgment(of: "background", on: "Toggle", from: "BackgroundElement", form: "checkbox"),
                       .partial(missing: "A color alone. Its track."))
        XCTAssertNil(track.judgment(of: "background", on: "Toggle", from: "BackgroundElement", form: nil).flatMap {
            if case .notPlanned = $0 { $0 } else { nil }
        }, "the element itself has it, in part")

        let unrealized = HostRegister(records: [
            .unrealized(TintElementContract.tint, where: ToggleContract.kind, is: .switch, why: "Not yet."),
        ]).and([.complete(TintElementContract.tint, on: ToggleContract.self)])
        XCTAssertEqual(unrealized.judgment(of: "tint", on: "Toggle", from: "TintElement", form: "switch"),
                       .unrealized(reason: "Not yet."), "a form the host does not realize it in yet")
        XCTAssertEqual(unrealized.judgment(of: "tint", on: "Toggle", from: "TintElement", form: "checkbox"),
                       .partial(missing: "Not yet."))

        let pictures = "A switch and a box show their words alone."
        let alike = HostRegister(records: [
            .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .switch, reason: pictures),
            .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .checkbox, reason: pictures),
        ]).and([.complete(IconElementContract.icon, on: ToggleContract.self)])
        XCTAssertEqual(alike.judgment(of: "icon", on: "Toggle", from: "IconElement", form: "button"),
                       .partial(missing: pictures), "two forms missing it alike say so once")
    }

    /// A form's record is named by its element and its form: written twice, naming what the element does not wear,
    /// or saying no reason.
    func testTheProblemsOfAFormsRecordAreNamed() {
        let register = HostRegister(records: [
            .notPlanned(TintElementContract.tint, where: ToggleContract.kind, is: .switch, reason: "Accent."),
            .notPlanned(TintElementContract.tint, where: ToggleContract.kind, is: .switch, reason: "Accent."),
            .notPlanned(TintElementContract.tint, where: ToggleContract.kind, is: .checkbox, reason: "Accent."),
            .notPlanned(ChoiceElementContract.options, where: ToggleContract.kind, is: .checkbox, reason: ""),
        ])

        XCTAssertEqual(register.problems, [
            "Toggle(switch).tint is recorded twice",
            "Toggle(checkbox).options names what no contract of Toggle declares",
            "Toggle(checkbox).options is never and says no reason",
        ])
    }

    /// A tier's mark promises every wearer: a member a host realizes on only some of its elements wearing the
    /// tier declaring it is recorded on those alone, and one it realizes on all of them on the tier.
    func testAMemberRealizedOnSomeWearersIsRecordedOnThoseAlone() {
        let declaration = HostDeclaration(elements: [
            "Text": HostDeclaration.DeclaredElement(members: ["text", "textCase"]),
            "TextField": HostDeclaration.DeclaredElement(members: ["text"]),
        ])
        let records = Set(HostRegister.records(of: declaration).map { "\($0.owner).\($0.member)" })

        XCTAssertTrue(records.contains("TextElement.text"), "\(records.sorted())")
        XCTAssertTrue(records.contains("Text.textCase"), "\(records.sorted())")
        XCTAssertFalse(records.contains("TextualElement.textCase"), "\(records.sorted())")
    }

    /// What a runtime realizes of a backend's element is recorded on the element: each member its registration took,
    /// and each act of its contract the runtime performs - no other element's, and no act it does not perform.
    func testABackendsElementIsRecordedAsItsRegistrationRealizesIt() {
        let realization = HostRealization(elements: ["WebView", "Text"], members: [
            HostRealizedMember(element: "WebView", owner: "WebView", member: "navigated"),
            HostRealizedMember(element: "Text", owner: "TextElement", member: "text"),
        ])
        let records = HostRegister.records(
            ofBackends: [WebViewContract.self], in: realization, performed: ["WebView.goBack", "ItemsView.scrollTo"])

        XCTAssertEqual(records.map { "\($0.owner).\($0.member)" }, ["WebView.goBack", "WebView.navigated"])
    }

    /// What a host wrote by hand is checked against the contracts: a record naming what its owner does not
    /// wear, one written twice, a partial one saying nothing is missing, a never or an unrealized one saying no
    /// reason, and an element both unrealized and never.
    func testTheProblemsOfWhatAHostWroteAreNamed() {
        let register = HostRegister(
            records: [
                .complete(TextElementContract.text, on: ButtonContract.self),
                .complete(TextElementContract.text, on: ButtonContract.self),
                .complete(ToggleElementContract.isOn, on: ButtonContract.self),
                .complete(TextualElementContract.textCase), .partial(TextContract.maximumLines, missing: ""),
                .notPlanned(LineBreakElementContract.lineBreak, on: TextContract.self, reason: ""),
                .unrealized(TextualElementContract.textCase, on: TextContract.self, why: ""),
            ],
            unrealized: [MapContract.self], notPlanned: [(MapContract.self, "No maps."), (MenuBarContract.self, "")])

        XCTAssertEqual(register.problems, [
            "Button.text is recorded twice",
            "Button.isOn names what no contract of Button declares",
            "Text.maximumLines is partial and says nothing is missing",
            "Text.lineBreak is never and says no reason",
            "Text.textCase is unrealized and says no reason",
            "Map is both unrealized and never",
            "MenuBar is never and says no reason",
        ])
    }

    /// An element left to the application is neither unrealized nor never.
    func testWhatIsLeftToTheApplicationIsNamedOnce() {
        let register = HostRegister(
            records: [], unrealized: [MapContract.self], notPlanned: [(MapMarkerContract.self, "No pins.")],
            byApplication: [MapContract.self, MapMarkerContract.self])

        XCTAssertEqual(register.problems, [
            "MapMarker is both the application's and never",
            "Map is both unrealized and the application's",
        ])
    }

    /// A register built from what a runtime realizes of every member of every element of the library, then a
    /// note on every member, costs little: a host builds one at each start - each process of a test - and asks it
    /// as it first describes an element.
    func testARegisterOfTheWholeLibraryIsBuiltInLittleTime() throws {
        try XCTSkipIf(Self.underThreadSanitizer, """
            the thread sanitizer pays for every access to memory: the register takes 0.12-0.16s under it against \
            0.03s without, so the line would measure the sanitizer. The run without it holds the line.
            """)
        var members: Set<HostRealizedMember> = []
        for element in LibraryContracts.elements {
            for contract in element.worn {
                for member in contract.members {
                    members.insert(HostRealizedMember(
                        element: element.nodeType.name, owner: contract.name, member: member.name))
                }
            }
        }
        let realization = HostRealization(elements: Set(LibraryContracts.elements.map { $0.nodeType }), members: members)
        let notes = members.prefix(300).map {
            HostRecord(owner: $0.element.name, member: $0.member.name, judgment: .partial(missing: "a note"))
        }

        var register = HostRegister(records: [])
        let built = ProcessorTime.least {
            register = HostRegister(records: Array(notes)).and(HostDeclaration(realization: realization, shared: [], acts: []))
        }

        XCTAssertFalse(register.records.isEmpty)
        XCTAssertLessThan(built, .milliseconds(100), "built in \(built)")
    }

    /// The same register answers every member of every element in little time: a host's suite asks it of each case
    /// it runs, and a walk of every closed vocabulary of each case's member.
    func testARegisterOfTheWholeLibraryAnswersEveryMemberInLittleTime() throws {
        try XCTSkipIf(Self.underThreadSanitizer, "the thread sanitizer pays for every access to memory")
        let register = Self.wholeLibrary()
        let asked = Self.everyMember

        var realized = 0
        let answered = ProcessorTime.least {
            realized = asked.filter { register.realizes($0.member, on: $0.element, from: $0.owner) }.count
        }

        XCTAssertGreaterThan(realized, 0)
        XCTAssertLessThan(answered, .milliseconds(100), "\(asked.count) answered in \(answered)")
    }

    /// The register answers as a walk of its records, in their order, answers: the first record of a member wins,
    /// a form's own record before the element's, the element's before a tier's, a viewless element takes no tier's,
    /// and an element never had, unrealized or the application's judges each of its members so.
    func testEveryAnswerIsTheWalkOfTheRecordsInTheirOrder() {
        let register = HostRegister(
            records: [
                .notPlanned(TintElementContract.tint, where: ToggleContract.kind, is: .switch, reason: "Accent."),
                .partial(BackgroundElementContract.background, missing: "A color alone."),
                .notPlanned(BackgroundElementContract.background, where: ToggleContract.kind, is: .switch, reason: "Track."),
                .partial(TextElementContract.text, on: ButtonContract.self, missing: "Its own."),
                .complete(TextElementContract.text),
                .partial(VisualElementContract.opacity, on: ButtonContract.self, missing: "First."),
                .complete(VisualElementContract.opacity, on: ButtonContract.self),
                .complete(VisualElementContract.opacity),
                .unrealized(AutomationElementContract.accessibilityIdentifier, on: ToolbarButtonContract.self,
                    why: "None held."),
            ],
            unrealized: [SliderContract.self], notPlanned: [(MenuBarContract.self, "No bar.")],
            byApplication: [MapContract.self]
        ).and([.complete(TintElementContract.tint, on: ToggleContract.self),
               .complete(TextElementContract.text, on: TextContract.self)])

        for asked in Self.everyMember {
            for form in [nil, "switch", "checkbox"] {
                XCTAssertEqual(
                    register.judgment(of: asked.member, on: asked.element, from: asked.owner, form: form),
                    Self.walked(register, asked.member, on: asked.element, from: asked.owner, form: form),
                    "\(asked.element).\(asked.member) \(form ?? "")")
            }
        }
    }

    /// Every member every element of the library wears, with the contract declaring it.
    private static var everyMember: [(element: String, owner: String, member: String)] {
        LibraryContracts.elements.flatMap { element in
            element.worn.flatMap { contract in
                contract.members.map { (element.nodeType.name, contract.name, $0.name) }
            }
        }
    }

    /// A register of what a runtime realizes of every member of every element of the library, after a note on 300.
    private static func wholeLibrary() -> HostRegister {
        let members = Set(everyMember.map {
            HostRealizedMember(element: $0.element, owner: $0.owner, member: $0.member)
        })
        let realization = HostRealization(elements: Set(LibraryContracts.elements.map { $0.nodeType }), members: members)
        let notes = members.sorted { "\($0.element.name).\($0.member.name)" < "\($1.element.name).\($1.member.name)" }
            .prefix(300).map {
                HostRecord(owner: $0.element.name, member: $0.member.name, judgment: .partial(missing: "a note"))
            }
        return HostRegister(records: Array(notes)).and(HostDeclaration(realization: realization, shared: [], acts: []))
    }

    /// What the records say of `member` on `element`, walked one after another in their order.
    private static func walked(
        _ register: HostRegister, _ member: String, on element: String, from tier: String?, form: String?
    ) -> HostRecord.Judgment? {
        let records = register.records
        if let form, let own = records.first(where: { $0.owner == element && $0.member == member && $0.form == form }) {
            return own.judgment
        }
        let lacking = records.filter { $0.owner == element && $0.member == member && $0.form != nil }
        var whole: HostRecord.Judgment?
        switch register.judgment(ofElement: element) {
        case nil: whole = nil
        case .notPlanned(let reason)?: whole = .notPlanned(reason: reason)
        case .byApplication?: whole = .byApplication
        default:
            let worn = LibraryContracts.elements.first { $0.nodeType.name == element }?.worn.map { $0.name } ?? []
            let owners = [element] + (HostRegister.viewless.contains { $0.name == element } ? [] : worn + [tier].compactMap { $0 })
            whole = owners.lazy.compactMap { owner in
                records.first { $0.owner == owner && $0.member == member && $0.form == nil }?.judgment
            }.first
        }
        let reasons = lacking.compactMap(\.reason).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        guard !reasons.isEmpty else { return whole }
        switch whole {
        case .complete?: return .partial(missing: reasons.joined(separator: " "))
        case .partial(let missing)?: return .partial(missing: ([missing] + reasons).joined(separator: " "))
        default: return whole
        }
    }

    /// Whether the process runs under the thread sanitizer, whose runtime is linked into it.
    private static var underThreadSanitizer: Bool {
        #if canImport(Darwin)
        dlsym(UnsafeMutableRawPointer(bitPattern: -2), "__tsan_init") != nil  // RTLD_DEFAULT, a macro Swift does not see
        #else
        false
        #endif
    }
}
