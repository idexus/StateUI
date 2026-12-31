// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The readings of what a view shows: which properties the host is to tell of, and what it tells.
// Design: docs/design/core/channels.md#a-reading-of-what-a-view-shows

extension Renderer {
    /// Every property read of what its view shows, in the tree's order - where the set changed in the walk just
    /// made, or `whole` asks for it; nil where the host knows it already.
    func takeReadings(whole: Bool) -> [HostShownReading]? {
        defer { differ.readsChanged = false }
        guard whole || differ.readsChanged, let rendered else { return nil }

        var reads: [HostShownReading] = []
        func walk(_ node: RenderedNode, _ place: [ElementID]) {
            let here = place + [node.id]
            var said: Set<PropertyKey> = []
            for reading in node.shown where said.insert(reading.property).inserted {
                reads.append(HostShownReading(place: here, property: reading.property))
            }
            for child in node.children { walk(child, here) }
        }
        walk(rendered, [])
        return reads
    }

    /// The host shows `value` for `property` on the view standing at `place`: its readings of it take the value
    /// once the frame is shown. Answers whether anything reads it there.
    func shown(_ value: MemberValue, of property: PropertyKey, at place: [ElementID]) -> Bool {
        guard let node = rendered?.chain(to: place)?.last else { return false }

        let readings = node.shown.filter { $0.property == property }
        for reading in readings { reading.tell(value) }
        return !readings.isEmpty
    }
}

extension RenderedNode {
    /// The elements from this one down to the one standing at `place` - this element's key first - or nil
    /// where none stands there.
    func chain(to place: [ElementID]) -> [RenderedNode]? {
        guard place.first == id else { return nil }

        var chain = [self]
        for key in place.dropFirst() {
            guard let next = chain[chain.count - 1].children.first(where: { $0.id == key }) else { return nil }
            chain.append(next)
        }
        return chain
    }
}
