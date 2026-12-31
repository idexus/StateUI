// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) @testable import StateUIConformance
import XCTest

/// A host that shows no page: the runner's own rules, with no toolkit under them.
@MainActor
private final class RegisterOnly: HostDriver {
    let host = "Nowhere"
    let register: HostRegister
    var cannot: [String: String] = [:]
    var platformHasNone: [String: String] = [:]
    var otherwise: String?

    init(realizing records: [HostRecord]) {
        register = HostRegister(records: records)
    }

    func start(
        clock: DriverClock?, reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> MountedTree {
        preconditionFailure("a host of a register alone shows no page")
    }

    func reason(cannot ability: String) -> String? {
        cannot[ability] ?? otherwise
    }

    /// What this host reaches past its toolkit.
    var own: [String: String] = [:]

    func byHost(_ ability: String) -> String? {
        own[ability]
    }

    func step() {}
    func close() {}
    func turn() {}
    func frame() {}
    func perform(_ act: DriverAction, on element: MountedElement) throws {}
    func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? { nil }

    /// The page's own server, as a host whose page answers requests names it.
    func served() throws -> String { "/the page's own" }
    func heldRequests() throws -> (taken: Int, stopped: Int) { (2, 1) }
}

/// A family of the cases a test hands it.
private enum Handed: ConformanceFamily {
    static let name = "Handed"
    nonisolated(unsafe) static var cases: [ConformanceCase] = []
}

@MainActor
final class ConformanceRunnerTests: XCTestCase {
    private var failures: [String] = []
    private var lines: [String] = []

    @discardableResult
    private func run(_ cases: [ConformanceCase], on driver: RegisterOnly) -> [HostVerdict] {
        Handed.cases = cases
        return Conformance.run(
            Handed.self, on: driver, report: { self.failures.append($0.message) }, log: { self.lines.append($0) })
    }

    /// A case's requests go to the server its driver names, and the requests held are counted there: a host whose
    /// page answers them names its own.
    func testACaseAsksTheDriversOwnServer() throws {
        let harness = CaseHarness(driver: RegisterOnly(realizing: []), case: "served", report: { _ in })
        XCTAssertEqual(try harness.served(), "/the page's own")
        XCTAssertEqual(try harness.heldRequests().taken, 2)
        XCTAssertEqual(try harness.heldRequests().stopped, 1)
    }

