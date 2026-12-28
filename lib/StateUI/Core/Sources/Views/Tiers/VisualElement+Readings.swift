// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Design: docs/design/core/channels.md#a-reading-of-what-a-view-shows
extension VisualElement {
    /// Reads one property of this view as the host shows it - on the way there too - and hands each new value
    /// to `take`, once the frame showing it is shown.
    ///
    ///     Slider($level)
    ///         .samples(\.value) { shown in
    ///             let next = "\(Int((shown * 100).rounded()))%"
    ///             if words != next { words = next }
    ///         }
    ///
    /// The first value comes as the view first shows one, at rest too; after it, at most one a frame, and only
    /// where the value changed. With a cadence the first comes at once and the last one inside a window when
    /// the window ends. The closure runs on the UI thread and builds no view: a state it writes rebuilds its
    /// readers as any write does.
    ///
    /// - Parameters:
    ///   - key: the property, a key of `SampleKeys`.
    ///   - cadence: how often, at most; every changed frame where left out.
    ///   - take: what is done with each value read.
    /// - Returns: the element, read that way.
    public func samples<Value>(
        _ key: KeyPath<SampleKeys<Self>, SampleKey<Value>>, _ cadence: Cadence = .always,
        _ take: @escaping @MainActor (Value) -> Void
    ) -> Modified {
        let key = SampleKeys<Self>()[keyPath: key]
        guard WornMembers.takes(node.writtenContract, key.member) else { return modified { _ in } }
        return modified {
            $0.shownReadings.append(ShownReadingDeclaration(property: key.property, cadence: cadence, part: key.part) { shown in
                if let value = key.reading(shown) { take(value) }
            })
        }
    }

    /// Reads one property of this view as the host shows it into a state of your own.
    ///
    ///     VStack { Text("Panel") }
    ///         .width(120)
    ///         .control(panel)
    ///         .samples(\.width, into: $shownWidth, .every(.milliseconds(100)))
    ///
    /// The state keeps the last value read; a value read again is not written again, and one read lands - a
    /// view showing the state does not travel to it. Handing the state over makes nothing its reader: a body
    /// that reads it is rebuilt as it is written. Naming another state begins the reading again: that state is
    /// handed what the view shows. The state may not be the one that moves the property, one that state is
    /// worked out of, or a conversion's result: such a reading is said and reads nothing.
    ///
    /// - Parameters:
    ///   - key: the property, a key of `SampleKeys`.
    ///   - target: the state the value is read into, `$y`.
    ///   - cadence: how often, at most; every changed frame where left out.
    /// - Returns: the element, read that way.
    public func samples<Value: CarriedValue>(
        _ key: KeyPath<SampleKeys<Self>, SampleKey<Value>>, into target: Binding<Value>,
        _ cadence: Cadence = .always
    ) -> Modified {
        let key = SampleKeys<Self>()[keyPath: key]
        guard WornMembers.takes(node.writtenContract, key.member) else { return modified { _ in } }
        let into = ShownReadingTarget(
            storage: target.storage, derived: target.storage.conversion != nil, field: { target.field })
        return modified {
            $0.shownReadings.append(ShownReadingDeclaration(
                property: key.property, cadence: cadence, into: into, part: key.part
            ) { shown in
                guard let value = key.reading(shown), target.wrappedValue != value else { return }

                // A reading is a measurement: it lands, as a report does.
                target.land(value)
            })
        }
    }
}
