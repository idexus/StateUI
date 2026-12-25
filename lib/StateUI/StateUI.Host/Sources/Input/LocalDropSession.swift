// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A native local drag, from one mount to its own enclosing surface in the same window.
/// Design: docs/design/host/runtime.md#a-private-value-dragged-inside-a-surface
@MainActor
final class LocalDropSession {
    weak var source: MountedElement?
    weak var target: MountedElement?
    let scope: Int
    let start: Point
    var at: Point

    init(source: MountedElement, target: MountedElement, scope: Int, start: Point, at: Point) {
        self.source = source
        self.target = target
        self.scope = scope
        self.start = start
        self.at = at
    }

    /// The source or surface left while it was held. Only a surface that still stands hears the cancellation.
    func cancel(in tree: MountedTree) {
        tree.localDrag = nil
        source?.ownDragEnded()
        if let target, target.lifecycle == .active, let sink = target.handler(ZStackContract.localDropUpdated.token) {
            tree.raise(sink, MemberValues.encode(GesturePhase.cancelled, at, target.layoutDirection))
        }
        if let source, source.lifecycle == .active, let end = source.handler(.dragEnded) { tree.raise(end, []) }
    }
}

/// How a native local drag is answered and how it ends, the same on every host: the surface's answer shows whether
/// its proposal takes the value where it is dragged now; what the platform dropped, or what the host can tell its
/// user let go, ends at the point - which decides - and anything else is cancelled.
/// Design: docs/design/host/runtime.md#a-refusal-shown-by-the-platform
@_spi(Host) public enum LocalDropAnswer {
    /// Whether the surface refuses the value now, as its member says; absent, it takes it.
    public static func refuses(_ said: Bool?) -> Bool {
        said == true
    }

    /// The phase a drag ends in: `dropped` where the platform dropped it on its surface; `released` where the host
    /// can tell its user let go rather than cancelled - nil where it cannot, which is a cancel.
    public static func end(dropped: Bool, released: Bool?) -> GesturePhase {
        dropped || released == true ? .ended : .cancelled
    }

    /// Whether a drag let go at `point`, from the top left of a surface `size` big, lands on it: let go beyond it, the
    /// drag is cancelled.
    public static func lands(at point: Point, onSurfaceOf size: Size) -> Bool {
        point.x >= 0 && point.y >= 0 && point.x < size.width && point.y < size.height
    }
}

extension MountedElement {
    /// Whether this view offers a private drag to its enclosing local drop surface.
    public var carriesLocalValue: Bool { localDropTarget != nil }

    /// The surface around this view takes other values than it did: each source it may own is offered again by its host, though
    /// nothing is said of the source, and a drag under way that has no surface any more ends.
    /// Design: docs/design/host/runtime.md#a-private-value-dragged-inside-a-surface
    func localReceiverTurned() {
        if whole(ViewContract.localDragScope.token) != nil {
            cancelUnownedDrag()
            native.applied(changed: [ViewContract.localDragScope.token], wasDescribed: true)
        }
        if whole(ZStackContract.localDropScope.token) == nil { for child in held { child.localReceiverTurned() } }
    }

    /// Ends the drag this view is the source of, where the view is disabled or its surface is no more the one it set out in: a toolkit
    /// tells a disabled view, or one whose native source is taken away, nothing more.
    func cancelUnownedDrag() {
        guard let own = ownDrag, let tree else { return }
        guard own.carriesValue else {
            guard !isEffectivelyEnabled else { return }
            ownDragEnded()
            if let end = handler(.dragEnded) { tree.raise(end, []) }
            return
        }
        guard let drag = tree.localDrag, drag.source === self else { return }
        if !isEffectivelyEnabled || drag.target !== localDropTarget || drag.scope != whole(ViewContract.localDragScope.token) {
            drag.cancel(in: tree)
        }
    }

    /// The enclosing surface this view offers its private drag to; nil where it offers none.
    public var localDropTarget: MountedElement? {
        // Dragged for its words, the view is no source of its value until that drag ends.
        if ownDrag?.carriesValue == false { return nil }
        // Turned off as it is dragged, it is one until then.
        guard let scope = whole(ViewContract.localDragScope.token), ownDrag != nil || value(.isDraggable)?.bool != false
        else { return nil }
        var ancestor = parent
        while let each = ancestor {
            if let other = each.whole(ZStackContract.localDropScope.token) {
                return scope == other ? each : nil
            }
            ancestor = each.parent
        }
        return nil
    }

    /// Where the view stands in its window: its frame, which counts no transform - drawn, moved as it and what holds it are.
    /// Design: docs/design/host/runtime.md#a-private-value-dragged-inside-a-surface
    public func frameInWindow(drawn: Bool) -> Rect? {
        guard let numbers = native.frameNumbers(), numbers.count >= 6 else { return nil }
        var frame = Rect(x: numbers[4], y: numbers[5], width: numbers[2], height: numbers[3])
        var each: MountedElement? = drawn ? self : nil
        while let view = each {
            let drawing = view.drawnTransform
            (frame.x, frame.y) = (frame.x + drawing.translationX, frame.y + drawing.translationY)
            // A sheet and a popover stand over what they are shown from, unmoved by it.
            each = view.type == .sheet || view.type == .popover ? nil : view.parent
        }
        return frame
    }

    /// Private sources use their native drag. Only an accepted lift within the original active surface can commit.
    func localDrop(_ input: HeardInput, in runtime: HostRuntime) -> Bool {
        guard case let .drag(phase, x, y, from) = input, let tree else { return false }
        if phase == .began {
            guard let target = localDropTarget, let scope = whole(ViewContract.localDragScope.token),
                  let pressed = frameInWindow(drawn: !native.pressStandsOverItsFrame),
                  let surface = target.frameInWindow(drawn: true) else { return false }
            tree.localDrag?.cancel(in: tree)
            let start = Point(x: pressed.x + from.x, y: pressed.y + from.y)
            let at = Point(x: start.x - surface.x, y: start.y - surface.y)
            tree.localDrag = LocalDropSession(source: self, target: target, scope: scope, start: start, at: at)
            ownDragBegan(carriesValue: true)
            runtime.performUserTransaction {
                send(.dragStarting, [], in: runtime)
                target.send(ZStackContract.localDropUpdated.token, MemberValues.encode(phase, at, target.layoutDirection), in: runtime)
            }
            return true
        }

        guard let session = tree.localDrag, session.source === self else { return false }
        guard let target = session.target, target === localDropTarget, target.isTarget,
              session.scope == whole(ViewContract.localDragScope.token),
              let frame = target.frameInWindow(drawn: true) else {
            session.cancel(in: tree)
            return true
        }
        let at = Point(x: session.start.x + x - frame.x, y: session.start.y + y - frame.y)
        session.at = at
        let size = Size(width: frame.width, height: frame.height)
        let inside = LocalDropAnswer.lands(at: at, onSurfaceOf: size)
        let step: GesturePhase = phase == .ended && !inside ? .cancelled : phase
        let event = ZStackContract.localDropUpdated.token
        let payload = MemberValues.encode(step, at, target.layoutDirection)
        if step == .ended || step == .cancelled {
            tree.localDrag = nil
            ownDragEnded()
            runtime.performUserTransaction {
                target.send(event, payload, in: runtime)
                send(.dragEnded, [], in: runtime)
            }
        } else {
            target.send(event, payload, in: runtime)
        }
        return true
    }
}
