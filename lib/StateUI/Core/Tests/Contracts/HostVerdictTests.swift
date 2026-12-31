// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A verdict is the one line a host's run writes of a member, and the dictionary's mark is read from it alone.
@MainActor
final class HostVerdictTests: XCTestCase {
    /// Every verdict reads back as it was written, the element itself among them.
    func testAVerdictReadsBackAsItWasWritten() {
        let verdicts = [
            HostVerdict(element: "Button", member: nil, mark: .proven),
            HostVerdict(element: "Button", member: "clicked", mark: .proven),
            HostVerdict(element: "DatePicker", member: "format", mark: .partial(missing: "No pattern: the user's way.")),
            HostVerdict(element: "Map", member: "region", mark: .notPlanned(reason: "No map service: here.")),
            HostVerdict(element: "Line", member: "x1", mark: .notRealized),
            HostVerdict(element: "TextField", member: "submitted", mark: .cannot("submit on TextField - The keyboard's.")),
            HostVerdict(element: "SidebarView", member: nil, mark: .waiting(on: "SidebarView.showsSidebar")),
            HostVerdict(element: "Toggle", member: "toggled", mark: .failed("true expected, false came")),
            HostVerdict(element: "Text", member: "text", mark: .partly("cannot read text of Text - Hidden.")),
            HostVerdict(element: "Text", member: "tapped", mark: .byHost("tap on Text: the recognizer is handed it")),
            HostVerdict(element: "MapMarker", member: "label", mark: .byApplication),
            HostVerdict(element: "Line", member: "isEnabled", mark: .inapplicable("read isEnabled of Line - None.")),
        ]

        for verdict in verdicts {
            XCTAssertEqual(HostVerdict(line: verdict.description), verdict, verdict.description)
        }
        XCTAssertEqual(HostVerdict.read(HostVerdict.text(verdicts))?.sorted { $0.subject < $1.subject },
                       verdicts.sorted { $0.subject < $1.subject })
    }

    /// A line that says no verdict is refused: a mark nobody can read is no mark.
    func testALineThatSaysNoVerdictIsRefused() {
        for line in ["Button.clicked", "Button.clicked: yes", "Button.clicked: ☑️ ", "Button.clicked: – ",
                     "Button..clicked: ✅", ": ✅", "Button clicked: ✅", "Button.clicked.twice: ✅", "Button: waits on ", "Button: ❌ ", "Button: ◐ ", "Button: ✓ "] {
            XCTAssertNil(HostVerdict(line: line), line)
        }
        XCTAssertNil(HostVerdict.read("Button: ✅\nwhat?\n"))
    }

