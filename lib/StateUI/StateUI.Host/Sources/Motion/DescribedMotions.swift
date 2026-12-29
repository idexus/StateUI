// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The key of one property animation: its element and its property.
@_spi(Host) public struct DescribedMotionKey: Hashable, Comparable {
    /// The mounted element the property belongs to.
    public let mount: UInt64

    /// The property.
    public let property: PropertyKey

    /// The animation of `property` on the mounted element `mount`.
    public init(mount: UInt64, property: PropertyKey) {
        self.mount = mount
        self.property = property
    }

    /// By element, then by property.
    public static func < (left: Self, right: Self) -> Bool {
        if left.mount != right.mount { return left.mount < right.mount }

        return left.property < right.property
    }
}

/// One frame's value of a property animation.
@_spi(Host) public struct DescribedMotionFrame: Equatable {
    /// The property it presents, on its element.
    public let key: DescribedMotionKey

    /// The value drawn on this frame.
    public let value: MemberValue
}

/// The property animations a patch describes, keyed by element and property.
/// Design: docs/design/host/motion.md#described-motion
@_spi(Host) @MainActor public final class DescribedMotions {
    private let animator: Animator
    private var motions: [DescribedMotionKey: DescribedMotion] = [:]
    private var frames: [DescribedMotionFrame] = []

    /// Told as a motion is born, and as each ends: what watches the movements a change started.
    var born: ((DescribedMotionKey) -> Void)?
    var ended: ((DescribedMotionKey, PresentationChanges.End) -> Void)?

    /// Described motion whose animations `animator` advances.
    public init(animator: Animator) {
        self.animator = animator
    }

    /// Whether any property's animation is under way.
    public var isActive: Bool { !motions.isEmpty }

    /// How many property animations are under way, and their values not yet taken.
    var entries: Int { motions.count + frames.count }

    /// The value an animation under way draws for `key`.
    public func presentedValue(for key: DescribedMotionKey) -> MemberValue? {
        motions[key]?.presented
    }

    /// Starts, retargets or cuts short a property's animation; a nil `motion` snaps.
    /// `landed` runs when it ends or is cut short; returns whether one started.
    @discardableResult
    public func receive(
        key: DescribedMotionKey,
        standing: MemberValue?,
        target: MemberValue?,
        law: MotionLaw?,
        landed: (() -> Void)? = nil,
        velocity: [Double] = [],
        now: Double,
        reducesMotion: Bool
    ) -> Bool {
        var source = standing
        var carriedLanes: [Double] = []
        var carriedVelocity = velocity

        if let running = motions.removeValue(forKey: key) {
            if let animation = animator.animation(for: .described(key)) {
                _ = running.follow(animation.position(at: now))
            }
            animator.halt(.described(key))
            source = running.presented
            carriedLanes = running.lanes
            carriedVelocity = running.velocity
            running.landed?()
            ended?(key, .interrupted)
        }

        guard let source,
              let target,
              let law,
              law.animates,
              !reducesMotion,
              let plan = MotionValuePlan(
                from: source,
                destination: target,
                exactSource: carriedLanes,
                property: key.property)
        else { return false }

        let animation = Animation(
            from: plan.from,
            destination: plan.destination,
            velocity: carriedVelocity.count == plan.from.count
                ? carriedVelocity
                : Array(repeating: 0, count: plan.from.count),
            law: law,
            began: now,
            colorsAt: plan.colors)

        guard !animation.arrives else { return false }
        motions[key] = DescribedMotion(plan: plan, velocity: animation.velocity, landed: landed)
        animator.start(animation, for: .described(key))
        born?(key)
        return true
    }

    /// Where the animation of `key` stands at `now` and how fast its lanes go; nil where none runs.
    public func standing(of key: DescribedMotionKey, now: Double) -> (value: MemberValue, velocity: [Double])? {
        guard let running = motions[key] else { return nil }
        if let animation = animator.animation(for: .described(key)) { _ = running.follow(animation.position(at: now)) }
        return (running.presented, running.velocity)
    }

    /// Takes the values an animator advance gave for the animations, in key order.
    public func follow(_ steps: [AnimationStep]) {
        for step in steps {
            guard case .described(let key) = step.target,
                  let animation = motions[key]
            else { continue }

            let presented = animation.follow((step.value, step.velocity, step.rested))
            frames.append(DescribedMotionFrame(key: key, value: presented.value))

            if presented.rested {
                motions[key] = nil
                animator.halt(.described(key))
                animation.landed?()
                ended?(key, .rested)
            }
        }
    }

    /// Drops every animation of an element that leaves.
    public func remove(mount: UInt64) {
        let leaving = motions.keys.filter { $0.mount == mount }.sorted()
        motions = motions.filter { $0.key.mount != mount }
        frames.removeAll { $0.key.mount == mount }
        animator.retain { target in
            guard case .described(let key) = target else { return true }
            return key.mount != mount
        }
        for key in leaving { ended?(key, .interrupted) }
    }

    /// Takes the values drawn since the previous take.
    public func takeFrames() -> [DescribedMotionFrame] {
        defer { frames.removeAll(keepingCapacity: true) }
        return frames
    }
}

/// One property on its way: its value's shape and where its lanes stand.
@MainActor
private final class DescribedMotion {
    private let plan: MotionValuePlan
    fileprivate var lanes: [Double]
    fileprivate var velocity: [Double]

    /// What follows the animation's end.
    let landed: (() -> Void)?

