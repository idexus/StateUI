// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) @testable import StateUIConformance
import XCTest

@MainActor
private final class EvidenceDriver: HostDriver {
    let host = "Test"
    let register: HostRegister
    let cannot = [
        "read what the screen reader said": "No reader.",
        "read A": "No reader.", "read Z": "No reader.",
        "start an application": "This driver shows one page.",
    ]
    var steps = 0

    init(alsoRealizing records: [HostRecord] = []) {
        register = HostRegister(records: [.complete(ToggleElementContract.isOn)] + records)
    }

    func step() { steps += 1 }
    func close() {}
    func turn() {}
    func frame() {}
    func start(
        clock: DriverClock?, reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> MountedTree { preconditionFailure("These cases exercise the runner without a window.") }
    func perform(_ act: DriverAction, on element: MountedElement) throws { throw DriverCannot("perform an act") }
    func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? { throw DriverCannot("read a value") }
}

private enum EvidenceFamily: ConformanceFamily {
    static let name = "Evidence"
    @MainActor static var cases: [ConformanceCase] = []
}

private struct SwitchApplication: Application {
    var body: some Scene { WindowGroup { Toggle(true).kind(.switch) } }
}

@MainActor
final class RunnerEvidenceTests: XCTestCase {
    private let value = VerdictSubject(ToggleElementContract.isOn, on: ToggleContract.self)
    private let driver = EvidenceDriver()
    private var failures: [ExpectationFailure] = []

    private func run(
        _ cases: [ConformanceCase], part: Conformance.Part = .whole, on host: EvidenceDriver? = nil
    ) -> [HostVerdict] {
        EvidenceFamily.cases = cases
        defer { EvidenceFamily.cases = [] }
        return Conformance.run(EvidenceFamily.self, part: part, on: host ?? driver,
                               report: { self.failures.append($0) }, log: { _ in })
    }

    /// A wait accepts an effect produced by its last permitted driver step without taking another step.
    func testAWaitCanSucceedOnItsLastStep() {
        let verdicts = run([ConformanceCase("wait", proves: [value]) { harness in
            harness.settle { self.driver.steps == 150 }
        }])
        XCTAssertEqual(driver.steps, 150)
        XCTAssertTrue(failures.isEmpty)
        XCTAssertEqual(verdicts, [value.verdict(.proven)])
    }

    /// A later claim of platform absence preserves the case's earlier failed expectation and its source location.
    func testAbsenceAfterAFailureKeepsTheFailedExpectation() throws {
        let verdicts = run([ConformanceCase("absent", proves: [value]) { harness in
            harness.expect(false, true, file: "Case.swift", line: 71)
            throw harness.absent("The platform has no value.")
        }])
        let first = try XCTUnwrap(failures.first)
        XCTAssertEqual("\(first.file)", "Case.swift")
        XCTAssertEqual(first.line, 71)
        XCTAssertEqual(verdicts, [value.verdict(.failed("true expected, false came"))])
    }

    /// An unreadable value in one case leaves an independent proof of another member intact.
    func testAnUnreadableValueDoesNotLeakIntoTheNextCase() {
        let element = VerdictSubject(ToggleContract.self)
        let verdicts = run([
            ConformanceCase("reads", proves: [value]) { harness in _ = try? harness.announced() },
            ConformanceCase("creates", proves: [element]) { _ in },
        ])
        XCTAssertTrue(failures.isEmpty)
        XCTAssertEqual(Set(verdicts), [element.verdict(.proven),
            value.verdict(.cannot("read what the screen reader said - No reader."))])
    }

    /// A case that catches an unsupported application launch still reports the driver's missing ability.
    func testAnUnsupportedApplicationLaunchCannotProduceAProof() {
        let element = VerdictSubject(ToggleContract.self)
        let verdicts = run([ConformanceCase("launch", proves: [element]) { harness in
            do {
                try harness.start(application: { SwitchApplication() })
                XCTFail("The page-only driver unexpectedly launched the application")
            } catch let error as DriverCannot {
                XCTAssertEqual(error.ability, "start an application")
            }
        }])
        XCTAssertTrue(failures.isEmpty)
        XCTAssertEqual(verdicts, [element.verdict(.cannot("start an application - This driver shows one page."))])
    }

    /// Projecting a case into a tier keeps the other proofs and the original prerequisites as gates on its body.
    func testProjectingACasePreservesBothKindsOfPrerequisite() throws {
        let step = VerdictSubject(StepperContract.step)
        let text = VerdictSubject(TextElementContract.text, on: TextContract.self)
        var bodies = 0
        let original = ConformanceCase("mixed", proves: [step, value], needs: [text]) { _ in bodies += 1 }
        let projected = try XCTUnwrap([original].proving(ToggleElementContract.self).first)
        XCTAssertEqual(projected.proves, [value])
        XCTAssertEqual(Set(projected.needs), [step, text])
        let hasStep = HostRecord.complete(StepperContract.step)
        let hasText = HostRecord.complete(TextElementContract.text, on: TextContract.self)
        let noStep = HostRecord.unrealized(StepperContract.step, on: StepperContract.self, why: "Not yet.")
        let noText = HostRecord.unrealized(TextElementContract.text, on: TextContract.self, why: "Not yet.")
        XCTAssertEqual(run([projected], on: EvidenceDriver(alsoRealizing: [noStep, hasText])),
                       [value.verdict(.waiting(on: step.description))])
        XCTAssertEqual(run([projected], on: EvidenceDriver(alsoRealizing: [hasStep, noText])),
                       [value.verdict(.waiting(on: text.description))])
        XCTAssertEqual(bodies, 0)
        XCTAssertEqual(run([projected], on: EvidenceDriver(alsoRealizing: [hasStep, hasText])), [value.verdict(.proven)])
        XCTAssertEqual(bodies, 1)
        XCTAssertTrue(failures.isEmpty)
    }

    /// A family's parts give the same published verdict and reason for a member as its whole run.
    func testRunningInPartsPreservesThePublishedReason() throws {
        let cases = [
            ConformanceCase("secondRead", proves: [value]) { _ in throw DriverCannot("read Z") },
            ConformanceCase("firstRead", proves: [value]) { _ in throw DriverCannot("read A") },
            ConformanceCase("observes", proves: [value]) { _ in },
        ]
        let whole = run(cases)
        let parts = run(cases, part: .init(1, of: 2)) + run(cases, part: .init(2, of: 2))
        guard case .partly = try XCTUnwrap(whole.first).mark else { return XCTFail("Expected mixed evidence") }
        XCTAssertTrue(failures.isEmpty)
        XCTAssertEqual(HostVerdict.text(parts), HostVerdict.text(whole))
    }
}
