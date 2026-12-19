// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A drag of a value inside one surface. Keep one in state, give the value to a view with
/// `dragValue(_:in:)`, and receive it at the surrounding ZStack with `onLocalDropUpdated(in:_:)`.
/// The value stays in the application. The platform carries its own picture of the source.
@MainActor
public final class LocalDrag<Value> {
    /// An independent drag area. Two areas carrying the same type still take only their own sources.
    public init() {}

    fileprivate lazy var number = LocalDragNumbers.next()
    fileprivate var carried: Value?
    /// Whether the surface's proposal refuses the value where it is dragged now, which its host shows natively.
    @State fileprivate var refused = false
    /// The preview this area's drag wrote and stands until the drag ends: where, and how to clear it.
    fileprivate var written: WrittenPreview?

    /// Writes `operation` to `preview` for this area's drag, clearing first a preview it wrote elsewhere - a surface
    /// described again with another binding leaves none behind.
    /// Design: docs/design/host/runtime.md#one-owner-of-a-surfaces-drop
    fileprivate func propose<Operation: Equatable>(_ operation: Operation?, to preview: Binding<Operation?>) {
        let place = WrittenPreview.Place(state: ObjectIdentifier(preview.storage), part: preview.partPath)
        if let written, written.place != place { clearPreview() }
        preview.wrappedValue = operation
        written = operation == nil ? nil : WrittenPreview(place: place) {
            if preview.wrappedValue != nil { preview.wrappedValue = nil }
        }
    }

    /// Clears the preview this area's drag wrote, and no other: a surface that proposed nothing clears nothing.
    fileprivate func clearPreview() {
        guard let standing = written else { return }
        written = nil
        standing.clear()
    }
}

/// A preview a drag wrote: the binding's place, and the write that clears it.
@MainActor private struct WrittenPreview {
    struct Place: Equatable {
        let state: ObjectIdentifier
        let part: PartPath?
    }

    let place: Place
    let clear: @MainActor () -> Void
}

@MainActor private enum LocalDragNumbers {
    private static var made = 0

    static func next() -> Int {
        made += 1
        return made
    }
}

extension View {
    /// Makes the view a source for its surrounding local drop surface. The value is captured when the
    /// drag begins, so a change to the view's value during the drag does not change what is carried.
    public func dragValue<Value>(_ value: Value, in area: LocalDrag<Value>) -> Modified {
        modified { node in
            node.write(ViewContract.localDragScope, area.number)
            node.addHandler(ViewContract.dragStarting.token) { area.carried = value }
            node.addHandler(ViewContract.dragEnded.token) { area.carried = nil }
        }
    }
}

extension ZStack {
    /// Previews a local operation and commits it once only if release still proposes that operation.
    /// Return nil to refuse. Cancellation and release clear the preview before any action runs, and the surface's
    /// removal clears the preview its drag wrote - no other surface's. It is the surface's one drop: a later drop
    /// declared on the same surface takes its place.
    public func onLocalDrop<Value, Operation: Equatable>(
        in area: LocalDrag<Value>,
        proposing proposal: @escaping @MainActor (LocalDropUpdate<Value>) -> Operation?,
        preview: Binding<Operation?>,
        perform: @escaping @MainActor (Operation) throws -> Void
    ) -> Self {
        // The refusal reaches the host through its own state, read by no body: the native mark follows the proposal.
        // Design: docs/design/host/runtime.md#a-refusal-shown-by-the-platform
        onLocalDropUpdated(in: area) { update in
            switch update.phase {
            case .began, .changed:
                let proposed = proposal(update)
                area.propose(proposed, to: preview)
                area.refused = proposed == nil
            case .ended:
                area.refused = false
                let last = preview.wrappedValue
                let current = proposal(update)
                area.clearPreview()
                if let last, last == current { try perform(last) }
            case .cancelled:
                area.refused = false
                area.clearPreview()
            }
        }
        .plain(ZStackContract.localDropRefused.token, by: area.$refused)
        .modified { node in
            node.destroying.append { area.clearPreview() }
        }
    }

    /// Receives a drag of a descendant's value within this surface. The handler takes one `LocalDropUpdate`: the
    /// value, the drag's phase, where it is in points from the surface's top left, and the surface's resolved
    /// reading direction. Preview on `.changed`, perform the accepted operation on `.ended`, and clear the preview
    /// on `.cancelled`. A surface takes one drop: declared twice, the later one owns it and the earlier is left out.
    ///
    ///     .onLocalDropUpdated(in: area) { drop in
    ///         if drop.phase == .ended { move(drop.value, to: drop.at) }
    ///     }
    public func onLocalDropUpdated<Value>(
        in area: LocalDrag<Value>, _ handler: @escaping @MainActor (LocalDropUpdate<Value>) throws -> Void
    ) -> Self {
        modified { node in
            // Design: docs/design/host/runtime.md#one-owner-of-a-surfaces-drop
            if node.events[.localDropUpdated] != nil {
                complain("A ZStack takes one local drop: the later declaration owns it and the earlier one is left out. "
                         + "Give each area a ZStack of its own around its sources.", code: .unsupportedContext)
                node.events[.localDropUpdated] = nil
            }
            node.write(ZStackContract.localDropScope, area.number)
            node.addHandler(ZStackContract.localDropUpdated) { phase, point, direction in
                guard let value = area.carried else { return }
                if phase == .ended || phase == .cancelled { area.carried = nil }
                try handler(LocalDropUpdate(value: value, phase: phase, at: point, layoutDirection: direction))
            }
            node.destroying.append {
                area.carried = nil
                area.refused = false
            }
        }
    }
}
