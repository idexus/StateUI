// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A property of an element, said by its description: its name, and the type
/// of the value it holds.
///
///     static let signal = ElementProperty<Self, TrafficSignal>("signal")
///
/// `Owner` is the contract it is declared in, written `Self` there. `Value` is
/// what it holds, and what a modifier hands it:
///
///     func signal(_ value: TrafficSignal) -> Self {
///         setValue(TrafficLightContract.signal, value)
///     }
public typealias ElementProperty<Owner: Contract, Value: HostRepresentable> =
    ContractProperty<Owner, Value, PropertyCapabilities.Described>

/// A property of an element that is read as the host shows it, declared as
/// `ElementProperty` is:
///
///     static let level = MovingProperty<Self, Double>("level")
///
/// It is a request of how the view looks or stands, with a value that has a
/// way from one to another - a size, a color, a spacing. A key of
/// `PresentationKeys` names it for `samples(_:)`.
public typealias MovingProperty<Owner: Contract, Value: HostRepresentable> =
    ContractProperty<Owner, Value, PropertyCapabilities.Moving>

/// A property of an element as its contract declares it. A declaration is
/// written with the spelling of its capability, `ElementProperty` or
/// `MovingProperty`; what takes a property of either takes this.
public struct ContractProperty<
    Owner: Contract, Value: HostRepresentable, Capability: PropertyCapability
>: ContractMember {
    /// The property's name: what crosses the boundary.
    public let name: String

    /// Which layer realizes it.
    let layer: ElementLayer

    /// Whether a change animates to the new value - the default.
    /// Design: docs/design/core/contracts.md#member-facts
    let travels: Bool

    /// Whether a value no longer described is put back to the control's default.
    let cleared: Bool

    /// Which of a view's values it is, for `.motion(_:_:)`, where the value cannot say.
    let moves: MotionValues

    /// Whether another value makes the element anew: a host makes its control by the value.
    let remakes: Bool

    /// The value the library writes itself where an author says nothing; nil where it writes none.
    let unsaid: PropValue?

    /// Whether StateUI alone writes it - a mark it sets on what it builds, which no application says.
    let writtenByStateUI: Bool

    /// A property declared in `Owner`.
    ///
    /// - Parameters:
    ///   - name: its name - the name of the static member holding it.
    ///   - layer: which layer realizes it; an application's own unless said.
    ///   - travels: whether a change animates to the new value.
    ///   - cleared: whether a value no longer described is put back to the
    ///     control's default.
    ///   - moves: which of a view's values it is, where the value cannot say.
    ///   - remakes: whether another value makes the element anew, where a host
    ///     makes another control for it.
    ///   - unsaid: the value the library writes itself where an author says
    ///     nothing - for a member no default answers for, which is written
    ///     always; nil where it writes none.
    public init(
        _ name: String,
        layer: ElementLayer = .provider,
        travels: Bool = true,
        cleared: Bool = true,
        moves: MotionValues = [],
        remakes: Bool = false,
        unsaid: Value? = nil
    ) {
        self.init(
            name, layer: layer, travels: travels, cleared: cleared, moves: moves, remakes: remakes, unsaid: unsaid,
            writtenByStateUI: false)
    }

    /// A property StateUI alone writes, or one it does not: the mark it sets on what it builds.
    init(
        _ name: String,
        layer: ElementLayer = .provider,
        travels: Bool = true,
        cleared: Bool = true,
        moves: MotionValues = [],
        remakes: Bool = false,
        unsaid: Value? = nil,
        writtenByStateUI: Bool
    ) {
        self.name = name
        self.layer = layer
        self.travels = travels
        self.cleared = cleared
        self.moves = moves
        self.remakes = remakes
        self.unsaid = unsaid?.propValue
        self.writtenByStateUI = writtenByStateUI
        token = Prop("\(Owner.name).\(name)")
        owner = KeyName(Owner.name)
        ContractNames.claim(Owner.self, named: owner)
    }

    /// The key the property crosses the boundary under, made once: its owner's name, a dot, and its own.
    @_spi(Host) public let token: Prop

    /// The key of the contract declaring it, made once.
    @_spi(Host) public let owner: KeyName
}
