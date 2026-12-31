// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension Conformance {
    /// What the verdict files of `host` say otherwise than its `register`, or its driver, does today, a line each. A gap
    /// filled or opened, a member now realized in part or never had, one the driver now reads the host's own way - `byHost`
    /// says why, by the ability - moves a mark with no change to its family's cases, so at the same revision: the file
    /// then says what no run would. A file at another revision than `revisions` gives is
    /// left out, as the dictionary shows its marks stale.
    ///
    /// `file` reads a verdict file by its name - `Button`, or `View-3` for a family run in parts - nil where there is
    /// none.
    /// Design: docs/design/contracts/dictionary.md#a-mark-the-register-moves
    public static func outdated(
        on host: String, by register: HostRegister, byHost: (String) -> String?, revisions: String,
        reading file: (String) -> String?
    ) -> [String] {
        Families.all.flatMap { family -> [String] in
            var texts: [(name: String, text: String)] = file(family.name).map { [(family.name, $0)] } ?? []
            while texts.count != 1 || texts[0].name != family.name,
                  let part = file("\(family.name)-\(texts.count + 1)") {
                texts.append(("\(family.name)-\(texts.count + 1)", part))
            }
            guard !texts.isEmpty else { return ["\(family.name): no verdict is recorded"] }

            return texts.enumerated().flatMap { index, each -> [String] in
                guard !HostVerdict.isStale(each.text, family: family.name, on: host, in: revisions) else { return [] }
                guard let recorded = HostVerdict.read(each.text) else { return ["\(each.name): a line says no verdict"] }

                return (outdated(recorded, of: family, part: Part(index + 1, of: texts.count), by: register)
                    + outdated(recorded, of: family, byHost: byHost)).map { "\(each.name): \($0)" }
            }
        }
    }

    /// What of `recorded`, the verdicts of `part` of `family`, the register says otherwise: each member no case runs
    /// for is the register's word whole, and one a case runs for says nothing only a register says.
    static func outdated(
        _ recorded: [HostVerdict], of family: any ConformanceFamily.Type, part: Part = .whole, by register: HostRegister
    ) -> [String] {
        var said: [HostVerdict] = []
        var run: Set<String> = []
        var absences: Set<String> = []
        for (index, each) in family.cases.enumerated() where part.holds(index) {
            let judgment = CaseJudgment(proving: each.proves, needing: each.needs, on: register)
            said += judgment.facts
            guard judgment.runs else { continue }
            said += judgment.proofs()
            run.formUnion(each.proves.map(\.description))
            if each.mayProveAbsence { absences.formUnion(each.proves.map(\.description)) }
        }
        let today = Dictionary(HostVerdict.merged(said).map { ($0.subject, $0) }) { first, _ in first }
        let kept = Dictionary(recorded.map { ($0.subject, $0) }) { first, _ in first }

        return Set(today.keys).union(kept.keys).sorted().compactMap { subject in
            guard let now = today[subject] else { return "\(kept[subject]!) - and no case of the family covers it" }
            guard let mark = kept[subject] else { return "\(now) - and nothing is recorded" }
            guard mark != now, !(run.contains(subject) && mark.isARunsWord(beside: now, mayBeAbsent: absences.contains(subject)))
            else { return nil }
            return "\(mark) - and the register says \(now)"
        }
    }

    /// What of `recorded` the driver says otherwise: a member proved whole by the one case that reads it back, where the driver
    /// reads it the host's own way - another case may prove it by the toolkit - and one proved that way for a reason the
    /// driver gives no more.
    static func outdated(
        _ recorded: [HostVerdict], of family: any ConformanceFamily.Type, byHost: (String) -> String?
    ) -> [String] {
        // The cases by what each proves, made once: a family's are made anew each time they are asked for.
        var proving: [String: [ConformanceCase]] = [:]
        for each in family.cases {
            for subject in Set(each.proves.map(\.description)) { proving[subject, default: []].append(each) }
        }
        return recorded.compactMap { verdict -> String? in
            switch verdict.mark {
            case .proven:
                let named = verdict.subject.split(separator: ".", maxSplits: 1)
                guard named.count == 2, let cases = proving[verdict.subject], cases.count == 1,
                      cases[0].name.hasSuffix(ConformanceCase.readsBack), let why = byHost("read \(named[1]) of \(named[0])")
                else { return nil }
                return "\(verdict) - and the driver says \(why)"
            case .byHost(let said):
                guard let colon = said.firstIndex(of: ":") else { return nil }
                let ability = String(said[..<colon])
                guard byHost(ability).map({ "\(ability): \($0)" }) != said else { return nil }
                return "\(verdict) - and the driver says no such thing"
            default:
                return nil
            }
        }
    }
}

private extension HostVerdict {
    /// Whether only a run says this of a member it ran a case for, which the register gives `now` - it failed, could
    /// not, reached it whole through the host's own, or proved it absent where a case may - so no register can say it
    /// is out of date. What waits on a member, or stands beside one never had, is the register's.
    func isARunsWord(beside now: HostVerdict, mayBeAbsent: Bool) -> Bool {
        switch mark {
        case .failed, .cannot: true
        case .partly(let why): !why.hasPrefix("waits on ")
        case .inapplicable(let why): !why.hasPrefix(CaseJudgment.stopped)
        case .byHost: now.mark == .proven
        case .notPlanned: mayBeAbsent
        case .proven, .partial, .notRealized, .waiting, .byApplication: false
        }
    }
}
