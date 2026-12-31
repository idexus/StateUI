// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a case covers: one member of the contract on the element it covers it on, or the element itself - which
/// the host makes.
public struct VerdictSubject: Hashable, Sendable, CustomStringConvertible {
    /// The member's name; nil for the element itself.
    public let member: String?

    /// The element.
    public let element: String

    /// The tier declaring the member; nil for the element's own member, and for the element itself.
    public let tier: String?

    /// The form of the element the case stood it in - a toggle's `switch` - nil for its every form. It decides only
    /// what the register says of it; the verdict is the element's.
    public let form: String?

    /// The element itself: the host makes it.
    public init<Element: ElementContract>(_ element: Element.Type) {
        self.init(member: nil, element: Element.nodeType.name, tier: nil)
    }

    /// An element's own property.
    public init<Owner: ElementContract, Value>(_ property: ElementProperty<Owner, Value>) {
        self.init(member: property.name, element: Owner.nodeType.name, tier: nil)
    }

    /// A tier's property, on an element wearing the tier.
    public init<Tier: Contract, Value, Element: ElementContract>(
        _ property: ElementProperty<Tier, Value>, on element: Element.Type
    ) {
        self.init(member: property.name, element: Element.nodeType.name, tier: Tier.name)
    }

    /// A property on the element named `element` - a tier's, as a tier's case made for each element names it, or
    /// the element's own where its contract declares it.
    public init<Owner: Contract, Value>(
        _ property: ElementProperty<Owner, Value>, on element: String
    ) {
        self.init(member: property.name, specimen: element, tier: Owner.name)
    }

    /// An element's own program.
    public init<Owner: ElementContract, Definition>(_ program: ElementProgram<Owner, Definition>) {
        self.init(member: program.name, element: Owner.nodeType.name, tier: nil)
    }

    /// A tier's program, on an element wearing the tier.
    public init<Tier: Contract, Definition, Element: ElementContract>(
        _ program: ElementProgram<Tier, Definition>, on element: Element.Type
    ) {
        self.init(member: program.name, element: Element.nodeType.name, tier: Tier.name)
    }

    /// A program on the element named `element` - a tier's, as a tier's case made for each element names it.
    public init<Owner: Contract, Definition>(_ program: ElementProgram<Owner, Definition>, on element: String) {
        self.init(member: program.name, specimen: element, tier: Owner.name)
    }

    /// An element's own event.
    public init<Owner: ElementContract, Payload>(_ event: ElementEvent<Owner, Payload>) {
        self.init(member: event.name, element: Owner.nodeType.name, tier: nil)
    }

    /// A tier's event, on an element wearing the tier.
    public init<Tier: Contract, Payload, Element: ElementContract>(
        _ event: ElementEvent<Tier, Payload>, on element: Element.Type
    ) {
        self.init(member: event.name, element: Element.nodeType.name, tier: Tier.name)
    }

    /// An event on the element named `element` - a tier's, as a tier's case made for each element names it, or the
    /// element's own where its contract declares it.
    public init<Owner: Contract, Payload>(_ event: ElementEvent<Owner, Payload>, on element: String) {
        self.init(member: event.name, specimen: element, tier: Owner.name)
    }

    /// An element's own act.
    public init<Owner: ElementContract, Arguments, Answer>(_ act: ElementAct<Owner, Arguments, Answer>) {
        self.init(member: act.name, element: Owner.nodeType.name, tier: nil)
    }

    /// An act on the element named `element` - a tier's, as a tier's case made for each element names it, or the
    /// element's own where its contract declares it.
    public init<Owner: Contract, Arguments, Answer>(_ act: ElementAct<Owner, Arguments, Answer>, on element: String) {
        self.init(member: act.name, specimen: element, tier: Owner.name)
    }

    init(member: String?, element: String, tier: String?, form: String? = nil) {
        self.member = member
        self.element = element
        self.tier = tier
        self.form = form
    }

    /// `member` of `owner` on the element a specimen's name names, in the form it names: `Toggle(switch)`.
    private init(member: String, specimen: String, tier owner: String) {
        let element = Specimens.element(of: specimen)
        self.init(member: member, element: element, tier: owner == element ? nil : owner, form: Specimens.form(of: specimen))
    }

    /// "Text.text", or "Text" for the element itself.
    public var description: String {
        member.map { "\(element).\($0)" } ?? element
    }

    /// What `register` says of it: nil where the host does not realize it.
    func judgment(in register: HostRegister) -> HostRecord.Judgment? {
        guard let member else { return register.judgment(ofElement: element) }
        return register.judgment(of: member, on: element, from: tier, form: form)
    }

    /// The verdict `mark` of it.
    func verdict(_ mark: HostVerdict.Mark) -> HostVerdict {
        HostVerdict(element: element, member: member, mark: mark)
    }
}
