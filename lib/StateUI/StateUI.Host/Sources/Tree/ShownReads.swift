// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The properties the application reads as views show them, and what the core was last told of each: after a
/// frame is presented, and after a render is applied, the core is told what changed - one way on every host.
/// Design: docs/design/host/runtime.md#what-a-view-shows-read
@MainActor
final class ShownReads {
    private struct Read {
        let place: [ElementID]
        weak var element: MountedElement?
        let property: Prop
        var told: HostValue?
    }

    private var reads: [Read] = []

    /// Whether nothing is read: a frame then asks nothing of any view.
    var isEmpty: Bool { reads.isEmpty }

    /// The core says the whole set again: a view still read of the same property keeps what was told of it, so
    /// only what it shows anew is told again.
    func set(_ said: [HostPropertyRead], in root: MountedElement?) {
        let before = reads
        reads = said.map { read in
            let element = root?.element(at: read.place)
            let kept = before.first { $0.property == read.property && $0.element != nil && $0.element === element }
            return Read(place: read.place, element: element, property: read.property, told: kept?.told)
        }
    }

    /// Tells the core what each view shows of a property read, where that is not what it was last told - and
    /// that it shows nothing, where it came to show none.
    func tell(_ core: CoreLink) {
        for index in reads.indices {
            guard let element = reads[index].element, element.lifecycle == .active else { continue }

            let shown = element.shownValue(reads[index].property) ?? .nothing
            guard shown != reads[index].told else { continue }

            reads[index].told = shown
            core.shown(shown, of: reads[index].property, at: reads[index].place)
        }
    }
}

extension MountedElement {
    /// What the element shows of `property` now: what its native view holds where the toolkit has a word of its
    /// own - a scroller's offset within its reach, a slider's value - else where a movement of the property has
    /// got to, else the state's value or the description.
    /// Design: docs/design/host/runtime.md#what-a-view-shows-read
    func shownValue(_ property: Prop) -> HostValue? {
        native.standingValue(property)
            ?? tree?.presentedPropertyValue(mount: mount, property: property)
            ?? resolvedValue(property)
    }
}
