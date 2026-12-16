// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a host realizes of the contracts, member by member: its judgments written by hand, what its runtime says it
/// realizes, the elements it has none of and those its family never has. It decides whether a test of a member runs
/// on the host and what the test's verdict says; the mark itself is the test's.
/// Design: docs/design/contracts/dictionary.md#marks
@_spi(Host) public struct HostRegister: Sendable {
    /// Every judgment: the written ones first, then what the runtime realizes.
    public let records: [HostRecord]

    /// The elements the host realizes none of.
    public let unrealized: Set<NodeType>

    /// The elements the host's family will never have - each meeting the contract there - with why.
    public let notPlanned: [NodeType: String]

    /// The elements the host leaves to the application, which registers its own control for each - a map, where the
    /// platform has none of its own.
    public let byApplication: Set<NodeType>

    /// The elements every host presents with no view of their own - a span is a run of its text's words - which no
    /// tier's record reaches: only a member an element's own records name is realized there.
    public static let viewless: Set<NodeType> = [TextSpanContract.nodeType]

    /// A register of `records`, written before anything a runtime adds; the elements realized none of, never had -
    /// each with why - and left to the application.
    public init(
        records: [HostRecord], unrealized: [any ElementContract.Type] = [],
        notPlanned: [(any ElementContract.Type, reason: String)] = [], byApplication: [any ElementContract.Type] = []
    ) {
        self.init(
            records: records, unrealized: Set(unrealized.map { $0.nodeType }),
            notPlanned: Dictionary(notPlanned.map { ($0.0.nodeType, $0.reason) }) { first, _ in first },
            byApplication: Set(byApplication.map { $0.nodeType }))
    }

    private init(records: [HostRecord], unrealized: Set<NodeType>, notPlanned: [NodeType: String], byApplication: Set<NodeType>) {
        self.records = records
        self.unrealized = unrealized
        self.notPlanned = notPlanned
        self.byApplication = byApplication
        recordsOf = Dictionary(grouping: records) { Pair(owner: $0.owner, member: $0.member) }
    }

    /// The records of each owner's member, in their order: what a question about a member reads.
    private let recordsOf: [Pair: [HostRecord]]

    /// This register with what the host's runtime realizes behind it. What is written comes first: a runtime says
    /// presence alone, where a written record may say what is missing, so a member the written half speaks for -
    /// on its owner, or on a tier the owner wears - is dropped from the runtime's records.
    public func and(_ runtime: [HostRecord]) -> HostRegister {
        let whole = records.filter { $0.form == nil }
        let written = Set(whole.map { "\($0.owner).\($0.member)" })
        let writtenOn = Dictionary(grouping: whole, by: \.member).mapValues { $0.map(\.owner) }
        let realized = runtime.filter { record in
            !written.contains("\(record.owner).\(record.member)")
                && !(writtenOn[record.member]?.contains { Self.wears(record.owner, $0) } ?? false)
        }
        return HostRegister(
            records: records + realized, unrealized: unrealized, notPlanned: notPlanned, byApplication: byApplication)
    }

    /// This register with a host's declaration of what its runtime realizes behind it.
    public func and(_ declaration: HostDeclaration) -> HostRegister {
        and(Self.records(of: declaration))
    }

    /// What the host's records say of `member` on `element` made in `form`: that form's own record where one says it
    /// never has the member, or not yet;
    /// else the element's own record, else the record of a tier it wears - the nearest first, the tier the member
    /// comes from last - in part where another form never has it; nil where the host does not realize it.
    /// Design: docs/design/contracts/dictionary.md#a-form-never-having-a-member
    public func judgment(
        of member: String, on element: String, from tier: String?, form: String? = nil
    ) -> HostRecord.Judgment? {
        let own = recordsOf[Pair(owner: element, member: member)] ?? []
        if let form, let formed = own.first(where: { $0.form == form }) {
            return formed.judgment
        }
        let lacking = own.filter { $0.form != nil }
        let whole = recorded(member, on: element, from: tier)
        // Two forms missing it alike say so once.
        let reasons = lacking.compactMap(\.reason).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        guard !reasons.isEmpty else { return whole }
        switch whole {
        case .complete?: return .partial(missing: reasons.joined(separator: " "))
        case .partial(let missing)?: return .partial(missing: ([missing] + reasons).joined(separator: " "))
        default: return whole
        }
    }