    /// A case runs only where the host realizes every member it proves and everything it needs; the register says
    /// the rest.
    func testACaseRunsOnlyWhereEveryMemberItCoversIsRealized() {
        let register = HostRegister(
            records: [.complete(ToggleElementContract.isOn), .partial(ToggleElementContract.toggled, missing: "A sound."),
                      .notPlanned(StepperContract.step, reason: "No steps here.")],
            unrealized: [MapContract.self], notPlanned: [(MenuBarContract.self, "No bar here.")])

        XCTAssertTrue(CaseJudgment(proving: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self), VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)], on: register).runs)
        let never = CaseJudgment(proving: [VerdictSubject(StepperContract.step), VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)], on: register)
        XCTAssertFalse(never.runs)
        XCTAssertEqual(never.facts, [
            HostVerdict(element: "Stepper", member: "step", mark: .notPlanned(reason: "No steps here.")),
            HostVerdict(element: "Toggle", member: "isOn", mark: .inapplicable(
                "its case covers Stepper.step too, which this host never has")),
        ])
        XCTAssertEqual(CaseJudgment(proving: [VerdictSubject(RangeElementContract.value, on: StepperContract.self)], on: register).facts, [
            HostVerdict(element: "Stepper", member: "value", mark: .notRealized),
        ])
        XCTAssertEqual(
            CaseJudgment(proving: [VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self), VerdictSubject(RangeElementContract.value, on: StepperContract.self), VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)],
                    on: register).facts,
            [
                HostVerdict(element: "Stepper", member: "value", mark: .notRealized),
                HostVerdict(element: "Toggle", member: "isOn", mark: .waiting(on: "Stepper.value")),
                HostVerdict(element: "Toggle", member: "toggled", mark: .waiting(on: "Stepper.value")),
            ], "what the host realizes waits on what it does not")
        XCTAssertEqual(CaseJudgment(proving: [VerdictSubject(MapContract.self)], on: register).facts, [
            HostVerdict(element: "Map", member: nil, mark: .notRealized),
        ])
        let left = HostRegister(records: [], byApplication: [MapContract.self])
        let map = CaseJudgment(proving: [VerdictSubject(MapContract.region)], on: left)
        XCTAssertFalse(map.runs, "a case of what the application realizes does not run")
        XCTAssertEqual(map.facts, [HostVerdict(element: "Map", member: "region", mark: .byApplication)])
        XCTAssertFalse(CaseJudgment(proving: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)], needing: [VerdictSubject(MapContract.region)], on: left).runs)
        XCTAssertEqual(CaseJudgment(proving: [VerdictSubject(MenuBarContract.self)], on: register).facts, [
            HostVerdict(element: "MenuBar", member: nil, mark: .notPlanned(reason: "No bar here.")),
        ])
        let needing = CaseJudgment(proving: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)], needing: [VerdictSubject(RangeElementContract.value, on: StepperContract.self)], on: register)
        XCTAssertFalse(needing.runs, "a case runs only where what it needs is realized too")
        XCTAssertEqual(needing.facts, [
            HostVerdict(element: "Toggle", member: "isOn", mark: .waiting(on: "Stepper.value")),
        ], "what it needs gets no verdict of its own")
    }

    /// A tier's case stands an element whose kind makes another control in each form: in a form that never has the
    /// member it does not run, its – outweighed by the element proven in its other form, ☑️ with what that form's
    /// record says; another member the case covers in that form does not apply there.
    func testAFormNeverHavingAMemberLeavesItsElementPartial() {
        let accent = "The switch takes the user's accent color."
        let driver = RegisterOnly(realizing: [
            .notPlanned(TintElementContract.tint, where: ToggleContract.kind, is: .switch, reason: accent),
            .complete(TintElementContract.tint), .complete(ToggleElementContract.isOn),
        ])
        let verdicts = run(["Toggle(switch)", "Toggle(checkbox)"].map { element in
            ConformanceCase("\(element).tinted", proves: [
                VerdictSubject(TintElementContract.tint, on: element), VerdictSubject(ToggleElementContract.isOn, on: element),
            ]) { _ in }
        }, on: driver)

        XCTAssertEqual(failures, [])
        XCTAssertEqual(HostVerdict.text(verdicts), """
            Toggle.isOn: ✅
            Toggle.tint: ☑️ \(accent)

            """)
        XCTAssertTrue(lines.contains { $0.contains("Toggle(switch).tinted: not planned - Toggle.tint: \(accent)") }, "\(lines)")
        XCTAssertEqual(Specimens.wearing(TintElementContract.self).filter { $0.hasPrefix("Toggle") },
                       ["Toggle(switch)", "Toggle(checkbox)", "Toggle(button)"], "every form the host layer makes")
    }

    /// A note names a toggle's form only where the driver answers that form with a road of its own: the same road for
    /// the element and the form, or one keyed by the element alone, is said by the element - and never lost.
    func testANoteNamesAFormOnlyWhereItsRoadIsItsOwn() {
        let plain = "read isOn of Toggle", formed = "read isOn of Toggle(checkbox)"
        func said(_ roads: [String: String]) -> String {
            CaseHarness.said(plain: plain, formed: formed) { roads[$0] }
        }

        XCTAssertEqual(said([formed: "the host's own flag"]), formed, "the form's own road")
        XCTAssertEqual(said([plain: "a copy", formed: "a copy"]), plain, "one road for both")
        XCTAssertEqual(said([plain: "a copy"]), plain, "keyed by the element alone: still the host's")
        XCTAssertEqual(said([plain: "a copy", formed: "the box's"]), formed, "the form's road differs")
        XCTAssertEqual(said([:]), plain, "no road of the host's")
    }

    /// A member a passing case reached only through the host's own entry or record is proven by the host's own,
    /// ✓ with which and why - the member of the read alone, every member of the element acted on - and one the toolkit
    /// served is ✅.
    func testWhatACaseReachedOnlyThroughTheHostIsTheHostsOwn() {
        let driver = RegisterOnly(realizing: [
            .complete(ToggleElementContract.isOn), .complete(ToggleElementContract.toggled), .complete(TextElementContract.text, on: TextContract.self),
        ])
        driver.own = ["read isOn of Toggle": "a copy the host keeps", "tap on Text": "handed to the recognizer"]
        let verdicts = run([
            ConformanceCase("reads", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self), VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)]) { s in
                s.note("read isOn of Toggle", element: "Toggle", member: "isOn")
                s.note("read toggled of Toggle", element: "Toggle", member: "toggled")
            },
            ConformanceCase("taps", proves: [VerdictSubject(TextContract.self)]) { s in
                s.note("tap on Text", element: "Text")
            },
        ], on: driver)

        XCTAssertEqual(HostVerdict.text(verdicts), """
            Text: ✓ tap on Text: handed to the recognizer
            Toggle.isOn: ✓ read isOn of Toggle: a copy the host keeps
            Toggle.toggled: ✅

            """)
    }

    /// A member realized in part stays ☑️ with what is missing whichever way its case reached it: the host's own
    /// road proves no more than the register admits, and only a member realized in full is ✓ through it.
    func testWhatTheRegisterSaysIsMissingStandsBeforeTheHostsOwnRoad() {
        let partial = HostRegister(records: [.partial(ToggleElementContract.isOn, missing: "what the host keeps of it")])
        let own = [CaseHarness.ByHost(element: "Toggle", member: "isOn", why: "a copy the host keeps")]
        let judgment = CaseJudgment(proving: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)], on: partial)
        XCTAssertTrue(judgment.runs)
        XCTAssertEqual(
            judgment.proofs(byHost: own),
            [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self).verdict(.partial(missing: "what the host keeps of it"))])

        let complete = HostRegister(records: [.complete(ToggleElementContract.isOn)])
        XCTAssertEqual(
            CaseJudgment(proving: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)], on: complete).proofs(byHost: own),
            [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self).verdict(.byHost("a copy the host keeps"))])
    }

    /// A case says nothing of what it only needs, a failing one fails what it proves with its first failure, and one
    /// that proved its members absent here marks them never had, with why.
    func testACaseJudgesWhatItProvesAlone() {
        let verdicts = run([
            ConformanceCase("passes", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)], needs: [VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)]) { _ in },
            ConformanceCase("fails", proves: [VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)]) { s in
                s.fail("true expected, false came")
                s.fail("a second")
            },
            ConformanceCase("absent", proves: [VerdictSubject(ToggleContract.self)], mayProveAbsence: true) { s in
                throw s.absent("Toggle takes no keyboard focus here: it refuses it, and nothing is heard")
            },
        ], on: RegisterOnly(realizing: [.complete(ToggleElementContract.isOn), .complete(ToggleElementContract.toggled)]))

        XCTAssertEqual(HostVerdict.text(verdicts), """
            Toggle: – Toggle takes no keyboard focus here: it refuses it, and nothing is heard
            Toggle.isOn: ✅
            Toggle.toggled: ❌ true expected, false came

            """)
    }

    /// A passing case proves each member it proves: whole where the host realizes it whole, and with what the host
    /// records as missing where it realizes it in part; a failing case fails them.
    func testAPassingCaseProvesWhatItCoversAndAFailingOneNothing() {
        let verdicts = run([
            ConformanceCase("passes", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self), VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)]) { _ in },
            ConformanceCase("fails", proves: [VerdictSubject(ToggleContract.self)]) { s in s.expect(true, false) },
        ], on: RegisterOnly(realizing: [
            .complete(ToggleElementContract.isOn), .partial(ToggleElementContract.toggled, missing: "A sound."),
        ]))

        XCTAssertTrue(HostVerdict.text(verdicts).hasPrefix("Toggle: ❌ "), HostVerdict.text(verdicts))
        XCTAssertTrue(HostVerdict.text(verdicts).hasSuffix("Toggle.isOn: ✅\nToggle.toggled: ☑️ A sound.\n"))
        XCTAssertEqual(lines, ["Conformance Nowhere · Handed/passes: passed", "Conformance Nowhere · Handed/fails: failed"])
    }

    /// A case the host's register stops says why, and the verdict says it for each member: – with the reason for one
    /// never had, empty for one not realized; nothing fails.
    func testACaseTheRegisterStopsSaysWhy() {
        let verdicts = run([
            ConformanceCase("never", proves: [VerdictSubject(StepperContract.step)]) { _ in },
            ConformanceCase("gap", proves: [VerdictSubject(RangeElementContract.value, on: StepperContract.self)]) { _ in },
        ], on: RegisterOnly(realizing: [
            .notPlanned(StepperContract.step, reason: "No steps here."),
            .unrealized(RangeElementContract.value, on: StepperContract.self, why: "Not yet."),
        ]))

        XCTAssertEqual(failures, [])
        XCTAssertEqual(HostVerdict.text(verdicts), "Stepper.step: – No steps here.\nStepper.value: not realized\n")
        XCTAssertEqual(lines, [
            "Conformance Nowhere · Handed/never: not planned - Stepper.step: No steps here.",
            "Conformance Nowhere · Handed/gap: a gap - Stepper.value is not realized",
        ])
    }

    /// A FAMILY OF GAPS NOBODY WROTE DOWN IS NO PROOF: where no case runs and the register says nothing of what
    /// stops them, the run fails, naming it - and one case that runs is enough.
    func testAFamilyOfSilentGapsFails() {
        let cases = [
            ConformanceCase("first", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { _ in },
            ConformanceCase("second", proves: [VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)]) { _ in },
        ]
        run(cases, on: RegisterOnly(realizing: []))
        XCTAssertEqual(failures, [
            "Conformance Nowhere · Handed: no case runs, and the register says nothing of Toggle.isOn - register it, "
                + "or write why it is not realized",
        ])

        failures = []
        run(cases, on: RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)]))
        XCTAssertEqual(failures, [])
    }

    /// A family run in parts runs each case in one part alone, and the parts together run them all.
    func testAFamilysPartsRunEachCaseOnce() {
        let driver = RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)])
        let names = (0..<5).map { "case\($0)" }
        let cases = names.map { name in ConformanceCase(name, proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { _ in } }

        for number in 1...2 {
            Handed.cases = cases
            Conformance.run(Handed.self, part: Conformance.Part(number, of: 2), on: driver, report: { _ in },
                            log: { self.lines.append($0) })
        }

        XCTAssertEqual(lines.map { $0.split(separator: "/").last.map(String.init) ?? "" }.sorted(),
                       names.map { "\($0): passed" })
    }

    /// A case that covers nothing fails: no verdict could ever say whether it runs.
    func testACaseThatCoversNothingFails() {
        run([
            ConformanceCase("nothing", proves: []) { _ in },
            ConformanceCase("something", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { _ in },
        ], on: RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)]))

        XCTAssertEqual(failures, ["Conformance Nowhere · Handed/nothing proves no member of the contract"])
        XCTAssertEqual(lines, ["Conformance Nowhere · Handed/something: passed"])
    }

    /// An expectation that fails names the host and the case, and the case is reported failed.
    func testAFailureNamesTheHostAndTheCase() {
        run([ConformanceCase("sums", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { s in s.expect(1 + 1, 3) }],
            on: RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)]))

        XCTAssertEqual(failures, ["Nowhere · sums: 3 expected, 2 came"])
        XCTAssertEqual(lines, ["Conformance Nowhere · Handed/sums: failed"])
    }

    /// A WAIT THAT RUNS OUT FAILS ITS CASE: what a case waits for comes, else the case has proved nothing - a shape
    /// never drawn would pass "it moved away from where it stood". A case sees that nothing happens by a turn alone.
    func testAWaitThatRunsOutFailsItsCase() {
        var steps = 0
        run([
            ConformanceCase("comes", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { s in
                s.settle { steps += 1; return steps > 3 }
            },
            ConformanceCase("never", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { s in s.settle { false } },
            ConformanceCase("forTime", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { s in s.settle(for: 0) { false } },
        ], on: RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)]))

        XCTAssertEqual(lines, [
            "Conformance Nowhere · Handed/comes: passed", "Conformance Nowhere · Handed/never: failed",
            "Conformance Nowhere · Handed/forTime: failed",
        ])
        XCTAssertEqual(failures, [
            "Nowhere · never: what the case waited for never came",
            "Nowhere · forTime: what the case waited for never came",
        ])
    }

    /// A WAIT GOES ON WHILE A RESUMED HANDLER HAS YET TO RUN: work on its way is no wait run out - under load a
    /// handler runs steps later than on a quiet machine - and one that never runs is said, stranded.
    func testAWaitGoesOnWhileAResumedHandlerHasYetToRun() {
        let pending = Renderer.shared.resumesPending
        defer { Renderer.shared.resumesPending = pending }
        var steps = 0
        run([
            ConformanceCase("late", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { s in
                Renderer.shared.resumesPending += 1
                s.settle {
                    steps += 1
                    if steps == 400 { Renderer.shared.resumesPending -= 1 }
                    return steps > 400
                }
            },
            ConformanceCase("stranded", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { s in
                Renderer.shared.resumesPending += 1
                defer { Renderer.shared.resumesPending -= 1 }
                s.settle { false }
            },
        ], on: RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)]))

        XCTAssertEqual(lines, [
            "Conformance Nowhere · Handed/late: passed", "Conformance Nowhere · Handed/stranded: failed",
        ])
        XCTAssertEqual(failures, ["Nowhere · stranded: what the case waited for never came: a resumed handler never ran again"])
    }

    /// A wait on what the driver cannot read runs out saying so, as the read itself would: the case ends as what the
    /// driver cannot do, though the wait let the read's failure pass.
    func testAWaitOnWhatTheDriverCannotReadSaysSo() {
        let driver = RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)])
        driver.cannot["read what the screen reader said"] = "No path yet."
        let verdicts = run([ConformanceCase("waits", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { s in
            s.settle { (try? s.announced()) == ["Saved"] }
        }], on: driver)

        XCTAssertEqual(failures, [])
        XCTAssertEqual(
            HostVerdict.text(verdicts), "Toggle.isOn: cannot read what the screen reader said - No path yet.\n")
    }

    /// A read the driver cannot do, which the case lets pass, ends the case as what the driver cannot do: a user's
    /// try the control may refuse proves nothing where the driver never tried.
    func testWhatTheDriverCannotDoThoughTheCaseLetItPassSaysSo() {
        let driver = RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)])
        driver.cannot["read what the screen reader said"] = "No path yet."
        let verdicts = run([ConformanceCase("tries", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { s in
            _ = try? s.announced()
            s.expect(true, true)
        }], on: driver)

        XCTAssertEqual(failures, [])
        XCTAssertEqual(
            HostVerdict.text(verdicts), "Toggle.isOn: cannot read what the screen reader said - No path yet.\n")
    }

    /// A member the host realizes, in a case another member stops for good - never had, or the application's own -
    /// says why it went unproved there, giving way to any case that judges it: never a cell left empty, which reads
    /// as not realized.
    func testARealizedMemberOfACaseStoppedForGoodSaysWhy() {
        let verdicts = run([
            ConformanceCase("both", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self), VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)]) { _ in },
        ], on: RegisterOnly(realizing: [
            .complete(ToggleElementContract.isOn), .notPlanned(ToggleElementContract.toggled, reason: "No turns here."),
        ]))

        XCTAssertEqual(HostVerdict.text(verdicts), """
            Toggle.isOn: does not apply - its case covers Toggle.toggled too, which this host never has
            Toggle.toggled: – No turns here.

            """)
    }

    /// A color StateUI draws shows as the screen shows it: each channel a few steps off, as smoothing an edge leaves
    /// it, is the color; more is another, and nothing is none.
    func testAColorShowsWithinTheStepsSmoothingTakes() {
        let red = Color(red: 255, green: 0, blue: 0)
        XCTAssertTrue(ShownColor(Color(red: 253, green: 0, blue: 0)).shows(red))
        XCTAssertTrue(ShownColor(Color(red: 251, green: 4, blue: 0, opacity: 251.0 / 255)).shows(red))
        XCTAssertFalse(ShownColor(Color(red: 250, green: 0, blue: 0)).shows(red))
        XCTAssertFalse(ShownColor(Color(red: 255, green: 0, blue: 5)).shows(red))
        XCTAssertFalse(CaseHarness.shows(nil, red))

        run([ConformanceCase("paints", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { s in
            s.expect(ShownColor(Color(red: 253, green: 0, blue: 0)), shows: red)
            s.expect(nil, shows: red, "on its outline")
        }], on: RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)]))
        XCTAssertEqual(failures, ["Nowhere · paints: \(red) expected, nothing came - on its outline"])
    }

    /// A place stands within its tolerance only where each of its four numbers is a number within it: one a host
    /// reads as not a number fails.
    func testAPlaceWithANumberMissingFails() {
        var said: [String] = []
        let harness = CaseHarness(driver: RegisterOnly(realizing: []), case: "placed", report: { said.append($0.message) })
        let place = Rect(x: 10, y: 20, width: 30, height: 40)
        harness.expect(Rect(x: 10.5, y: 19.5, width: 30, height: 40.5), place, within: 1)
        XCTAssertEqual(said, [])
        for missing in [Rect(x: .nan, y: 20, width: 30, height: 40), Rect(x: 10, y: .nan, width: 30, height: 40),
                        Rect(x: 10, y: 20, width: .nan, height: 40), Rect(x: 10, y: 20, width: 30, height: .nan)] {
            harness.expect(missing, place, within: 1)
        }
        XCTAssertEqual(said.count, 4)
    }

    /// What a driver cannot do is a failure unless the driver says why it cannot; where it says why, the members stay
    /// empty with its words.
    func testADriverThatCannotSaysWhyOrFails() {
        let driver = RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)])
        let cannot = ConformanceCase("reads", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { _ in
            throw DriverCannot("read isOn of Toggle")
        }

        run([cannot], on: driver)
        XCTAssertEqual(failures, ["Nowhere · reads: the driver cannot read isOn of Toggle, and says nothing of why"])

        failures = []
        lines = []
        driver.cannot = ["read isOn of Toggle": "The toolkit keeps it."]
        let verdicts = run([cannot], on: driver)
        XCTAssertEqual(failures, [])
        XCTAssertEqual(lines, [
            "Conformance Nowhere · Handed/reads: cannot read isOn of Toggle - The toolkit keeps it.",
        ])
        XCTAssertEqual(HostVerdict.text(verdicts), "Toggle.isOn: cannot read isOn of Toggle - The toolkit keeps it.\n")
    }

    /// A driver may say why for what it lists nowhere: the case says it, and each member it covers is empty with it.
    func testADriverSaysWhyForWhatItHasNoPathFor() {
        let driver = RegisterOnly(realizing: [.complete(ToggleElementContract.isOn)])
        driver.otherwise = "No path yet."
        let verdicts = run([ConformanceCase("reads", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { _ in
            throw DriverCannot("read isOn of Toggle")
        }], on: driver)

        XCTAssertEqual(failures, [])
        XCTAssertEqual(HostVerdict.text(verdicts), "Toggle.isOn: cannot read isOn of Toggle - No path yet.\n")
    }

    /// A case needing what the platform holds nothing of does not apply there: another case's verdict on a member
    /// stands alone, and a member no other case judges stays empty with why - whether the driver lists it or its
    /// read says so.
    func testACaseThePlatformHoldsNothingForDoesNotApply() {
        let driver = RegisterOnly(realizing: [.complete(ToggleElementContract.isOn), .complete(ToggleElementContract.toggled)])
        driver.platformHasNone = ["read isOn of Toggle": "The toolkit keeps no such value; its effect proves it."]
        let verdicts = run([
            ConformanceCase("reads", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self), VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)]) { _ in
                throw DriverCannot("read isOn of Toggle")
            },
            ConformanceCase("sees", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { _ in },
        ], on: driver)

        XCTAssertEqual(failures, [])
        XCTAssertEqual(HostVerdict.text(verdicts), """
            Toggle.isOn: ✅
            Toggle.toggled: does not apply - read isOn of Toggle - The toolkit keeps no such value; its effect proves it.

            """)

        let said = run([
            ConformanceCase("marks", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { _ in
                throw DriverCannot("read a level", because: "The toolkit marks no level.")
            },
            ConformanceCase("sees", proves: [VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)]) { _ in },
        ], on: driver)
        XCTAssertEqual(HostVerdict.text(said), "Toggle.isOn: ✅\n")
    }

    /// A CASE NEEDING WHAT THE HOST NEVER HAS DOES NOT APPLY THERE: it waits for nothing that will come, and gives way to
    /// any other case of the same member.
    func testACaseNeedingAMemberNeverHadDoesNotApply() {
        let toggled = VerdictSubject(ToggleElementContract.toggled, on: ToggleContract.self)
        let isOn = VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)
        let driver = RegisterOnly(realizing: [
            .complete(ToggleElementContract.isOn), .complete(ToggleElementContract.toggled),
            .notPlanned(StepperContract.step, reason: "No steps here."),
        ])
        let verdicts = run([
            ConformanceCase("steps", proves: [isOn, toggled], needs: [VerdictSubject(StepperContract.step)]) { _ in },
            ConformanceCase("reads", proves: [isOn]) { _ in },
        ], on: driver)
        XCTAssertEqual(HostVerdict.text(verdicts), """
            Toggle.isOn: ✅
            Toggle.toggled: does not apply - its case covers Stepper.step too, which this host never has

            """)
    }
}
