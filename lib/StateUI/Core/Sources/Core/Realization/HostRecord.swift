// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One member judged on a host by hand: on an element, or on a tier for every element wearing it.
/// Design: docs/design/contracts/dictionary.md#marks
@_spi(Host) public struct HostRecord: Hashable, Sendable {
    /// What a record says of its member.
    public enum Judgment: Hashable, Sendable {
        /// Realized in full.
        case complete
        /// Realized in part; what is missing.
        case partial(missing: String)
        /// Not planned for the host's family, which meets the contract there; why.
        case notPlanned(reason: String)
        /// Not realized on this element, though a tier's record reaches it; why.
        case unrealized(reason: String)

        /// Left to the application, which registers its own control for the element with the host.
        case byApplication
    }

    /// The element, or the tier, the member is judged on.
    public let owner: String

    /// The member.
    public let member: String

    /// What the record says of it.
    public let judgment: Judgment

    var supportedValues: Set<Int32>?

    /// Names the cases of a closed vocabulary implemented on one element.
    public static func partial<Owner: Tier, Value: RawRepresentable, Element: ElementContract>(
        _ member: ElementProperty<Owner, Value>, on element: Element.Type, supporting values: [Value], missing: String
    ) -> HostRecord where Value.RawValue == Int32 {
        var record = partial(member, on: element, missing: missing)
        record.supportedValues = Set(values.map(\.rawValue))
        return record
    }

    /// The form of its element the record speaks of - a toggle's switch - as its kind names it; nil for every form.
    /// Design: docs/design/contracts/dictionary.md#a-form-never-having-a-member
    public let form: String?

    /// `member` of `owner`, judged as `judgment` says: a record the register derives from what a runtime realizes.
    init(owner: String, member: String, judgment: Judgment, form: String? = nil) {
        self.owner = owner
        self.member = member
        self.judgment = judgment
        self.form = form
    }

    /// Why the member is never there, or not yet, for a record of a form; nil for any other.
    var reason: String? {
        switch judgment {
        case .notPlanned(let reason), .unrealized(let reason): reason
        default: nil
        }
    }

    /// The record's name: its owner, its form where it speaks of one, and its member - `Toggle(switch).tint`.
    var named: String {
        "\(owner)\(form.map { "(\($0))" } ?? "").\(member)"
    }

    /// `member`, realized in full: on every element wearing its contract, or on `element` alone.
    public static func complete<Member: ContractMember>(_ member: Member, on element: (any Contract.Type)? = nil) -> HostRecord {
        HostRecord(owner: (element ?? Member.Owner.self).name, member: member.name, judgment: .complete)
    }

    /// `member`, realized in part - on every element wearing its contract, or on `element` alone: `missing` says what
    /// is not.
    public static func partial<Member: ContractMember>(
        _ member: Member, on element: (any Contract.Type)? = nil, missing: String
    ) -> HostRecord {
        HostRecord(owner: (element ?? Member.Owner.self).name, member: member.name, judgment: .partial(missing: missing))
    }

    /// `member`, not planned for the host's family - on every element wearing its contract, or on `element` alone:
    /// `reason` says why.
    public static func notPlanned<Member: ContractMember>(
        _ member: Member, on element: (any Contract.Type)? = nil, reason: String
    ) -> HostRecord {
        HostRecord(owner: (element ?? Member.Owner.self).name, member: member.name, judgment: .notPlanned(reason: reason))
    }

    /// `member`, never on the element whose `kind` is `form` - its other forms having it: `reason` says why. The
    /// element realizes it in part, missing what `reason` says.
    public static func notPlanned<Member: ContractMember, Element: ElementContract, Form>(
        _ member: Member, where kind: ElementProperty<Element, Form>, is form: Form, reason: String
    ) -> HostRecord {
        HostRecord(owner: Element.name, member: member.name, judgment: .notPlanned(reason: reason), form: "\(form)")
    }

    /// `member`, not realized yet on the element whose `kind` is `form` - its other forms having it: `why` says why.
    /// The element realizes it in part, missing what `why` says.
    public static func unrealized<Member: ContractMember, Element: ElementContract, Form>(
        _ member: Member, where kind: ElementProperty<Element, Form>, is form: Form, why: String
    ) -> HostRecord {
        HostRecord(owner: Element.name, member: member.name, judgment: .unrealized(reason: why), form: "\(form)")
    }

    /// `member`, not realized on `element` though a tier's record reaches it: `why` says why.
    public static func unrealized<Member: ContractMember>(
        _ member: Member, on element: any ElementContract.Type, why: String
    ) -> HostRecord {
        HostRecord(owner: element.name, member: member.name, judgment: .unrealized(reason: why))
    }
}