    /// What the records written for every form say of `member` on `element`: the element's own record, else the
    /// record of a tier it wears - the nearest first, the tier the member comes from last; nil where the host does
    /// not realize it.
    private func recorded(_ member: String, on element: String, from tier: String?) -> HostRecord.Judgment? {
        switch judgment(ofElement: element) {
        case nil: return nil
        case .notPlanned(let reason)?: return .notPlanned(reason: reason)
        case .byApplication?: return .byApplication
        default: break
        }

        return record(member, on: element, from: tier)?.judgment
    }

    private func record(_ member: String, on element: String, from tier: String?) -> HostRecord? {
        let worn = (Self.wornBy[element] ?? []).map { $0.name }
        let owners = [element] + (Self.viewless.contains { $0.name == element } ? [] : worn + [tier].compactMap { $0 })
        for owner in owners {
            if let record = recordsOf[Pair(owner: owner, member: member)]?.first(where: { $0.form == nil }) {
                return record
            }
        }
        return nil
    }

    func honors(_ value: Int32, of member: String, on element: String, from tier: String) -> Bool {
        switch judgment(of: member, on: element, from: tier) {
        case .complete?: return true
        case .partial?:
            return record(member, on: element, from: tier)?.supportedValues?.contains(value) ?? false
        default: return false
        }
    }

    /// The contract that declares `member` among what the library's element `element` wears, itself first - what a
    /// record of the register, written in words, is about.
    func declaring(_ member: String, on element: String) -> String? {
        Self.wornBy[element]?.first { Self.declares(member, in: $0) }?.name
    }

    /// What the host says of `element` itself: never, with why, where its family never has it; the application's
    /// where the application registers its own; made where it realizes it; nil where it realizes none of it.
    public func judgment(ofElement element: String) -> HostRecord.Judgment? {
        if let never = notPlanned.first(where: { $0.key.name == element }) { return .notPlanned(reason: never.value) }
        if byApplication.contains(where: { $0.name == element }) { return .byApplication }
        return unrealized.contains { $0.name == element } ? nil : .complete
    }

    /// Whether the host realizes `member` on `element` - made in `form`, where one is named - in full or in part, so a
    /// test of it runs there.
    public func realizes(_ member: String, on element: String, from tier: String?, form: String? = nil) -> Bool {
        switch judgment(of: member, on: element, from: tier, form: form) {
        case .complete?, .partial?: true
        case .notPlanned?, .unrealized?, .byApplication?, nil: false
        }
    }

    /// What is wrong with the records a host wrote: one naming a member its owner does not wear, one written twice, a
    /// partial one saying nothing is missing, a never or an unrealized one saying no reason - and an element called
    /// both unrealized and never, both never and the application's, or both unrealized and the application's. Empty
    /// where nothing is.
    public var problems: [String] {
        var problems: [String] = []
        var seen: Set<String> = []
        for record in records {
            let named = record.named
            if !seen.insert(named).inserted { problems.append("\(named) is recorded twice") }
            if !Self.declares(record.member, owner: record.owner) {
                problems.append("\(named) names what no contract of \(record.owner) declares")
            }
            switch record.judgment {
            case .partial(let missing) where missing.isEmpty: problems.append("\(named) is partial and says nothing is missing")
            case .notPlanned(let reason) where reason.isEmpty: problems.append("\(named) is never and says no reason")
            case .unrealized(let why) where why.isEmpty: problems.append("\(named) is unrealized and says no reason")
            default: break
            }
        }
        for (element, reason) in notPlanned.sorted(by: { $0.key.name < $1.key.name }) {
            if reason.isEmpty { problems.append("\(element.name) is never and says no reason") }
            if unrealized.contains(element) { problems.append("\(element.name) is both unrealized and never") }
            if byApplication.contains(element) { problems.append("\(element.name) is both the application's and never") }
        }
        for element in byApplication.sorted(by: { $0.name < $1.name }) where unrealized.contains(element) {
            problems.append("\(element.name) is both unrealized and the application's")
        }
        return problems
    }

