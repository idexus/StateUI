// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class PackageTestsTests: XCTestCase {
    /// Missing counts invalidate failures and known-issue passes without hiding the next test.
    func testAParameterizedOutcomeNeedsACountEvenWithIssues() {
        for name in ["check(_:)", "\"amount\" (aka 'check(_:)')"] {
            for (mark, ending, status) in [("✘", "failed after 0.001 seconds with 1 issue.", "failed"),
                                           ("━", "passed after 0.001 seconds with 1 known issue.", "passed")] {
                let start = "◇ Test \(name) started."
                let next = "✔ Test next() passed after 0.001 seconds."
                let valid = "\(mark) Test \(name) with 1 test case \(ending)"
                let invalid = "\(mark) Test \(name) \(ending)"
                XCTAssertEqual(TestReport([start, valid]).finished.map(\.status.rawValue), [status])
                XCTAssertEqual(TestReport([start, invalid, next]).finished.map(\.status), [.passed])
            }
        }
        XCTAssertEqual(TestReport(["✔ Test \"amount\" passed after 0.001 seconds."]).finished.map(\.status), [.passed])
    }

    /// The recorder distinguishes completed, skipped and merely listed functions.
    func testACapturedInventoryAloneSuppliesNoCompletion() throws {
        let stream = try capture("stream10-58334.jsonl")
        let report = TestReport([], events: stream)
        XCTAssertEqual(report.finished.map(\.status), [.skipped, .passed, .skipped, .passed])
        let missing = "StateUIToolingTests.Judgment10ProducerTests/cancelled(_:)"
        XCTAssertTrue(PackageTests.results([missing], lines: [], succeeded: true, events: stream).first?.status == .failed)
        let lines = try capture("count10.txt").components(separatedBy: "\n")
        XCTAssertEqual(TestReport(lines).finished.map(\.status), [.passed, .passed, .skipped])
    }

    /// Deleting only the recorded count invalidates the completion.
    func testACapturedPassNeedsItsCaseCount() throws {
        let log = try capture("count10.txt").components(separatedBy: "\n")
        let start = try XCTUnwrap(log.firstIndex { $0.hasSuffix("Test check(_:) started.") })
        let end = try XCTUnwrap(log.firstIndex { $0.contains("Test check(_:) with 1 test case passed") })
        let lines = Array(log[start...end])
        XCTAssertEqual(TestReport(lines).finished.map(\.status.rawValue), ["passed"])
        let changed = lines.map { $0.replacingOccurrences(of: " with 1 test case", with: "") }
        XCTAssertFalse(TestReport(changed).ranAny, "the only case count was removed from the Mac record")
    }

    /// A verbose alias carries the same signature as a plain name.
    func testAStartedParameterizedFunctionReportsItsCaseCount() {
        for name in ["check(_:)", "\"amount\" (aka 'check(_:)')"] {
            let lines = ["◇ Test run started.", "◇ Test \(name) started.",
                         "◇ Test case passing 1 argument n → 3 to \(name) started.",
                         "✔ Test \(name) passed after 0.001 seconds."]
            XCTAssertTrue(TestReport(lines).finished.isEmpty, "missing case count proved a pass for \(name)")
        }
    }

    /// A mixed selection isolates the scalar XCTest expression from Swift Testing.
    func testAMixedSelectionKeepsEachRunnersFilter() throws {
        let method = "M.Case/testCaf\u{E9}"
        let other = "M.Case/testCafe\u{301}"
        let signature = "M.Suite/total(_:)"
        let filters = try PackageInventory(xctest: [method], swiftTesting: [signature]).filters([signature, method])
        XCTAssertEqual(filters.count, 2)
        let cases = try XCTUnwrap(filters.first)
        let functions = try XCTUnwrap(filters.last)
        XCTAssertEqual(cases.first, "--disable-swift-testing")
        XCTAssertEqual(functions.first, "--disable-xctest")
        let pattern = try XCTUnwrap(cases.last)
        XCTAssertNotNil(method.range(of: pattern, options: .regularExpression))
        XCTAssertNil(other.range(of: pattern, options: .regularExpression))
        let function = try XCTUnwrap(functions.last)
        XCTAssertFalse(function.contains("(?u)"))
        XCTAssertNotNil((signature + "/Tests.swift:1:2").range(of: function, options: .regularExpression))
        XCTAssertNil(method.range(of: function, options: .regularExpression))
    }

    /// Discovery, selection and completion counts use the same scalar identity.
    func testAPackageKeepsBothSpellingsAndCountsEachOnce() throws {
        let methods = ["testCaf\u{E9}", "testCafe\u{301}"]
        let entries = methods.map { name in
            TestEntry(id: "M.PriceTests/" + name, name: "PriceTests/" + name, selectors: ["PriceTests/" + name])
        }
        let ids = entries.map(\.id)
        for entry in entries {
            let selected = try PackageTests.select(entries, names: [entry.name], ids: nil)
            XCTAssertEqual(selected.map { Array($0.utf8) }, [Array(entry.id.utf8)])
            XCTAssertThrowsError(try PackageTests.select(entries.filter { !$0.id.utf8.elementsEqual(entry.id.utf8) },
                                                         names: nil, ids: [entry.id]))
        }
        let lines = methods.map { "Test Case 'M.PriceTests.\($0)' passed (0.001 seconds)" }
        XCTAssertEqual(PackageTests.results(ids, lines: lines.reversed(), succeeded: true).map(\.status), [.passed, .passed])
        XCTAssertEqual(PackageTests.results(ids, lines: [lines[0], lines[0]], succeeded: true).map(\.status),
                       [.passed, .failed, .failed])
    }

    /// Interleaved JSON events keep an issue with its own test.
    func testAPendingFailureBelongsToOneScalarSpelling() {
        let ids = ["M.Suite/caf\u{E9}()", "M.Suite/cafe\u{301}()"]
        func event(_ kind: String, _ id: String) -> String {
            #"{"payload":{"kind":"\#(kind)","testID":"\#(id)/Tests.swift:1:1"}}"#
        }
        let events = [event("issueRecorded", ids[0]), event("testEnded", ids[1]), event("testEnded", ids[0])]
        XCTAssertEqual(TestReport([], events: events.joined(separator: "\n")).finished.map(\.status), [.passed, .failed])
    }

    /// A canonically equivalent method cannot supply a selected result.
    func testASelectedPackageRequiresTheSameID() {
        let selected = "M.PriceTests/testCaf\u{E9}"
        let line = "Test Case 'M.PriceTests.testCafe\u{301}' passed (0.001 seconds)"
        XCTAssertTrue(PackageTests.results([selected], lines: [line], succeeded: true).contains { $0.status == .failed },
                      "a sibling result supplied package coverage")
    }

    /// A plain or aliased empty parameter list rules out a case count.
    func testACaseCountRequiresParameters() {
        for name in ["check()", "\"named\" (aka 'check()')"] {
            let line = "✔ Test \(name) with 2 test cases passed after 0.001 seconds."
            XCTAssertFalse(TestRun.ranAny([line]), line)
        }
    }

    /// A parameterized function can be disabled but cannot end in a timed cancellation.
    func testATimedCancellationRequiresANonparameterizedFunction() {
        for name in ["check(_:)", "\"named\" (aka 'check(_:)')"] {
            let line = "➜ Test \(name) was cancelled after 0.001 seconds."
            XCTAssertFalse(TestRun.ranAny([line]), line)
        }
        XCTAssertEqual(TestReport(["➜ Test check(_:) skipped."]).finished.map(\.status.rawValue), ["skipped"])
        XCTAssertTrue(TestRun.ranAny(["✔ Test check(_:) with 2 test cases passed after 0.001 seconds."]))
    }

    /// The runner prints representable seconds without leading zeros.
    func testADurationHasBoundedUnpaddedSeconds() {
        for duration in ["00.001", "01.234", "9223372036854775808.001", String(repeating: "9", count: 100) + ".001",
                         "0." + String(repeating: "9", count: 100), "0.12", "0.1234"] {
            for name in ["check()", "run with 1 test in 1 suite"] {
                XCTAssertFalse(TestRun.ranAny(["✔ Test \(name) passed after \(duration) seconds."]), duration)
            }
        }
        XCTAssertTrue(TestRun.ranAny(["✔ Test check() passed after \(Int.max).001 seconds."]))
    }

    /// A malformed repetition inside a multiline name cannot expose an embedded result.
    func testARepetitionNeedsAnUnpaddedIterationAboveOneAndAFinalPeriod() {
        for suffix in ["0).", "1).", "02).", "2)", "2). more", "9223372036854775808)."] {
            let lines = ["◇ Test \"amount\" started (repetition " + suffix, "✔ Test hidden() passed after 0.001 seconds.",
                         "end\" started.", "➜ Test later() skipped."]
            XCTAssertEqual(TestReport(lines).finished.map(\.status), [.skipped], suffix)
        }
    }

    /// A repeated start ends at its period and contributes no outcome.
    func testARepeatedStartLeavesThePassAndNextXCTestVisible() {
        let lines = ["◇ Test run started.", "➜ Test offline() skipped.",
                     "◇ Test \"amount\" started.", "◇ Test \"amount\" started (repetition 2).",
                     "✔ Test \"amount\" passed after 0.001 seconds.",
                     "✔ Test run with 2 tests in 1 suite passed after 0.001 seconds.",
                     "Test Case 'Other.testOne' passed (0.001 seconds)"]
        XCTAssertFalse(TestReport(Array(lines.dropLast())).skippedAll, "repeat consumed the pass")
        XCTAssertEqual(TestReport(lines).names.map(\.id), ["Other/testOne"])
    }

    /// A cancellation after a repeated start belongs to the repeated test.
    func testARepeatedStartLeavesCancellationVisible() {
        let lines = ["◇ Test \"check\" started.", "◇ Test \"check\" started (repetition 2).",
                     "➜ Test \"check\" was cancelled after 0.001 seconds: \"off\"",
                     "✔ Test later() passed after 0.001 seconds."]
        XCTAssertEqual(TestReport(lines).finished.map(\.status.rawValue), ["skipped", "passed"])
    }

    /// Individual cancelled arguments leave the enclosing test with its own verdict.
    func testACaseCancellationPreservesTheParentVerdict() throws {
        let stream = try capture("stream9-84248.jsonl")
        var reader = OutputLines()
        let lines = reader.take(try capture("producer9.txt").utf8)
        XCTAssertEqual(TestReport(lines).finished.map(\.status), [.skipped, .passed, .passed, .skipped, .passed, .passed])
        let actual = TestReport([], events: stream).finished
        func statuses(_ name: String) -> [String] {
            actual.filter { $0.id?.hasPrefix("StateUIToolingTests.Judgment9ProducerTests/" + name + "/") == true }.map(\.status.rawValue)
        }
        XCTAssertEqual(statuses("mixed(_:)"), ["passed"])
        XCTAssertEqual(statuses("stopped()"), ["skipped"])
        XCTAssertEqual(statuses("all(_:)"), ["passed"])
    }

    /// A verbose display name can carry its function name. Detail, suite and argument lines add no results.
    func testAVerboseNameAndDiagnosticsBelongToOneTest() {
        let name = "\"\u{301}sum\" (aka 'total(_:)')"
        let lines = ["◇ Test run started.", "◇ Suite Totals started.", "◇ Test \(name) started.",
                     "◇ Test case passing 1 argument n → 3 to \(name) started.",
                     "⚠\u{fe0e} Test \(name) recorded a warning with 1 argument n → 3 at T.swift:1:1: Issue recorded",
                     "▲ Test \(name) recorded a warning: Issue recorded", "↳ first", "→ second", "± difference",
                     "⎙ Attached 'result' to \(name).", "✔ Test case passing 1 argument n → 3 to \(name) passed after 0.001 seconds.",
                     "✔ Test \(name) with 1 test case passed after 0.001 seconds with 2 warnings.",
                     "✔ Suite Totals passed after 0.001 seconds with 2 warnings.",
                     "✔ Test run with 1 test in 1 suite passed after 0.001 seconds with 2 warnings."]
        XCTAssertEqual(TestReport(lines).finished.map(\.status), [.passed])
    }

    /// Real Mac records keep Unicode data inside names, labels, diagnostics and reasons.
    func testACapturedRunKeepsEveryCompletion() throws {
        for (file, expected) in [
            ("warning", ["skipped", "passed"]),
            ("tip-label", ["skipped", "passed"]),
            ("tip-unicode", ["skipped", "passed", "passed"]),
            ("producer8", ["skipped", "passed", "skipped", "skipped", "passed",
                           "skipped", "passed", "passed", "skipped", "passed"])
        ] {
            var reader = OutputLines()
            let lines = reader.take(try capture(file + ".txt").utf8)
            XCTAssertEqual(TestReport(lines).finished.map(\.status.rawValue), expected, file)
            XCTAssertFalse(TestRun.skippedAll(lines), file)
            XCTAssertTrue(TestRun.ranAny([try XCTUnwrap(lines.last)]), file)
        }
    }

    /// The same eight combinations of errors, warnings and known issues end tests and runs.
    func testACompletionMatchesTheRunnerSymbolAndIssueList() {
        let next = "Test Case 'Other.testOne' passed (0.001 seconds)"
        for marks in [["◇", "✔", "━", "✘"], ["◊", "√", "-", "×"],
                      ["\u{1007c8}", "\u{10105b}", "\u{100882}", "\u{100884}"]] {
            for (index, totals) in [
                (1, ""), (1, " with 1 warning"), (2, " with 2 known issues"),
                (2, " with 2 warnings and 1 known issue"), (3, " with 1 issue"),
                (3, " with 2 issues (including 1 warning)"), (3, " with 3 issues (including 2 known issues)"),
                (3, " with 4 issues (including 2 warnings and 1 known issue)")
            ] {
                let status = index == 3 ? "failed" : "passed"
                let ending = " \(status) after 0.001 seconds\(totals)."
                let mark = marks[index]
                let summary = "\(mark) Test run with 1 test in 1 suite" + ending
                let lines = ["\(marks[0]) Test run started.", "\(mark) Test verify()" + ending, summary, next]
                XCTAssertEqual(TestReport(lines).finished.map(\.status.rawValue), [status, "passed"], summary)
                XCTAssertEqual(TestReport(lines).names.map(\.id), ["Other/testOne"], summary)
                XCTAssertEqual(TestRun.ranAny([summary]), index != 3, summary)
                for other in marks where other != mark {
                    XCTAssertFalse(TestRun.ranAny(["\(other) Test verify()" + ending]), other + ending)
                }
            }
        }
        for bad in ["× Test example() failed after 0.001 seconds.", "➜ Test example() skipped",
                    "√ Test example() passed after 0.001 seconds with 01 warning.",
                    "√ Test example() passed after 0.001 seconds with 2 warning.",
                    "× Test example() failed after 0.001 seconds with 2 issues (including 1 warning and 1 known issue).",
                    "× Test example() failed after 0.001 seconds with 2 issues (including 9223372036854775808 warnings)."] {
            XCTAssertFalse(TestRun.ranAny([bad]), bad)
        }
    }

    /// A quote and a following combining mark are separate scalars, including across physical lines.
    func testAQuotedNameOrReasonCanStartWithAnAccent() {
        let pass = "✔ Test \"\u{301}display\" passed after 0.001 seconds."
        for reason in ["➜ Test accent() skipped: \"\u{301}accent\"",
                       "➜ Test \"quote\" skipped: \"\u{301}first\u{2028}second\""] {
            XCTAssertEqual(TestReport([reason, pass]).finished.map(\.status), [.skipped, .passed])
        }
        XCTAssertEqual(TestReport(["◇ Test \"\u{301}first", "last\" started.", pass]).finished.map(\.status), [.passed])
    }

    /// Cancellation has a duration, optional nonfatal issues and an optional quoted reason.
    func testACancelledNameDoesNotConsumeTheFollowingPass() {
        let pass = "✔ Test later() passed after 0.001 seconds."
        for mark in ["➜", "\u{10065f}"] {
            for ending in [["."], [": \"stopped\""], [" with 1 warning: \"\u{301}stop", "here\""],
                           [" with 1 warning and 1 known issue."]] {
                let line = "\(mark) Test \"cancelled\" was cancelled after 0.001 seconds" + ending[0]
                let lines = ["◇ Test \"cancelled\" started.", line] + ending.dropFirst() + [pass]
                XCTAssertEqual(TestReport(Array(lines)).finished.map(\.status), [.skipped, .passed], line)
                XCTAssertFalse(TestRun.skippedAll(Array(lines)))
            }
        }
    }

    /// Each parameter needs a placeholder, ordinary identifier or legal raw label.
    func testAFunctionAndItsLabelsAreSwiftNames() {
        for name in ["123()", "total(1st:)", "total(a,b:)", "total(`price\\invalid label`:)",
                     "total(`  `:)", "total(`a\tb`:)", "total(`a\u{a0}b`:)", "total(``:)", "total(`++`:)", "total(`→`:)"] {
            XCTAssertFalse(TestRun.ranAny(["√ Test \(name) passed after 0.001 seconds."]), name)
        }
        for name in ["cost(`price (USD)`:)", "total(`\u{301}x`:)", "cost(_:a$1:)", "`total cost`(`a ) b`:)"] {
            XCTAssertTrue(TestRun.ranAny(["√ Test \(name) with 2 test cases passed after 0.001 seconds."]), name)
        }
    }

    /// A warning leaves the selected test passed, including details with a literal line separator.
    func testAWarningLeavesTheSelectedTestPassed() throws {
        let ids = ["offline()", "amounts()"].map { "StateUIToolingTests.Judgment8WarningTests/" + $0 }
        let events = try capture("stream-95403.jsonl")
        XCTAssertTrue(events.contains("first\u{2028}second"))
        XCTAssertEqual(PackageTests.results(ids, lines: [], succeeded: true, events: events).map(\.status),
                       [.skipped, .passed])
    }

    /// The runner sends both cancellation and end for one occurrence.
    func testACancellationEndsInOneSkippedPhase() throws {
        let events = try capture("stream-92826.jsonl")
        let id = "StateUIToolingTests.Judgment8ProducerTests/cancelled()/Judgment8ProducerTests.swift:10:6"
        let report = TestReport(["✔ Test cancelled() passed after 0.001 seconds."], events: events)
        XCTAssertEqual(report.finished.filter { $0.id == id }.map(\.status), [.skipped])
        XCTAssertEqual(report.finished.count, 10)
    }

    /// Each occurrence keeps its own errors. A failure takes priority over cancellation.
    func testAReportedIssueUsesFailureThenSeverityAndKnownStatus() {
        let id = "Desk.AmountTests/amounts()"
        func event(_ kind: String, _ issue: String = "{}") -> String {
            #"{"kind":"event","payload":{"kind":"\#(kind)","issue":\#(issue),"testID":"\#(id)/File.swift:9:6"}}"#
        }
        let warning = event("issueRecorded", #"{"isFailure":false,"severity":"warning","isKnown":false}"#)
        let legacy = event("issueRecorded", #"{"severity":"warning"}"#)
        let known = event("issueRecorded", #"{"severity":"error","isKnown":true}"#)
        let error = event("issueRecorded", #"{"severity":"error","isKnown":false}"#)
        let explicit = event("issueRecorded", #"{"isFailure":false,"severity":"error"}"#)
        let cancel = event("testCancelled")
        let end = event("testEnded")
        let events = [warning, end, legacy, known, explicit, end, cancel, end,
                      warning, cancel, error, end, error, cancel, end, end].joined(separator: "\n")
        XCTAssertEqual(TestReport([], events: events).finished.map(\.status),
                       [.passed, .passed, .skipped, .failed, .failed, .passed])
    }

    private func capture(_ name: String) throws -> String {
        let file = RepositoryPlanTests.root.appendingPathComponent("tools/StateUI.CLI/Tests/Fixtures/SwiftTesting/" + name)
        return try String(contentsOf: file, encoding: .utf8)
    }

    /// A discovered Swift name must also cover its selected ID when XCTest reports it.
    func testADollarInAnXCTestNameSurvivesSelection() {
        let id = "Desk.Price$Tests/testPrice$USD"
        for name in ["-[Desk.Price$Tests testPrice$USD]", "Desk.Price$Tests.testPrice$USD"] {
            let line = "Test Case '\(name)' passed (0.001 seconds)."
            XCTAssertEqual(PackageTests.results([id], lines: [line], succeeded: true).map(\.status), [.passed])
        }
    }

    /// The three symbol sets share one grammar for results and diagnostics.
    func testARunnerMarkAgreesWithItsRecord() {
        let cases: [(String, SuiteResult.Status?)] = [
            ("\u{10065f}  Test offline() skipped: \"offline\"", .skipped),
            ("\u{10105b}  Test total(`price in dollars`:) with 2 test cases passed after 0.001 seconds.", .passed),
            ("\u{100882}  Test \"known issue\" passed after 0.001 seconds with 1 known issue.", .passed),
            ("\u{100884}  Test \"mixed results\" with 2 test cases failed after 0.001 seconds with 2 issues (including 1 known issue).", .failed),
            ("✔ Test run with 0 tests in 0 suites passed after 0.001 seconds.", nil),
            ("√ Test run with 0 tests in 0 suites passed after 0.001 seconds.", nil),
            ("━ Test known() passed after 0.001 seconds with 1 known issue.", .passed),
            ("- Test known() passed after 0.001 seconds with 1 known issue.", .passed),
            ("× Test broken() failed after 0.001 seconds with 1 issue.", .failed),
            ("➜ Test later() skipped.", .skipped),
            ("- Test known() passed after 0.001 seconds.", nil),
            ("× Test broken() passed after 0.001 seconds.", nil),
            ("√ Test broken() failed after 0.001 seconds with 1 issue.", nil),
        ]
        for (line, status) in cases {
            XCTAssertEqual(TestReport([line]).finished.map(\.status), [status].compactMap { $0 }, line)
        }
    }

    /// The Windows zero summary closes its phase without counting a test. A positive run counts once.
    func testAWindowsRunHasAPhaseAndAPass() {
        let start = "◊ Test run started."
        let zero = "√ Test run with 0 tests in 0 suites passed after 0.001 seconds."
        let pass = "√ Test total(_:) with 2 test cases passed after 0.001 seconds."
        let summary = "√ Test run with 1 test in 1 suite passed after 0.001 seconds."
        let other = "Test Case 'Other.testOne' passed (0.001 seconds)"
        for ending in ["\n", "\r\n", "\r\r\n"] {
            var output = OutputLines()
            let records = [start, other, zero, start, pass, summary]
            let lines = output.take((records.joined(separator: ending) + ending).utf8)
            XCTAssertEqual(TestReport(lines).finished.map(\.status), [.passed])
            XCTAssertTrue(TestReport(lines).names.isEmpty)
            XCTAssertEqual(TestReport([start, pass, summary]).finished.map(\.status), [.passed])
            XCTAssertFalse(TestRun.ranAny([zero]))
            XCTAssertTrue(TestRun.ranAny([summary]))
            XCTAssertEqual(TestReport([start, zero, other]).names.first?.method, "testOne")
        }
    }

    /// A Unicode separator in a quoted reason stays inside its physical record.
    func testASkipMessageWithAUnicodeSeparatorInText() {
        let records = [
            "\u{1007c8}  Test run started.",
            "\u{10065f}  Test \"counts skipped: \"zero\" by default\" skipped: \"first\u{2028}second\"",
            "\u{1007c8}  Test \"later\" started.",
            "\u{10105b}  Test \"later\" passed after 0.001 seconds."
        ]
        XCTAssertEqual(TestReport(records).finished.map(\.status), [.skipped, .passed])
    }

    /// Only unquoted parentheses delimit the parameters of a runner function.
    func testAParameterLabelDoesNotHideThePassBesideASkip() {
        let records = [
            "\u{1007c8}  Test run started.",
            "\u{10065f}  Test offline() skipped: \"offline\"",
            "\u{1007c8}  Test total(`price in dollars`:) started.",
            "\u{1007c8}  Test case passing 1 argument price → 1 to total(`price in dollars`:) started.",
            "\u{1007c8}  Test case passing 1 argument price → 2 to total(`price in dollars`:) started.",
            "\u{10105b}  Test total(`price in dollars`:) with 2 test cases passed after 0.001 seconds."
        ]
        XCTAssertEqual(TestReport(records).finished.map(\.status), [.skipped, .passed])
        XCTAssertFalse(TestRun.skippedAll(records))
        for name in ["total(_:`price (in dollars)`:)", "`total cost`(`a ) b`:)"] {
            XCTAssertTrue(TestRun.ranAny(["✔ Test \(name) with 2 test cases passed after 0.001 seconds."]), name)
        }
        for name in ["total(`cost:)", "total(price in dollars:)", "total(():)"] {
            XCTAssertFalse(TestRun.ranAny(["✔ Test \(name) with 2 test cases passed after 0.001 seconds."]), name)
        }
    }

    /// Counts have no leading zeroes and agree with the noun they quantify.
    func testAPaddedCountIsNotARunnerSummary() {
        for counts in ["01 test in 1 suite", "00 tests", "1 test in 01 suite", "1 tests", "2 tests in 1 suites"] {
            let line = "✔ Test run with \(counts) passed after 0.001 seconds."
            XCTAssertFalse(TestRun.ranAny([line]), line)
        }
    }

    /// LF alone separates JSON events, even for messages longer than a process output chunk.
    func testASkipMessageSurvivesItsUnicodeSeparator() {
        let began = #"{"kind":"event","payload":{"kind":"runStarted"},"version":"6.4.0"}"#
        let name = "DeskTests.OptionalTests/separator()"
        for content in ["first\u{2028}second", "a\u{85}b\u{2029}c", String(repeating: "x", count: 70_000), "first second"] {
            let skip = #"{"kind":"event","payload":{"kind":"testSkipped","messages":[{"symbol":"skip","text":"Test separator() skipped: \"\#(content)\""}],"testID":"DeskTests.OptionalTests\/separator()\/File.swift:17:6"},"version":"6.4.0"}"#
            for ending in ["\n", "\r\n", "\r\r\n"] {
                let events = began + ending + skip + ending
                let result = PackageTests.results([name], lines: [], succeeded: true, events: events)
                XCTAssertEqual(result.map(\.status.rawValue), ["skipped"], ending.debugDescription)
                XCTAssertEqual(TestReport([], events: began + ending + skip).finished.map(\.id), [name + "/File.swift:17:6"])
            }
        }
    }

    /// The listed ID and the event stream agree across LF, CRLF and a twice-translated newline.
    func testAWindowsSkipCoversItsListedID() {
        let id = "DeskTests.OptionalTests/omitted()"
        let began = #"{"payload":{"kind":"runStarted"}}"#
        let skip = #"{"payload":{"kind":"testSkipped","testID":"DeskTests.OptionalTests/omitted()/File.swift:8:2"}}"#
        for ending in ["\n", "\r\n", "\r\r\n"] {
            var output = OutputLines()
            let listed = output.take((id + ending).utf8)
            XCTAssertEqual(listed, [id])
            let events = [began, skip, ""].joined(separator: ending)
            let phases = PackageTests.results(listed, lines: [], succeeded: true, events: events)
            XCTAssertEqual(phases.map(\.status), [.skipped])
        }
    }

    /// A quoted line contributes no XCTest result with or without Swift Testing events.
    func testARecordInsideANameIsNotASecondTest() {
        let line = "Test Case '-[M.GhostTests testGone]' passed (0.001 seconds)."
        let lines = ["\u{10065f}  Test \"before", line, "after\" skipped: \"offline\""]
        let event = #"{"payload":{"kind":"testSkipped","testID":"M.Cases/example()/File.swift:8:2"}}"#
        let phases = PackageTests.results(["M.Cases/example()"], lines: lines, succeeded: true, events: event)
        XCTAssertTrue(SuiteResult(suite: "Only", phases: phases).passed, "display text became an extra XCTest result")
        XCTAssertTrue(TestRun.skippedAll(lines), "display text turned the only skip into a pass")
    }

    /// Only the XCTest phase supplies XCTest results in a mixed run.
    func testASwiftTranscriptCannotSupplyAnXCTestCompletion() {
        let line = "Test Case '-[M.OneTests testA]' passed (0.001 seconds)."
        let lines = [line, "\u{1007c8}  Test run started.", line, "\u{10105b}  Test example() passed after 0.001 seconds."]
        let event = #"{"payload":{"kind":"testSkipped","testID":"M.Cases/example()/File.swift:8:2"}}"#
        let phases = PackageTests.results([a.id, "M.Cases/example()"], lines: lines, succeeded: true, events: event)
        XCTAssertEqual(phases.map(\.status), [.passed, .skipped])
    }

    let a = TestEntry(id: "M.OneTests/testA", name: "OneTests/testA", selectors: ["OneTests", "OneTests/testA"])
    let b = TestEntry(id: "M.OtherOneTests/testB", name: "OtherOneTests/testB", selectors: ["OtherOneTests", "OtherOneTests/testB"])

    func testAWholeModuleSelectsOnlyItsOwnClasses() throws {
        let other = TestEntry(id: "More.OneTests/testA", name: a.name, selectors: a.selectors)
        let entries = [a, b, other]
        XCTAssertEqual(try PackageTests.select(entries, names: ["M"], ids: nil), [a.id, b.id])
        XCTAssertThrowsError(try PackageTests.select(entries, names: ["M", "Missing"], ids: nil))
        XCTAssertThrowsError(try PackageTests.select(entries, names: ["OneTests"], ids: nil))
        XCTAssertThrowsError(try PackageTests.select(entries, names: ["M"], ids: nil, swiftPM: false))
    }

    func testBuildOptionsReachThePackageAndUseTheSanitizedScratchFolder() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("Desk")
        let suite = TestSuiteDescription(id: "desk", detail: "", kind: .package, packageUri: FileURI.string(path))
        var package = PackageTests(suite: suite, tools: ToolResolver())
        XCTAssertEqual(try package.arguments(), ["test", "--package-path", path.path])
        package.configuration = .release
        XCTAssertEqual(try package.arguments().suffix(2), ["--configuration", "release"])
        package.configuration = nil
        package.threadSanitizer = true
        let args = try package.arguments()
        XCTAssertTrue(args.contains("--sanitize=thread"))
        XCTAssertEqual(TestRun.scratch(of: args).path, path.appendingPathComponent(".build/tsan").path)
    }

    func testEverySelectorMustMatch() throws {
        XCTAssertThrowsError(try PackageTests.select([a, b], names: ["OneTests", "Bogus"], ids: nil))
        XCTAssertEqual(try PackageTests.select([a, b], names: ["OneTests", "OneTests/testA"], ids: nil), [a.id])
        XCTAssertEqual(try PackageTests.select([a, b], names: nil, ids: [b.id]), [b.id])
        XCTAssertThrowsError(try PackageTests.select([a, a], names: nil, ids: [a.id]))
        let other = TestEntry(id: "N.OneTests/testA", name: a.name, selectors: a.selectors)
        XCTAssertThrowsError(try PackageTests.select([a, other], names: ["OneTests"], ids: nil))
        XCTAssertThrowsError(try PackageTests.select([a, b], names: nil, ids: ["missing"]))
    }

    func testASkipIsReportedAndCountsOnceEvenWhenNothingRan() throws {
        let event = #"{"payload":{"kind":"testSkipped","testID":"M.OneTests/testA/File.swift:8:2"}}"#
        let darwin = "Test Case '-[M.OneTests testA]' skipped (0.001 seconds)."
        let portable = "Test Case 'OneTests.testA' skipped (0.001 seconds)"
        for (lines, events) in [([darwin], ""), ([portable], ""), ([], event)] {
            let phases = PackageTests.results([a.id], lines: lines, succeeded: true, events: events)
            XCTAssertEqual(SuiteResult(suite: "test", phases: phases).status, .skipped)
            XCTAssertTrue(SuiteResult(suite: "test", phases: phases).passed)
            XCTAssertEqual(try JSONValue(encoding: phases), .array([.object(["name": .string(a.id), "status": .string("skipped")])]))
            let failed = PackageTests.results([a.id], lines: lines, succeeded: false, events: events)
            XCTAssertFalse(SuiteResult(suite: "test", phases: failed).passed)
            XCTAssertEqual(failed.first, phases.first)
        }
        for lines in [[darwin, darwin], [darwin, "Test Case 'OtherOneTests.testB' failed (0.01 seconds)"], []] {
            let phases = PackageTests.results([a.id], lines: lines, succeeded: true)
            XCTAssertFalse(SuiteResult(suite: "test", phases: phases).passed)
        }
    }

    func testASkipDoesNotHideTheOutcomeOfAnotherTest() {
        let skip = "Test Case 'OneTests.testA' skipped (0.01 seconds)"
        for outcome in [SuiteResult.Status.failed, .passed] {
            let lines = [skip, "Test Case 'OtherOneTests.testB' \(outcome.rawValue) (0.1 seconds)"]
            let phases = PackageTests.results([b.id, a.id], lines: lines, succeeded: true)
            XCTAssertEqual(phases.map(\.status), [outcome, .skipped])
            XCTAssertEqual(SuiteResult(suite: "test", phases: phases).status, outcome)
        }
    }

    func testEverySelectedTestMustFinishExactlyOnce() {
        let darwin = "Test Case '-[M.OneTests testA]' passed (0 seconds)."
        let portable = "Test Case 'OtherOneTests.testB' passed (0 seconds)"
        let ids = [a.id, b.id]
        XCTAssertTrue(PackageTests.results(ids, lines: [darwin, portable], succeeded: true).allSatisfy { $0.status == .passed })
        for lines in [[darwin], [darwin, darwin], [darwin, portable, portable], [darwin, "Test Case 'OtherOneTests.testB' failed (0.01 seconds)"]] {
            XCTAssertFalse(PackageTests.results(ids, lines: lines, succeeded: true).allSatisfy { $0.status == .passed })
        }
        let event = #"{"payload":{"kind":"testEnded","testID":"M.OneTests/testA/File.swift:8:2"}}"#
        XCTAssertTrue(PackageTests.results([a.id], lines: [], succeeded: true, events: event).allSatisfy { $0.status == .passed })
    }

    /// A SWIFT TEST FAILS BY ITS OWN ISSUE: an XCTest failing in the same process leaves it green, and its own
    /// unexpected issue fails it - one it knew of does not.
    func testASwiftTestFailsByItsOwnIssueAlone() {
        let ids = ["M.OneTests/testA", "M.OtherTests/testB"]
        let ended = #"{"payload":{"kind":"testEnded","testID":"M.OneTests/testA/File.swift:8:2"}}"#
        let failed = ["Test Case '-[M.OtherTests testB]' failed (0.01 seconds)."]
        let phases = PackageTests.results(ids, lines: failed, succeeded: false, events: ended)
        XCTAssertEqual(phases.prefix(2).map(\.status), [.passed, .failed], "another test's failure is not its own")
        XCTAssertFalse(SuiteResult(suite: "mixed", phases: phases).passed)
        let issue = #"{"payload":{"kind":"issueRecorded","testID":"M.OneTests/testA/File.swift:8:2","issue":{"isKnown":false}}}"#
        let own = PackageTests.results([ids[0]], lines: [], succeeded: false, events: issue + "\n" + ended)
        XCTAssertEqual(own.first?.status, .failed, "its own issue fails it")
        let known = issue.replacingOccurrences(of: "false", with: "true")
        XCTAssertEqual(PackageTests.results([ids[0]], lines: [], succeeded: true, events: known + "\n" + ended).map(\.status),
                       [.passed], "an issue it knew of fails nothing")
    }

    /// A PROJECT'S IDS ARE ITS RUNNER'S: two tests a project's selector answers, their IDs spelled as SwiftPM's would
    /// be, are its group, never ambiguous.
    func testAProjectsSelectorTakesItsGroupWhateverItsIDsSpell() throws {
        let entries = [TestEntry(id: "Desk.Open", name: "Open", selectors: ["Smoke"]),
                       TestEntry(id: "Desk.Save", name: "Save", selectors: ["Smoke"])]
        XCTAssertEqual(try PackageTests.select(entries, names: ["Smoke"], ids: nil, swiftPM: false), ["Desk.Open", "Desk.Save"])
    }

    /// Only a completed test can answer a selected ID.
    func testASelectedPackageRequiresACompleteRecord() {
        let id = "M.MissingTests/testGone"
        let lines = ["Test Case '-[M.MissingTests testGone]' passed last week but was not selected today."]
        let result = PackageTests.results([id], lines: lines, succeeded: true)
        XCTAssertFalse(result.allSatisfy { $0.status == .passed }, "the selected package credited a historical line")
    }

    /// Module names disambiguate identical methods. A repeated result cannot cover a different module.
    func testAQualifiedRecordCoversOnlyItsOwnModule() {
        let ids = ["One.Cases/testValue", "Two.Cases/testValue"]
        let one = "Test Case '-[One.Cases testValue]' passed (0.01 seconds)."
        let two = "Test Case 'Two.Cases.testValue' passed (0.01 seconds)"
        XCTAssertTrue(PackageTests.results(ids, lines: [one, two], succeeded: true).allSatisfy { $0.status == .passed })
        for lines in [[one, one], [one, "Test Case 'Cases.testValue' passed (0.01 seconds)"]] {
            XCTAssertTrue(PackageTests.results(ids, lines: lines, succeeded: true).contains { $0.status == .failed })
        }
    }

    private func overloads() throws -> [String] {
        try capture("overloads.txt").split(separator: "\n").map(String.init)
    }

    /// The selected overloads stay with the runner that listed them.
    func testALocatedFunctionReachesSwiftTesting() throws {
        let ids = try overloads()
        let inventory = try PackageInventory(xctest: [], swiftTesting: ids)
        let selected = try PackageTests.select(inventory.entries, names: ["Judgment11OverloadTests"], ids: nil)
        XCTAssertEqual(selected, Array(ids.prefix(2)))
        let groups = inventory.filters(selected)
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups.first?.first, "--disable-xctest", "the location sent both overloads to XCTest")
        for id in ids {
            let filter = try XCTUnwrap(inventory.filters([id]).first?.last)
            XCTAssertNotNil(id.range(of: filter, options: .regularExpression))
            XCTAssertNil((id + "/Extra.swift:1:1").range(of: filter, options: .regularExpression))
        }
        XCTAssertThrowsError(try PackageInventory(xctest: [ids[0]], swiftTesting: ids))
    }

    /// The location distinguishes completions even in reverse order.
    func testALocationDisambiguatesCompletions() throws {
        let ids = Array(try overloads().prefix(2))
        let prefix = "StateUIToolingTests.Judgment11OverloadTests/total(_:)"
        func ended(_ id: String) -> String {
            #"{"kind":"event","payload":{"kind":"testEnded","testID":"\#(id)"}}"#
        }
        let stream = ids.reversed().map(ended).joined(separator: "\n")
        let exact = PackageTests.results(ids, lines: [], succeeded: true, events: stream)
        XCTAssertEqual(exact.map(\.status.rawValue), ["passed", "passed"], "the event IDs match discovery byte for byte")
        let duplicate = [ids[0], ids[0]].map(ended).joined(separator: "\n")
        XCTAssertTrue(PackageTests.results(ids, lines: [], succeeded: true, events: duplicate).contains { $0.status == .failed })
        let extra = stream + "\n" + ended(ids[0])
        XCTAssertEqual(PackageTests.results(ids, lines: [], succeeded: true, events: extra).last?.status, .failed)
        let wrong = ended(prefix + "/Other.swift:1:2")
        XCTAssertEqual(PackageTests.results([ids[0]], lines: [], succeeded: true, events: wrong).first?.status, .failed)
        XCTAssertEqual(PackageTests.results([prefix], lines: [], succeeded: true, events: ended(ids[0])).map(\.status.rawValue), ["passed"])
    }

    /// An exact event wins even when an unlocated entry shares the same spelling.
    func testALocationFallbackNeedsOneUnqualifiedListing() throws {
        let ids = try overloads()
        let base = "StateUIToolingTests.Judgment11OverloadTests/total(_:)"
        let entries = [base, ids[0]]
        func results(_ name: String, _ listed: [String]) -> [SuiteResult.Status] {
            let event = #"{"payload":{"kind":"testEnded","testID":"\#(name)"}}"#
            return PackageTests.results([base], lines: [], succeeded: true, events: event, listed: listed).map(\.status)
        }
        XCTAssertEqual(results(base, entries), [.passed])
        XCTAssertEqual(results(ids[0], entries), [.failed, .failed])
        XCTAssertEqual(results(ids[1], entries), [.failed, .failed])
        XCTAssertEqual(results(base + "/extra", [base]), [.failed, .failed])
        XCTAssertEqual(results(ids[0], [base]), [.passed])
    }

    /// The first overload's failure stays with its location across a reversed completion order.
    func testAnOverloadKeepsItsOwnFailure() throws {
        let ids = try overloads()
        for pair in [Array(ids.prefix(2)), Array(ids.suffix(2))] {
            let events = [
                #"{"payload":{"kind":"issueRecorded","testID":"\#(pair[0])"}}"#,
                #"{"payload":{"kind":"testEnded","testID":"\#(pair[1])"}}"#,
                #"{"payload":{"kind":"testEnded","testID":"\#(pair[0])"}}"#
            ].joined(separator: "\n")
            XCTAssertEqual(PackageTests.results(pair, lines: [], succeeded: true, events: events).map(\.status), [.failed, .passed])
        }
    }
}
