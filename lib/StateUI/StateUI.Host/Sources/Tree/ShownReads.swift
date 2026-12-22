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
        let property: PropertyKey
        var told: MemberValue?
    }

    private var reads: [Read] = []

    /// Whether nothing is read: a frame then asks nothing of any view.
    var isEmpty: Bool { reads.isEmpty }

    /// Whether `property` of `element` is read.
    func reads(_ property: PropertyKey, of element: MountedElement) -> Bool {
        reads.contains { $0.property == property && $0.element === element }
    }

    /// The core says the whole set again: a view still read of the same property keeps what was told of it, so
    /// only what it shows anew is told again.
    func set(_ said: [HostShownReading], in root: MountedElement?) {
        let before = reads
        reads = said.map { read in
            let element = root?.element(at: read.place)
            let kept = before.first { $0.property == read.property && $0.element != nil && $0.element === element }
            return Read(place: read.place, element: element, property: read.property, told: kept?.told)
        }
        followFrames(readBefore: before)
    }

    private static func isFrame(_ property: PropertyKey) -> Bool {
        property == .layoutFrame || property == .presentationFrame
    }

    /// A view whose frame came to be read by key, or is read so no more, is followed by its host or let go: no
    /// patch says it, so the element's native half is told.
    /// Design: docs/design/host/runtime.md#a-frame-read-by-key
    private func followFrames(readBefore before: [Read]) {
        var read: [ObjectIdentifier: (element: MountedElement, frames: ViewFrameReads)] = [:]
        for one in before + reads {
            guard let element = one.element, Self.isFrame(one.property)
            else { continue }
            read[ObjectIdentifier(element)] = (element, ViewFrameReads())
        }
        for one in reads {
            guard let element = one.element else { continue }
            if one.property == .layoutFrame { read[ObjectIdentifier(element)]?.frames.layout = true }
            if one.property == .presentationFrame { read[ObjectIdentifier(element)]?.frames.presentation = true }
        }
        for (element, frames) in read.values.sorted(by: { $0.element.mount < $1.element.mount })
        where element.viewFrameReads != frames {
            element.readFrame(as: frames)
            // One that is the application's no more is followed no more, whatever keeps it a while.
            if element.lifecycle == .active { element.native.viewFrameReadersChanged() }
        }
    }

    /// Tells the core what each view shows of a property read, where that is not what it was last told - and
    /// that it shows nothing, where it came to show none; with no `places`, a frame waits for its host's report.
    func tell(_ core: CoreLink, places: Bool = true) {
        for index in reads.indices {
            guard let element = reads[index].element, element.lifecycle == .active,
                  places || !Self.isFrame(reads[index].property) else { continue }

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
    func shownValue(_ property: PropertyKey) -> MemberValue? {
        if property == .layoutFrame || property == .presentationFrame { return shownFrame(property) }
        if let inherited = inheritedLineSpacing(for: property) { return inherited }

        return native.standingValue(property)
            ?? tree?.presentedPropertyValue(mount: mount, property: property)
            ?? resolvedValue(property)
    }

    /// An unstated line gap follows the spacing the stack shows, including while it travels.
    func inheritedLineSpacing(for property: PropertyKey) -> MemberValue? {
        guard type == .stack, property == StackElementContract.lineSpacing.token, resolvedValue(property) == nil
        else { return nil }
        return shownValue(StackElementContract.spacing.token) ?? .number(0)
    }
}