    /// One verdict a subject, the worst its cases gave: a failure over everything, a proof beside a case that could
    /// not run or read only partly proven, a proof whole only where every case proved it, and the host realizing
    /// nothing below any word of a case; the text is sorted, so a run writes the same lines every time.
    func testOneVerdictASubjectTheWorst() {
        let text = HostVerdict.text([
            HostVerdict(element: "Toggle", member: "isOn", mark: .cannot("read isOn of Toggle - Hidden.")),
            HostVerdict(element: "Toggle", member: "isOn", mark: .proven),
            HostVerdict(element: "Toggle", member: "toggled", mark: .proven),
            HostVerdict(element: "Toggle", member: "toggled", mark: .failed("true expected, false came")),
            HostVerdict(element: "Toggle", member: "toggled", mark: .proven),
            HostVerdict(element: "Button", member: "icon", mark: .notRealized),
            HostVerdict(element: "Button", member: "icon", mark: .cannot("read icon of Button - Hidden.")),
            HostVerdict(element: "Button", member: "text", mark: .proven),
            HostVerdict(element: "Button", member: "text", mark: .partial(missing: "No wrap.")),
            HostVerdict(element: "SidebarView", member: nil, mark: .waiting(on: "SidebarView.showsSidebar")),
            HostVerdict(element: "SidebarView", member: nil, mark: .proven),
            HostVerdict(element: "Stepper", member: nil, mark: .notRealized),
            HostVerdict(element: "Stepper", member: nil, mark: .waiting(on: "Stepper.step")),
            HostVerdict(element: "Text", member: nil, mark: .proven),
            HostVerdict(element: "Text", member: nil, mark: .proven),
            HostVerdict(element: "Text", member: "tapped", mark: .byHost("tap on Text: handed")),
            HostVerdict(element: "Text", member: "tapped", mark: .proven),
            HostVerdict(element: "Text", member: "text", mark: .byHost("read text of Text: kept")),
            HostVerdict(element: "Text", member: "text", mark: .byHost("read text of Text: kept")),
            HostVerdict(element: "Text", member: "opacity", mark: .byHost("read opacity of Text: kept")),
            HostVerdict(element: "Text", member: "opacity", mark: .cannot("read opacity of Text - No path.")),
        ])

        XCTAssertEqual(text, """
            Button.icon: cannot read icon of Button - Hidden.
            Button.text: ☑️ No wrap.
            SidebarView: ◐ waits on SidebarView.showsSidebar
            Stepper: waits on Stepper.step
            Text: ✅
            Text.opacity: ◐ cannot read opacity of Text - No path.
            Text.tapped: ✅
            Text.text: ✓ read text of Text: kept
            Toggle.isOn: ◐ cannot read isOn of Toggle - Hidden.
            Toggle.toggled: ❌ true expected, false came

            """)
    }

    /// A verdict whose words run over lines - a failure quoting what came - is still one line, so the family's text
    /// reads back.
    func testAVerdictOverSeveralLinesIsWrittenAsOne() throws {
        let failed = HostVerdict(element: "Text", member: "text", mark: .failed("\"a\nb\" expected,\r\n\"a\" came"))

        let read = try XCTUnwrap(HostVerdict.read(HostVerdict.text([failed])))

        XCTAssertEqual(read.map(\.subject), ["Text.text"])
        XCTAssertFalse(failed.description.contains("\n"))
        XCTAssertFalse(failed.description.contains("\r"))
    }

    /// The worst of a subject's verdicts is the same whatever order its cases ran in: a family's cases moved, or its
    /// files read in another order, change no mark.
    func testTheWorstIsTheSameInEveryOrder() {
        let verdicts = [
            HostVerdict(element: "Slider", member: "value", mark: .proven),
            HostVerdict(element: "Slider", member: "value", mark: .waiting(on: "Slider.step")),
            HostVerdict(element: "Slider", member: "value", mark: .cannot("read value of Slider - Hidden.")),
        ]
        let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
        let texts = Set(orders.map { order in HostVerdict.text(order.map { verdicts[$0] }) })

        XCTAssertEqual(texts.count, 1, texts.sorted().joined(separator: " | "))
    }

    /// The worst is the same however the verdicts are grouped: ◐ says the first reason of every case that did not
    /// prove the subject, whichever part of its family each ran in.
    func testTheWorstIsTheSameInEveryGrouping() {
        let subject = { (mark: HostVerdict.Mark) in HostVerdict(element: "Slider", member: "value", mark: mark) }
        let (late, early) = (subject(.cannot("read Z - Hidden.")), subject(.waiting(on: "Slider.step")))
        let whole = HostVerdict.text([late, early, subject(.proven)])
        for groups in [[[late, subject(.proven)], [early]], [[early, subject(.proven)], [late]], [[late], [early], [subject(.proven)]]] {
            let parts = groups.flatMap { HostVerdict.merged($0) }
            XCTAssertEqual(HostVerdict.text(parts), whole)
        }
        XCTAssertEqual(whole, "Slider.value: ◐ cannot read Z - Hidden.\n")
    }

