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
    private var written: PreviewClaim?

    /// Writes `operation` to `preview` for this area's drag: the place becomes its claim, and a place it claimed
    /// before - a surface described again with another binding - is cleared first.
    /// Design: docs/design/host/runtime.md#one-owner-of-a-surfaces-drop
    fileprivate func propose<Operation: Equatable>(_ operation: Operation?, to preview: Binding<Operation?>) {
        let place = PreviewPlace(preview.lends)
        if written?.place != place { written?.release() }
        preview.wrappedValue = operation
        written = operation.map { proposed in
            PreviewClaim(place: place, proposed: proposed) {
                if preview.wrappedValue != nil { preview.wrappedValue = nil }
            }
        }
        if operation == nil { PreviewClaim.withdraw(place) }
    }

    /// What this area's drag last proposed - what its lift is held to, whatever the binding holds now.
    fileprivate func proposed<Operation>(_: Operation.Type) -> Operation? {
        written?.proposed as? Operation
    }

    /// Ends this area's drag: the preview it still claims is cleared - one another drag wrote since is not.
    fileprivate func end() {
        written?.release()
        written = nil
        carried = nil
        refused = false
    }
}

@MainActor private enum LocalDragNumbers {
    private static var made = 0

    static func next() -> Int {
        made += 1
        return made
    }
}

/// Where a preview binding writes: its state, and the part of it it lends.
private struct PreviewPlace: Hashable {
    let state: ObjectIdentifier
    let part: AnyHashable?

    init(_ lends: (lender: AnyObject, lent: AnyHashable?)) {
        state = ObjectIdentifier(lends.lender)
        part = lends.lent
    }
}

/// The mounted surface keeps its owner until replacement or removal.
struct LocalDropOwner {
    let area: Int
    var previews = false
    let end: EventHandler
}

/// Only the latest writer may clear a preview. The registry holds no application closures.
/// Design: docs/design/host/runtime.md#one-owner-of-a-surfaces-drop
@MainActor private final class PreviewClaim {
    private static var writers: [PreviewPlace: ObjectIdentifier] = [:]
    let place: PreviewPlace
    let proposed: Any
    private let clear: @MainActor () -> Void

    init(place: PreviewPlace, proposed: Any, clear: @escaping @MainActor () -> Void) {
        self.place = place
        self.proposed = proposed
        self.clear = clear
        Self.writers[place] = ObjectIdentifier(self)
    }

    static func withdraw(_ place: PreviewPlace) {
        writers[place] = nil
    }

    func release() {
        guard Self.writers[place] == ObjectIdentifier(self) else { return }
        Self.withdraw(place)
        clear()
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
                let last = area.proposed(Operation.self)
                let current = proposal(update)
                area.end()
                if let last, last == current { try perform(last) }
            case .cancelled:
                area.end()
            }
        }
        .plain(ZStackContract.localDropRefused.token, by: area.$refused)
        .modified { $0.localDrop?.previews = true }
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
            node.localDrop = LocalDropOwner(area: area.number, end: { area.end() })
        }
    }
}