    init(plan: MotionValuePlan, velocity: [Double], landed: (() -> Void)?) {
        self.plan = plan
        lanes = plan.from
        self.velocity = velocity
        self.landed = landed
    }

    var presented: MemberValue { plan.value(at: lanes) }

    /// The value to draw at `position`, and whether it is over; a non-number lands.
    func follow(
        _ position: (value: [Double], velocity: [Double], rested: Bool)
    ) -> (value: MemberValue, rested: Bool) {
        guard !position.rested,
              position.value.allSatisfy(\.isFinite),
              position.velocity.allSatisfy(\.isFinite)
        else {
            lanes = plan.destination
            velocity = Array(repeating: 0, count: lanes.count)
            return (plan.target, true)
        }

        lanes = position.value
        velocity = position.velocity
        return (plan.value(at: lanes), false)
    }
}

/// A value as numeric lanes and back, keeping its shape.
/// Design: docs/design/host/motion.md#described-motion
private struct MotionValuePlan {
    let colors: [Int]
    let from: [Double]
    let destination: [Double]
    let target: MemberValue

    init?(
        from source: MemberValue,
        destination target: MemberValue,
        exactSource: [Double] = [],
        property: PropertyKey? = nil
    ) {
        var from: [Double] = []
        var destination: [Double] = []
        var colors: [Int] = []

        if let property, Self.brushProperties.contains(property),
           !Self.isPaint(source) || !Self.isPaint(target) {
            return nil
        }

        guard Self.append(
            source: source,
            target: target,
            from: &from,
            destination: &destination,
            colors: &colors),
            !from.isEmpty,
            from.allSatisfy(\.isFinite),
            destination.allSatisfy(\.isFinite)
        else { return nil }

        self.colors = colors
        self.from = exactSource.count == from.count && exactSource.allSatisfy(\.isFinite)
            ? exactSource
            : from
        self.destination = destination
        self.target = target
    }

    func value(at lanes: [Double]) -> MemberValue {
        guard lanes.count == destination.count, lanes.allSatisfy(\.isFinite) else {
            return target
        }

        var index = 0
        guard let value = Self.rebuild(target, lanes: lanes, index: &index),
              index == lanes.count
        else { return target }
        return value
    }

    private static func append(
        source: MemberValue,
        target: MemberValue,
        from: inout [Double],
        destination: inout [Double],
        colors: inout [Int]
    ) -> Bool {
        switch (source, target) {
        case (.number(let source), .number(let target)):
            from.append(source)
            destination.append(target)
            return true

        case (.numbers(let source), .numbers(let target)) where source.count == target.count:
            from.append(contentsOf: source)
            destination.append(contentsOf: target)
            return true

        case let (.color(sr, sg, sb, sa), .color(tr, tg, tb, ta)):
            colors.append(from.count)
            from.append(contentsOf: [sr, sg, sb, sa].map(ColorComponent.fraction))
            destination.append(contentsOf: [tr, tg, tb, ta].map(ColorComponent.fraction))
            return true

        case (.values(let source), .values(let target)) where source.count == target.count:
            for (sourcePart, targetPart) in zip(source, target) {
                guard append(
                    source: sourcePart,
                    target: targetPart,
                    from: &from,
                    destination: &destination,
                    colors: &colors)
                else { return false }
            }
            return true

        case (.themed(_, _), _), (_, .themed(_, _)):
            return false

        default:
            return source == target
        }
    }

    private static func rebuild(
        _ target: MemberValue,
        lanes: [Double],
        index: inout Int
    ) -> MemberValue? {
        switch target {
        case .number:
            guard index < lanes.count else { return nil }
            defer { index += 1 }
            return .number(lanes[index])

        case .numbers(let target):
            guard index + target.count <= lanes.count else { return nil }
            defer { index += target.count }
            return .numbers(Array(lanes[index..<(index + target.count)]))

        case .color:
            guard index + 4 <= lanes.count else { return nil }
            let components = lanes[index..<(index + 4)].map(ColorComponent.nearest)
            index += 4
            return .color(
                red: components[0],
                green: components[1],
                blue: components[2],
                alpha: components[3])

        case .values(let target):
            var values: [MemberValue] = []
            values.reserveCapacity(target.count)
            for part in target {
                guard let value = rebuild(part, lanes: lanes, index: &index) else { return nil }
                values.append(value)
            }
            return .values(values)

        default:
            return target
        }
    }

    /// Whether a brush property holds a color or a well-formed brush.
    private static func isPaint(_ value: MemberValue) -> Bool {
        value.color != nil || isValidBrush(value)
    }

    private static func isValidBrush(_ value: MemberValue) -> Bool {
        guard let parts = value.values,
              let kind = parts.first?.enumeration
        else { return false }

        switch kind {
        case 1:
            return parts.count == 2 && parts[1].color != nil

        case 2, 3:
            let geometryCount = kind == 2 ? 4 : 3
            guard parts.count >= 4,
                  parts[1].numbers?.count == geometryCount,
                  (parts.count - 2).isMultiple(of: 2)
            else { return false }

            var index = 2
            while index < parts.count {
                guard parts[index].number != nil,
                      parts[index + 1].color != nil
                else { return false }
                index += 2
            }
            return true

        default:
            return false
        }
    }

    private static let brushProperties: Set<PropertyKey> = [
        .background, .fill, ShapeContract.stroke.token, BorderElementContract.stroke.token,
    ]
}