    /// A case that does not apply on the host - its platform holds nothing the case reads - judges a subject only
    /// where no other case does: beside a proof, written in another part of its family, the proof stands whole.
    func testACaseThatDoesNotApplyGivesWayToAnyOther() {
        let text = HostVerdict.text([
            HostVerdict(element: "Polygon", member: "isEnabled", mark: .inapplicable("read isEnabled of Polygon - None.")),
            HostVerdict(element: "Polygon", member: "isEnabled", mark: .proven),
            HostVerdict(element: "Line", member: "isEnabled", mark: .byHost("tap on Line: handed")),
            HostVerdict(element: "Line", member: "isEnabled", mark: .inapplicable("read isEnabled of Line - None.")),
            HostVerdict(element: "Text", member: "isEnabled", mark: .inapplicable("read isEnabled of Text - None.")),
        ])

        XCTAssertEqual(text, """
            Line.isEnabled: ✓ tap on Line: handed
            Polygon.isEnabled: ✅
            Text.isEnabled: does not apply - read isEnabled of Text - None.

            """)
    }

    /// A run's text says, over its verdicts, the revision of its family the run was made at; reading it gives both
    /// back, and a text without the line gives no revision.
    func testARunsTextCarriesItsRevision() throws {
        let verdicts = [HostVerdict(element: "Text", member: nil, mark: .proven)]
        let text = HostVerdict.text(verdicts, revision: "2.1")

        XCTAssertEqual(text, "# revision 2.1\nText: ✅\n")
        XCTAssertEqual(HostVerdict.read(text), verdicts)
        XCTAssertEqual(HostVerdict.revision(of: text), "2.1")
        XCTAssertEqual(HostVerdict.withoutRevision(text), "Text: ✅\n")
        XCTAssertNil(HostVerdict.revision(of: HostVerdict.text(verdicts)))
        XCTAssertNil(HostVerdict.read("# something else\nText: ✅\n"), "a comment other than the revision is no verdict")
    }

    /// A family's revision on a host is its own on every host, then the host's own, each 1 where no line names it;
    /// a verdict file is stale where it names another revision, or none - and a change of the sources is none.
    func testAFamilyStandsAtTheRevisionItsLinesSay() {
        let revisions = """
            # Slider 9 in a comment says nothing
            Slider 2
            winui Slider 3
            appkit Button 4
            """

        XCTAssertEqual(HostVerdict.revision(of: "Slider", on: "winui", in: revisions), "2.3")
        XCTAssertEqual(HostVerdict.revision(of: "Slider", on: "gtk", in: revisions), "2.1")
        XCTAssertEqual(HostVerdict.revision(of: "Button", on: "appkit", in: revisions), "1.4")
        XCTAssertEqual(HostVerdict.revision(of: "Text", on: "winui", in: revisions), "1.1")

        let held = "# revision 2.1\nSlider: ✅\n"
        XCTAssertFalse(HostVerdict.isStale(held, family: "Slider", on: "gtk", in: revisions))
        XCTAssertTrue(HostVerdict.isStale(held, family: "Slider", on: "winui", in: revisions), "WinUI's own was raised")
        XCTAssertTrue(HostVerdict.isStale("Slider: ✅\n", family: "Slider", on: "gtk", in: revisions), "no revision")
        XCTAssertTrue(HostVerdict.isStale(nil, family: "Slider", on: "gtk", in: revisions), "no file")

        // A family in parts stands fresh only where every part does; one unread part is the family's.
        XCTAssertEqual(HostVerdict.standing(of: [held], family: "Slider", on: "gtk", in: revisions), .fresh)
        XCTAssertEqual(HostVerdict.standing(of: [held, "# revision 1.1\nSlider: ✅\n"], family: "Slider", on: "gtk", in: revisions), .stale)
        XCTAssertEqual(HostVerdict.standing(of: [], family: "Slider", on: "gtk", in: revisions), .missing)
        XCTAssertEqual(HostVerdict.standing(of: [held, "# revision 2.1\nnot a verdict\n"], family: "Slider", on: "gtk", in: revisions), .invalid)
    }
}
