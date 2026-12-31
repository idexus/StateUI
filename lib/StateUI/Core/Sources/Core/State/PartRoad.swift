// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The road from a state to one part of it: how the part is read out of the state's storage and how a value for it
// is sent back in. A road holds no state, so the state's own storage may keep it.
// Design: docs/design/core/state.md#parts-of-a-state

import Observation

/// Who says that a part changed.
enum PartSpeaker {
    /// The owner: every value its record takes is compared with what the part held.
    case owner

    /// An observable object on the road, which says a property of its own is about to change - and the owner,
    /// where it comes to hold another object.
    case object

    /// Nobody: past an object that says nothing, or under a conversion's result.
    case nothing
}

/// What a value sent along a road reaches its owner as.
enum PartPut: Equatable {
    /// An edit through a binding, admitted by the owner at the end of the road.
    case written(WriteOrigin)

    /// A value the part's own source took - a control's report, a movement's destination - admitted already.
    case taken

    /// Laid silently, for a way back to be asked against.
    case staged
}

/// The road from a state to one part of it - a property, an element, however deep. Each step reads its part out of
/// the step before it and puts a value back through it; the first step is the state's storage itself.
@MainActor
class PartRoad<Value> {
    /// Which part the road reaches, as written - what a post waits under; nil for the state itself.
    nonisolated let path: PartPath?

    /// Which part it reaches, however written - what its source is found by.
    let identity: PartIdentity

    /// Who says that the part changed.
    let speaker: PartSpeaker

    /// The state itself.
    init(speaker: PartSpeaker) {
        path = nil
        identity = PartIdentity()
        self.speaker = speaker
    }

    /// The part `step` reaches from `whole`.
    init<Whole>(_ step: any Hashable & Sendable, from whole: PartRoad<Whole>, speaker: PartSpeaker) {
        path = .step(step, from: whole.path)
        identity = whole.identity.stepping(AnyHashable(step))
        self.speaker = speaker
    }

    /// The part as `owner` holds it, read without recording; nil where a collection no longer has the element.
    func get(_ owner: any AnyStateStorage) -> Value? {
        preconditionFailure("a road says how its part is read")
    }

    /// Sends `value` into `owner` and answers whether it landed.
    func put(_ value: Value, into owner: any AnyStateStorage, as way: PartPut) -> Bool {
        preconditionFailure("a road says how its part is written")
    }

    /// Why `owner` refuses the record with the part at `value`, or nil.
    func refusal(of value: Value, in owner: any AnyStateStorage) -> String? {
        preconditionFailure("a road says who is asked")
    }

    /// What a read answers once the collection no longer has the element: the part as it stood last.
    /// Design: docs/design/core/state.md#an-element-gone
    func gone() -> Value {
        preconditionFailure("a state always has itself")
    }

    /// Every object the road passes in `owner`, from the state on: the last is the model a part past it belongs
    /// to, and the ones before it are what an observation of the part hears too.
    func passed(in owner: any AnyStateStorage) -> [AnyObject] {
        []
    }

    /// Which field the road reaches in `owner`, whoever lends it: the state itself here.
    func field(in owner: any AnyStateStorage) -> FieldIdentity {
        FieldIdentity(holder: ObjectIdentifier(owner), way: [])
    }

    /// Why a value for an element its collection no longer has is refused.
    /// Design: docs/design/core/state.md#an-element-gone
    static var lost: String {
        "A value for a part of a state of an element its collection no longer has - the list shrank under it - "
            + "was refused. Hand the element's identity rather than its index."
    }
}

/// One field, whoever lends it: what holds it - the last object its road passes, else its state - and the way
/// to it from there. Two bindings of one model's property are one field, though two states lend them.
struct FieldIdentity: Equatable {
    let holder: ObjectIdentifier
    var way: [AnyHashable]

    /// The field `step` reaches from this one: properties one after another are one key path, however written.
    func stepping(_ step: AnyHashable) -> FieldIdentity {
        if let property = step.base as? AnyKeyPath, let before = way.last?.base as? AnyKeyPath,
           let joined = before.appending(path: property) {
            return FieldIdentity(holder: holder, way: way.dropLast() + [AnyHashable(joined)])
        }
        return FieldIdentity(holder: holder, way: way + [step])
    }
}

/// Where every road starts: the state itself, as its storage holds it.
final class WholeRoad<Value>: PartRoad<Value> {
    override init(speaker: PartSpeaker) {
        super.init(speaker: speaker)
    }

    override func get(_ owner: any AnyStateStorage) -> Value? {
        (owner as! State<Value>.Storage).value
    }

    override func put(_ value: Value, into owner: any AnyStateStorage, as way: PartPut) -> Bool {
        (owner as! State<Value>.Storage).take(value, as: way)
    }

    override func refusal(of value: Value, in owner: any AnyStateStorage) -> String? {
        (owner as! State<Value>.Storage).refuses?(value)
    }
}

/// A property of a value: the whole is read, the property written, and the whole put back.
final class PropertyRoad<Whole, Value>: PartRoad<Value> {
    private let whole: PartRoad<Whole>
    private let keyPath: WritableKeyPath<Whole, Value>

    init(_ keyPath: WritableKeyPath<Whole, Value> & Sendable, of whole: PartRoad<Whole>) {
        self.whole = whole
        self.keyPath = keyPath
        super.init(keyPath, from: whole, speaker: whole.speaker)
    }

