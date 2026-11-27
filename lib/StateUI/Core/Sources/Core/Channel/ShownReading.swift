// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A reading of what a view shows of one of its properties: told by the host as the value it shows changes, taken
// once the frame showing it is shown, at the rate its author chose.
// Design: docs/design/core/channels.md#a-reading-of-what-a-view-shows

/// What a frame shown may have a reading to take of: one view's reading of a property.
@MainActor
protocol AnyShownReading: AnyObject {
    /// Takes, or books, the readings of what this holds, on the frame shown at `now`.
    func sampleTaken(at now: Double)
}

/// One reading asked for with `.samples(key…)`, as the node being built says it.
struct ShownReadingDeclaration {
    /// The property read.
    let property: PropertyKey

    /// How often it is delivered, at most.
    let cadence: Cadence

    /// The state it is read into, where it is read into one.
    var into: ShownReadingTarget? = nil

    /// The number of the rectangle the property holds that is read, where the key reads one.
    var part: RectPart? = nil

    /// What one delivery does with the value as the host shows it.
    let deliver: @MainActor (MemberValue) -> Void
}

/// The state a reading is read into, as it is weighed against the state that drives the property read: a reading
/// into what moves the property would feed the reading its own writes.
@MainActor
struct ShownReadingTarget {
    /// The state's storage.
    let storage: AnyObject

    /// Whether the state is a conversion's result: a write of it would go back to its sources.
    let derived: Bool

    /// Which field the state is, as it stands now.
    let field: () -> FieldIdentity

    /// Why a reading of a property `driving` moves may not be read into this state; nil where it may.
    func refusal(drivenBy driving: DrivingState?) -> String? {
        if derived {
            return "`.samples(_:into:)` was handed a conversion's result, which a reading cannot write without "
                + "the conversion's way back. Read it into a state of its own."
        }
        guard let driving else { return nil }

        if driving.field() == field() {
            return "`.samples(_:into:)` was asked to read a property into the very state that moves it, which "
                + "would feed the reading its own writes. Read it into another state."
        }
        if driving.sources().contains(where: { $0 === storage }) {
            return "`.samples(_:into:)` was asked to read a property into a state the one moving it is worked "
                + "out of, which would feed the reading its own writes. Read it into another state."
        }
        return nil
    }
}

/// One reading of one property of one element into one receiver - an observation, held by the element while it
/// asks for it: what the host last told, what was last delivered, and the window of its cadence.
@MainActor
final class ShownReading: AnyShownReading {
    /// The property read.
    let property: PropertyKey

    /// What the host last said the view shows; nil until it has said, and where the view shows nothing.
    private var told: MemberValue?

    /// What was last delivered - the part read, where the key reads one: the same again is no delivery.
    private var delivered: MemberValue?

    /// The number of the rectangle the property holds that is read: another is another observation.
    private let part: RectPart?

    /// What the view shows of what is read: all the host told, or the part of it.
    private var shown: MemberValue? {
        guard let told, let part else { return told }
        return part.of(told)
    }

    /// What a delivery does. Replaced on every render: the closure holds that render's bindings.
    var deliver: @MainActor (MemberValue) -> Void

    /// The window of its cadence, kept across the renders its own deliveries ask for.
    private(set) lazy var sampling = ReadingBooking(window: window) { [weak self] in self?.take() }

    private let window: Int

    /// Which of its element's readings it is, in the order written.
    private let slot: Int

    /// The field it is read into, where it is read into a state: another field is another observation.
    private let target: FieldIdentity?

    /// Whether its element asks for it no more: what waited is then delivered to nobody.
    private var ended = false

    /// Whether the state it is read into has come to be the one that moves the property - a state that came to
    /// hold the model the other holds; nil where it is read into none, or nothing moves the property.
    private var feedsItself: (() -> Bool)?

    /// A new observation, which begins with what the view `shows` - what an observation of the same property
    /// before it was told - taken with the next frame shown, at rest too.
    private init(_ declared: ShownReadingDeclaration, slot: Int, target: FieldIdentity?, shows: MemberValue?) {
        property = declared.property
        part = declared.part
        window = declared.cadence.window
        deliver = declared.deliver
        self.slot = slot
        self.target = target
        told = shows
        if shows != nil { Renderer.shared.board.sampled(self) }
    }

    /// The readings an element of `type` holds for what `declared` asks, `driving` being the state behind each
    /// property a state drives there. The standing reading is kept where the same property is read at the same rate in
    /// the same place into the same receiver - its window and what it last delivered; one the host does not
    /// realize there, or that would feed itself, is said and not kept. What stood and is not kept has ended.
    static func settled(
        _ declared: [ShownReadingDeclaration], kept: [ShownReading], driving: [PropertyKey: DrivingState], on type: NodeType
    ) -> [ShownReading] {
        let settled: [ShownReading] = declared.enumerated().compactMap { slot, asked in
            if let unhonored = HostRealizations.unhonored(asked.property.key, on: type) {
                complain("`.samples` reads `\(asked.property.name)`, which this host does not show on "
                    + "\(type): \(unhonored). Nothing is read.")
                return nil
            }
            let state = driving[asked.property]
            if let refused = asked.into?.refusal(drivenBy: state) {
                complain(refused)
                return nil
            }

            let target = asked.into?.field()
            let standing = kept.first {
                $0.slot == slot && $0.property == asked.property && $0.window == asked.cadence.window
                    && $0.target == target && $0.part == asked.part
            }
            let reading = standing ?? ShownReading(
                asked, slot: slot, target: target, shows: kept.first { $0.property == asked.property }?.told)
            reading.deliver = asked.deliver
            reading.feedsItself = asked.into.flatMap { into in
                state.map { state in { state.field() == into.field() } }
            }
            return reading
        }
        for reading in kept where !settled.contains(where: { $0 === reading }) { reading.end() }
        return settled
    }

    /// Its element asks for it no more - it left, or reads otherwise: what waited is let go.
    func end() { ended = true }

    /// The host shows `value`, taken with the frame that shows it - or nothing, `.nothing`, which lets go of
    /// what waited and is no reading.
    func tell(_ value: MemberValue) {
        let value = value == .nothing ? nil : value
        guard told != value else { return }

        told = value
        if value != nil { Renderer.shared.board.sampled(self) }
    }

    func sampleTaken(at now: Double) {
        guard !ended, shown != delivered else { return }

        switch sampling.due(at: now) {
        case .now: take()
        case .waiting: break
        case .waitUntil: Renderer.shared.board.book(sampling)
        }
    }

    /// Delivers what the host last told, where it is not what was delivered last - and nothing where the state
    /// it is read into has come to be the one moving the property: what waited is let go, unwritten.
    private func take() {
        guard !ended, let told, let shown, shown != delivered else { return }

        delivered = shown
        if feedsItself?() == true {
            complain("`.samples(_:into:)` reads a property into the state that has come to move it - the two now "
                + "hold one model. The reading is not written.")
            return
        }
        deliver(told)
    }
}