    /// Whether the contract named `owner` - an element's or a tier's, or one it wears - declares `member`.
    static func declares(_ member: String, owner: String) -> Bool {
        let contracts = LibraryContracts.tiers + LibraryContracts.elements.map { $0 as any Contract.Type }
        guard let contract = contracts.first(where: { $0.name == owner }) else { return false }
        return contract.worn.contains { Self.declares(member, in: $0) }
    }

    /// Whether `contract` itself declares a member named `member`.
    static func declares(_ member: String, in contract: any Contract.Type) -> Bool {
        memberNames[ObjectIdentifier(contract)]?.contains(member) ?? contract.members.contains { $0.name == member }
    }

    /// The records a declaration makes. A tier's record marks every element wearing the tier, so a member is
    /// recorded on its tier only where the host realizes it on every element it registers wearing that tier;
    /// realized on some of them, it is a record of each of those. The shared members and the acts belong to a
    /// contract, and are taken from it.
    public static func records(of declaration: HostDeclaration) -> [HostRecord] {
        let realization = declaration.realization
        var realizedOn: [Pair: Set<String>] = [:]
        for member in realization.members {
            realizedOn[Pair(owner: member.owner.name, member: member.name), default: []]
                .insert(member.element.name)
        }

        var wearers: [String: Set<String>] = [:]
        for element in realization.elements {
            for worn in Self.wornNames[element.name] ?? [] { wearers[worn, default: []].insert(element.name) }
        }

        var pairs: Set<Pair> = []
        for (pair, elements) in realizedOn {
            if elements.isSuperset(of: wearers[pair.owner] ?? []) {
                pairs.insert(pair)
            } else {
                for element in elements { pairs.insert(Pair(owner: element, member: pair.member)) }
            }
        }
        for tier in declaration.tierMembers {
            pairs.insert(Pair(owner: tier.owner, member: tier.member))
        }

        return pairs
            .sorted { ($0.owner, $0.member) < ($1.owner, $1.member) }
            .map { HostRecord(owner: $0.owner, member: $0.member, judgment: .complete) }
    }

    /// The records of what a runtime realizes of the elements backends register - `contracts` - each on the element
    /// itself: every member their registrations take or raise, and every act of their contracts among `performed`.
    public static func records(
        ofBackends contracts: [any ElementContract.Type], in realization: HostRealization, performed: Set<ActKey>
    ) -> [HostRecord] {
        let elements = Set(contracts.map { $0.nodeType })
        let realized = realization.members.filter { elements.contains($0.element) }
            .map { HostRecord(owner: $0.element.name, member: $0.name, judgment: .complete) }
        let performed = Set(performed.map(\.key))
        let acts = contracts.flatMap { contract in
            contract.members.filter { member in
                (member as? any KeyedMember).map { performed.contains($0.memberKey) } ?? false
            }.map { HostRecord.complete($0, on: contract) }
        }
        return (realized + acts).sorted { ($0.owner, $0.member) < ($1.owner, $1.member) }
    }

    /// Whether `element` wears `tier`, a contract other than its own.
    public static func wears(_ element: String, _ tier: String) -> Bool {
        element != tier && wornNames[element]?.contains(tier) == true
    }

    /// The contracts each element of the library wears, itself first, by its name - worked out once, as a contract
    /// works out what it wears at each asking.
    private static let wornBy: [String: [any Contract.Type]] = Dictionary(
        LibraryContracts.elements.map { ($0.nodeType.name, $0.worn) }) { first, _ in first }

    /// The names of the contracts each element of the library wears, itself included.
    private static let wornNames: [String: Set<String>] = wornBy.mapValues { worn in Set(worn.map { $0.name }) }

    /// The names of the members each contract of the library declares, worked out once.
    private static let memberNames: [ObjectIdentifier: Set<String>] = Dictionary(
        LibraryContracts.all.map { (ObjectIdentifier($0), Set($0.members.map { $0.name })) }) { first, _ in first }

    /// One owner and one member: a record, before it is one.
    private struct Pair: Hashable {
        let owner: String
        let member: String
    }
}
