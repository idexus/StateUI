// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One coherent layout snapshot, in coordinates local to the observing ancestor.
public struct FrameSet<Key: Hashable>: Equatable {
    /// Increases when the contents or visibility of this set change.
    public let revision: UInt64
    let frames: [Key: Rect]
    let clipped: [Key: Rect]

    let viewport: HostScrollViewport?

    /// The requested content offset for a descendant marked with `frameKey`. Collect on the ScrollView.
    /// Horizontal start and end follow the scroll view's reading direction.
    /// The default moves as little as possible. An inset leaves space inside the usable edges.
    /// Returns nil for a missing or duplicate key, an unusable inset or a different kind of owner.
    /// The scroller limits a write to its current reach. Use the latest snapshot after a resize.
    public func scrollOffset(for key: Key, alignment: ScrollAlignment = .nearest, inset: Double = 0) -> Point? {
        guard let frame = frames[key] else { return nil }
        return viewport?.destination(for: frame, alignment: alignment, inset: inset)
    }

    /// The complete layout rectangle, even when clipped.
    public subscript(_ key: Key) -> Rect? { frames[key] }

    /// The positive intersection with the owner and intermediate clipping ancestors.
    public func visible(_ key: Key) -> Rect? { clipped[key] }

    /// Whether a point in the owner's coordinates lies in the visible part of a keyed view.
    public func contains(_ point: Point, in key: Key) -> Bool {
        guard let rect = clipped[key] else { return false }
        return point.x >= rect.x && point.x < rect.x + rect.width
            && point.y >= rect.y && point.y < rect.y + rect.height
    }
}

extension FrameSet: Sendable where Key: Sendable {}

extension View {
    /// Labels this view's frame for the nearest ancestor collecting this key type.
    /// This does not change the view's identity.
    public func frameKey<Key: Hashable>(_ key: Key) -> Modified {
        modified { node in
            var request = node.frameRequest ?? HostFrameRequest()
            request.key = AnyHashable(key)
            request.kind = ObjectIdentifier(Key.self)
            node.frameRequest = request
        }
    }

    /// Reports changed descendant rectangles together after layout. Duplicate keys are excluded.
    public func onFramesChanged<Key: Hashable>(
        for type: Key.Type, _ handler: @escaping @MainActor (FrameSet<Key>) -> Void
    ) -> Modified {
        modified { node in
            var request = node.frameRequest ?? HostFrameRequest()
            request.collects = ObjectIdentifier(type)
            request.deliver = { revision, frames, clipped, viewport in
                var all: [Key: Rect] = [:]
                var visible: [Key: Rect] = [:]
                for (id, rect) in frames {
                    guard let key = id.base as? Key else { continue }
                    all[key] = rect
                    visible[key] = clipped[id]
                }
                handler(FrameSet(revision: revision, frames: all, clipped: visible, viewport: viewport))
            }
            node.frameRequest = request
        }
    }
}
