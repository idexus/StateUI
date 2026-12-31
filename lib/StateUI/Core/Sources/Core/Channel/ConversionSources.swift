// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// `.multi($a, $b).convert { … }`: several states read as one on their way to a
// control - two or more, one declaration over a pack of the sources after the first two.
// Design: docs/design/core/channels.md#many-sources

/// The states a `.multi` conversion reads, waiting for the arithmetic.
///
/// What `Binding.multi(_:_:_:)` answers. `Sources` is the tuple of their types - the first two, then the rest as
/// one tuple - which `convert` is chosen by, so the closure's arguments arrive with the types the states were
/// declared with.
@MainActor
public struct ConversionSources<Out: CarriedValue, Sources> {
    /// Every source's destination, read afresh when the conversions' graph works the derived one out - off the
    /// storage, so nothing that reads it at build becomes the sources' reader.
    let values: () -> Sources

    /// The sources' storages in the order named.
    /// Each source as its binding reaches it, as it stands when asked.
    let reaches: [() -> (any AnyStateStorage)?]

    /// The derived state: one object per line that wrote a conversion, kept on the
    /// first source, its destination worked out by the conversions' graph.
    func made(at key: PathNumber, _ read: @escaping () -> Out) -> Binding<Out> {
        // Every source stands while the bindings `values` reads hold it.
        let parts = reaches.compactMap { $0() }
        let derived = parts[0].derived(Out.self, at: key) { ConversionScope.run(read) }
        let conversion = derived.conversion ?? Conversion()

        conversion.declare(derived, from: reaches, upstream: parts.compactMap(\.conversion)) { read() }

        return Binding<Out>(over: derived)
    }
}

extension Binding where Value: CarriedValue {
    /// States read as one on their way to a control, in the order they are named - two or more. This library's
    /// own.
    ///
    ///     Text(.multi($name, $width, $height).convert { name, width, height in "\(name): \(width) × \(height)" })
    ///
    /// - Parameters:
    ///   - a: source 1.
    ///   - b: source 2.
    ///   - more: any others.
    /// - Returns: the sources, waiting for the arithmetic that makes them one.
    public static func multi<A: CarriedValue, B: CarriedValue, each More: CarriedValue>(
        _ a: Binding<A>, _ b: Binding<B>, _ more: repeat Binding<each More>
    ) -> ConversionSources<Value, (A, B, (repeat each More))> {
        var reaches = [a.anyReach, b.anyReach]
        for source in repeat each more { reaches.append(source.anyReach) }

        return ConversionSources(values: { (a.standing, b.standing, (repeat (each more).standing)) }, reaches: reaches)
    }
}

extension ConversionSources {
    /// The one value the sources make: the conversions' graph works its destination out from theirs whenever one
    /// moves, before anything reads it, and builds no body again. A program that needs each value the host shows
    /// samples the states in `engine(sampling:)`.
    ///
    /// - Parameters:
    ///   - transform: the derived value, from each source in turn.
    ///   - file: where the conversion is written - which, with the line, is
    ///     what keeps the derived state one object across renders.
    ///   - line: the same.
    ///   - column: the same.
    /// - Returns: the derived state, to hand on.
    public func convert<A, B, each More>(
        _ transform: @escaping (A, B, repeat each More) -> Out,
        file: StaticString = #fileID,
        line: UInt = #line,
        column: UInt = #column
    ) -> Binding<Out> where Sources == (A, B, (repeat each More)) {
        let values = values

        return made(at: PathNumber(file: file, line: line, column: column)) {
            let read = values()

            return transform(read.0, read.1, repeat each read.2)
        }
    }

    /// The one value two states make, and the way back: a control's report lands
    /// on both, each in its own type.
    ///
    ///     Slider(.multi($hours, $minutes).convert { h, m in h * 60 + m } back: { total in
    ///         ((total / 60).rounded(.down), total.truncatingRemainder(dividingBy: 60))
    ///     })
    ///
    /// - Parameters:
    ///   - transform: the derived value, from each source in turn.
    ///   - back: both sources' values, from a reported derived one.
    ///   - file: where the conversion is written - which, with the line, is
    ///     what keeps the derived state one object across renders.
    ///   - line: the same.
    ///   - column: the same.
    /// - Returns: the derived state, to hand on.
    public func convert<A: CarriedValue, B: CarriedValue>(
        _ transform: @escaping (A, B) -> Out,
        back: @escaping (Out) -> (A, B),
        file: StaticString = #fileID,
        line: UInt = #line,
        column: UInt = #column
    ) -> Binding<Out> where Sources == (A, B, ()) {
        let converted = convert(transform, file: file, line: line, column: column)
        let reaches = reaches

        // A write into the result goes back to both states `multi` was handed, each in its own type.
        converted.conversion?.declareBack { value in
            guard let value = value as? Out,
                  let first = reaches[0]() as? State<A>.Storage, let second = reaches[1]() as? State<B>.Storage
            else { return nil }

            let (one, two) = back(value)
            return [BackCandidate(first, one), BackCandidate(second, two)]
        }
        return converted
    }
}