    override func get(_ owner: any AnyStateStorage) -> Value? {
        whole.get(owner)?[keyPath: keyPath]
    }

    override func passed(in owner: any AnyStateStorage) -> [AnyObject] {
        whole.passed(in: owner)
    }

    override func field(in owner: any AnyStateStorage) -> FieldIdentity {
        whole.field(in: owner).stepping(AnyHashable(keyPath))
    }

    override func put(_ value: Value, into owner: any AnyStateStorage, as way: PartPut) -> Bool {
        guard var record = whole.get(owner) else { return false }

        record[keyPath: keyPath] = value
        return whole.put(record, into: owner, as: way)
    }

    override func refusal(of value: Value, in owner: any AnyStateStorage) -> String? {
        guard var record = whole.get(owner) else { return Self.lost }

        record[keyPath: keyPath] = value
        return whole.refusal(of: record, in: owner)
    }

    override func gone() -> Value {
        whole.gone()[keyPath: keyPath]
    }
}

/// A property of an object: written straight into the object both sides hold, nothing put back. An observable
/// object says when the property changes; past any other nothing is said, and no road follows.
final class ObjectRoad<Whole, Value>: PartRoad<Value> {
    private let whole: PartRoad<Whole>
    private let keyPath: ReferenceWritableKeyPath<Whole, Value>

    /// - Parameter step: the key path as it was handed, which crosses threads.
    init(
        _ keyPath: ReferenceWritableKeyPath<Whole, Value>, written step: any Hashable & Sendable,
        of whole: PartRoad<Whole>
    ) {
        self.whole = whole
        self.keyPath = keyPath
        // The object is heard where what holds it is: under nothing that follows, nothing is.
        let observed = Whole.self is any Observable.Type && whole.speaker != .nothing
        super.init(step, from: whole, speaker: observed ? .object : .nothing)
    }

    override func get(_ owner: any AnyStateStorage) -> Value? {
        whole.get(owner)?[keyPath: keyPath]
    }

    override func passed(in owner: any AnyStateStorage) -> [AnyObject] {
        whole.passed(in: owner) + (whole.get(owner).map { [$0 as AnyObject] } ?? [])
    }

    override func field(in owner: any AnyStateStorage) -> FieldIdentity {
        guard let object = whole.get(owner) else { return whole.field(in: owner).stepping(AnyHashable(keyPath)) }

        return FieldIdentity(holder: ObjectIdentifier(object as AnyObject), way: [AnyHashable(keyPath)])
    }

    override func put(_ value: Value, into owner: any AnyStateStorage, as way: PartPut) -> Bool {
        // An object is nobody's draft: a way back asks nothing of it.
        guard way != .staged, let record = whole.get(owner) else { return false }

        record[keyPath: keyPath] = value
        return true
    }

    override func refusal(of value: Value, in owner: any AnyStateStorage) -> String? {
        whole.get(owner) == nil ? Self.lost : nil
    }

    override func gone() -> Value {
        whole.gone()[keyPath: keyPath]
    }
}

/// An element of a collection, by its index: the whole is read, the element written, and the whole put back - while
/// the collection has the element.
final class ElementRoad<Whole: MutableCollection>: PartRoad<Whole.Element> where Whole.Index: Hashable & Sendable {
    private let whole: PartRoad<Whole>
    private let index: Whole.Index
    private let last: LastElement<Whole.Element>

    /// - Parameter standing: the element as the collection holds it now, or nil where it has none there.
    init(_ index: Whole.Index, of whole: PartRoad<Whole>, standing: Whole.Element?) {
        self.whole = whole
        self.index = index
        last = LastElement(standing)
        super.init(index, from: whole, speaker: whole.speaker)
    }

    override func passed(in owner: any AnyStateStorage) -> [AnyObject] {
        whole.passed(in: owner)
    }

    override func field(in owner: any AnyStateStorage) -> FieldIdentity {
        whole.field(in: owner).stepping(AnyHashable(index))
    }

    override func get(_ owner: any AnyStateStorage) -> Whole.Element? {
        guard let all = whole.get(owner), all.indices.contains(index) else { return nil }

        last.element = all[index]
        return all[index]
    }

    override func put(_ value: Whole.Element, into owner: any AnyStateStorage, as way: PartPut) -> Bool {
        guard var all = whole.get(owner), all.indices.contains(index) else { return false }

        all[index] = value
        return whole.put(all, into: owner, as: way)
    }

    override func refusal(of value: Whole.Element, in owner: any AnyStateStorage) -> String? {
        guard var all = whole.get(owner), all.indices.contains(index) else { return Self.lost }

        all[index] = value
        return whole.refusal(of: all, in: owner)
    }

    override func gone() -> Whole.Element {
        last.answered()
    }
}

/// The element a road reached last, which answers a read once the collection no longer has it.
@MainActor
final class LastElement<Element> {
    var element: Element?

    init(_ element: Element?) {
        self.element = element
    }

    /// The element as it stood last, said once; a road that never reached its element has none to answer.
    func answered() -> Element {
        guard let element else {
            preconditionFailure("A read through a part of a state of an element its collection does not have. "
                + "Hand the element's identity rather than its index.")
        }
        complain("A read through a part of a state of an element its collection no longer has - the list shrank "
            + "under it - answered the element as it stood last. Hand the element's identity rather than its index.",
            code: .elementGone)
        return element
    }
}
