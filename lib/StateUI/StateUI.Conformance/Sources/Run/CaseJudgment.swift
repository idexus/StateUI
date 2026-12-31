// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Whether a case runs on a host - every member it covers realized there - and what the host's register says of
/// each member the case does not run for.
@_spi(Host) public struct CaseJudgment: Equatable, Sendable {
    /// The members the host's family never has, with why: the case does not run, and each is marked –.
    public let notPlanned: [VerdictSubject: String]

    /// The members the host does not realize yet: the case does not run, and each stays empty.
    public let notRealized: [VerdictSubject]

    /// The members the host leaves to the application's own registration: the case does not run, and each is marked 🧩.
    public let byApplication: [VerdictSubject]

    /// What the register says of each member the case covers, where the host realizes it.
    public let realized: [VerdictSubject: HostRecord.Judgment]

    /// Whether the case runs: every member it proves realized, in full or in part, and everything it needs.
    public var runs: Bool {
        notPlanned.isEmpty && notRealized.isEmpty && byApplication.isEmpty && gaps.isEmpty && neverNeeded.isEmpty
    }

    /// The outcome of a case proving `proves` with the help of `needs` on a host with `register`: what it proves is
    /// judged, what it needs only stops it where the host lacks it.
    public init(proving proves: [VerdictSubject], needing needs: [VerdictSubject] = [], on register: HostRegister) {
        var notPlanned: [VerdictSubject: String] = [:]
        var notRealized: [VerdictSubject] = []
        var byApplication: [VerdictSubject] = []
        var realized: [VerdictSubject: HostRecord.Judgment] = [:]
        var gaps: [VerdictSubject] = []
        var neverNeeded: [VerdictSubject] = []
        for subject in proves {
            switch subject.judgment(in: register) {
            case .notPlanned(let reason)?: notPlanned[subject] = reason
            case .byApplication?: byApplication.append(subject)
            case .unrealized?, nil: notRealized.append(subject)
            case let judgment?: realized[subject] = judgment
            }
        }
        for need in needs where !proves.contains(need) {
            switch need.judgment(in: register) {
            case .notPlanned?, .byApplication?: neverNeeded.append(need)
            case .unrealized?, nil: gaps.append(need)
            default: break
            }
        }
        self.notPlanned = notPlanned
        self.notRealized = notRealized
        self.byApplication = byApplication
        self.realized = realized
        self.gaps = gaps
        self.neverNeeded = neverNeeded
        unsaid = (notRealized + gaps).filter { subject in
            subject.judgment(in: register) == nil && !register.unrealized.contains { $0.name == subject.element }
        }
    }

    /// The members stopping the case of which the register says nothing at all: neither the host nor a word written
    /// of it knows them.
    let unsaid: [VerdictSubject]

    /// What the case needs and the host does not realize yet.
    public let gaps: [VerdictSubject]

    /// What the case needs and the host never has, or leaves to the application: the case does not apply there.
    let neverNeeded: [VerdictSubject]

    /// – for each member never had, 🧩 for each left to the application.
    private var never: [HostVerdict] {
        notPlanned.map { $0.key.verdict(.notPlanned(reason: $0.value)) }
            + byApplication.map { $0.verdict(.byApplication) }
    }

    /// What the register alone says, whether or not the case runs: – for each member never had, 🧩 for each left to
    /// the application, empty for each not realized; each member realized does not apply where one of those stops
    /// the case for good, and waits on the first gap where only a gap stops it.
    public var facts: [HostVerdict] {
        let missing = notRealized.map { $0.verdict(.notRealized) }
        let subject = realized.keys.sorted { $0.description < $1.description }
        if let never = notPlanned.keys.map(\.description).sorted().first ?? byApplication.first?.description
            ?? neverNeeded.first?.description {
            // Stopped for good: each member realized says why, giving way to any case that judges it.
            let why = Self.stopped + "\(never) too, which this host never has"
            return self.never + missing + subject.map { $0.verdict(.inapplicable(why)) }
        }
        guard let gap = notRealized.first ?? gaps.first else { return missing }
        return missing + subject.map { $0.verdict(.waiting(on: gap.description)) }
    }

    /// How a verdict opens that says a case is stopped for good: the register's word, never a run's.
    static let stopped = "its case covers "

    /// What a passing case proved: ☑️ with what is missing each member realized in part, whichever way the case
    /// reached it; ✓ each realized in full it reached only through the host's own entry or record, `byHost`; ✅ the rest.
    func proofs(byHost: [CaseHarness.ByHost] = []) -> [HostVerdict] {
        realized.map { subject, judgment in
            if case .partial(let missing) = judgment { return subject.verdict(.partial(missing: missing)) }
            if let own = byHost.first(where: { $0.bears(on: subject) }) { return subject.verdict(.byHost(own.why)) }
            return subject.verdict(.proven)
        }
    }

    /// Why the case does not run, as a line of the run says it; nil where it runs.
    public var reason: String? {
        if let (subject, reason) = notPlanned.min(by: { $0.key.description < $1.key.description }) {
            return "not planned - \(subject): \(reason)"
        }
        if let subject = byApplication.first { return "the application's - \(subject) is the application's to register" }
        if let subject = neverNeeded.first { return "does not apply - it needs \(subject), which this host never has" }
        if let subject = notRealized.first ?? gaps.first { return "a gap - \(subject) is not realized" }
        return nil
    }
}
