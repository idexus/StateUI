// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension NSPasteboard.PasteboardType {
    /// What a drag of a private value carries: nothing another view takes, in this process alone.
    static let localValue = NSPasteboard.PasteboardType("org.stateui.local-value")
}

/// A view's drag between views, as AppKit's own dragging session: once a press has moved past AppKit's distance, a
/// session carrying the view's words as a string, its picture the view as it shows - its source told as it starts
/// and as it ends, wherever it ended. A private value goes the same way, carrying nothing another view
/// takes, its way told as a press dragged.
/// Design: docs/design/platforms/appkit/input.md#a-drag-between-views
@MainActor
final class AppKitDragSource: NSPanGestureRecognizer, NSDraggingSource {
    /// The words a drag of the view carries.
    var words = ""

    /// Whether the view provides a value for its local drop surface.
    var carriesPart = false

    /// Where the drag of a part began, in the window, and in the view from its top left.
    private var began: (window: NSPoint, view: Point)?

    private let onHeard: (HeardInput) -> Void

    init(onHeard: @escaping (HeardInput) -> Void) {
        self.onHeard = onHeard
        super.init(target: nil, action: nil)
        target = self
        action = #selector(recognized)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitDragSource is created in code")
    }

    /// How far a press moves before it drags the view: a click whose hand moves a point stays the click of the
    /// control it is on, as the pan holds the press back until it fails.
    /// Design: docs/design/platforms/appkit/input.md#a-drag-between-views
    static let distance = DragRecognition.Distance.radius(4)

    /// Where the press went down in the window, until it moved past `distance`.
    private var pressedAt: NSPoint?

    override func mouseDown(with event: NSEvent) {
        pressedAt = event.locationInWindow
        super.mouseDown(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        if let pressedAt {
            let moved = Point(
                x: Double(event.locationInWindow.x - pressedAt.x), y: Double(event.locationInWindow.y - pressedAt.y))
            guard Self.distance.isPassed(by: moved) else { return }
            self.pressedAt = nil
        }
        super.mouseDragged(with: event)
    }

    /// Begins AppKit's dragging session of `item` from the view: a session runs its own loop until the system's
    /// mouse is let go, which a test - which has no such mouse - replaces.
    var startsSession: (NSView, NSDraggingItem, NSEvent, AppKitDragSource) -> Void = { view, item, event, source in
        view.beginDraggingSession(with: [item], event: event, source: source)
    }

    @objc private func recognized() {
        guard state == .began, let view, let event = NSApp.currentEvent else { return }
        let item: NSDraggingItem
        if carriesPart {
            item = NSDraggingItem(pasteboardWriter: Self.carriedPart())
            let now = location(in: nil), moved = translation(in: nil)
            partBegan(at: NSPoint(x: now.x - moved.x, y: now.y - moved.y))
        } else {
            item = NSDraggingItem(pasteboardWriter: words as NSString)
        }
        item.setDraggingFrame(view.bounds, contents: Self.picture(of: view))
        startsSession(view, item, event, self)
        // The session follows the press from here.
        isEnabled = false
        isEnabled = true
    }

    /// The view as its drag shows it: as it draws itself - or, where it stands on glass or a blur, which a picture
    /// of the view cannot hold, on the window's ground in that backdrop's outline, what it holds drawn over it.
    /// Design: docs/design/platforms/appkit/input.md#a-drag-between-views
    static func picture(of view: NSView) -> NSImage? {
        let bounds = view.bounds
        guard bounds.width > 0, bounds.height > 0 else { return nil }
        guard let backdrop = view.subviews.first(where: { $0 is AppKitBackdrop }) else { return drawn(view) }
        let radius = (backdrop as? NSGlassEffectView)?.cornerRadius ?? backdrop.layer?.cornerRadius ?? 0
        let parts = view.subviews.filter { !($0 is AppKitBackdrop) && !$0.isHidden }
            .compactMap { part in drawn(part).map { ($0, part.frame) } }
        let appearance = view.effectiveAppearance
        return NSImage(size: bounds.size, flipped: view.isFlipped) { _ in
            appearance.performAsCurrentDrawingAppearance {
                NSColor.windowBackgroundColor.setFill()
                NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
            }
            for (image, frame) in parts {
                image.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            }
            return true
        }
    }

    /// `view` as it draws itself, at its own size.
    private static func drawn(_ view: NSView) -> NSImage? {
        guard view.bounds.width > 0, view.bounds.height > 0,
              let drawn = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: drawn)
        let picture = NSImage(size: view.bounds.size)
        picture.addRepresentation(drawn)
        return picture
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext)
        -> NSDragOperation {
        guard carriesPart else { return .copy }
        return context == .withinApplication ? .move : []
    }

    func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) {
        if !carriesPart { started() }
    }

    func draggingSession(_ session: NSDraggingSession, movedTo screenPoint: NSPoint) {
        guard carriesPart, let window = view?.window else { return }
        partMoved(to: window.convertPoint(fromScreen: screenPoint))
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        sessionEnded(at: screenPoint, operation: operation)
    }

    /// The dragging session ended at a point of the screen, with what the drop under it made of it.
    func sessionEnded(at screenPoint: NSPoint, operation: NSDragOperation) {
        guard carriesPart else { return ended() }
        // Its page covered meanwhile, the view stands in no window, nor does its surface.
        guard let window = view?.window else { return partEnded(at: began?.window ?? .zero, phase: .cancelled) }
        // A drop the surface refused ends with no operation, as an Escape does: only a mouse-up over the part's own
        // surface is the user letting go there. Design: docs/design/platforms/appkit/input.md#a-refused-drop-let-go
        let released = NSApp.currentEvent?.type == .leftMouseUp && isOverItsSurface(screenPoint, in: window)
        partEnded(at: window.convertPoint(fromScreen: screenPoint),
                  phase: LocalDropAnswer.end(dropped: !operation.isEmpty, released: released))
    }

    /// A native drag from one of the surface's descendants, in this application.
    static func operation(_ info: any NSDraggingInfo, in surface: NSView) -> NSDragOperation {
        operation(of: info.draggingSource as? AppKitDragSource, in: surface)
    }

    /// The operation a drag of `source`'s part is: a move over the surface owning it (`owner`), else none - a surface
    /// around the owner, or one of another scope, owns nothing of it.
    static func operation(of source: AppKitDragSource?, in surface: NSView) -> NSDragOperation {
        guard let source, source.carriesPart, let owner = source.owner(), owner === surface else { return [] }
        return .move
    }

    /// The view of the surface the part belongs to, as the host layer says (`localDropTarget`); nil for none.
    var owner: () -> NSView? = { nil }

    /// What a part's drag carries: its kind alone, which no other view takes.
    static func carriedPart() -> NSPasteboardItem {
        let carried = NSPasteboardItem()
        carried.setString("", forType: .localValue)
        return carried
    }

    /// A part's drag began at `start`, in the window.
    func partBegan(at start: NSPoint) {
        guard let view else { return }
        began = (start, view.topLeft(view.convert(start, from: nil)))
        dragged(.began, x: 0, y: 0, from: began?.view ?? .zero)
    }

    /// A part's drag stands at `now`, in the window.
    func partMoved(to now: NSPoint) {
        guard let began else { return }
        dragged(.changed, x: Double(now.x - began.window.x), y: Double(began.window.y - now.y), from: began.view)
    }

    /// A part's drag ended at `now`, in the window, at `phase`: let go, the point decides where it lands
    /// (`LocalDropAnswer.end`); cancelled, or taken away, nothing lands.
    func partEnded(at now: NSPoint, phase: GesturePhase) {
        guard let began else { return }
        self.began = nil
        dragged(phase, x: Double(now.x - began.window.x), y: Double(began.window.y - now.y), from: began.view)
    }

    /// The window standing in front at a point of the screen - another application's, or another of this one's,
    /// covers the part's own; a test, whose windows the screen may not show, names its own.
    static var windowInFront: (NSPoint) -> Int = { NSWindow.windowNumber(at: $0, belowWindowWithWindowNumber: 0) }

    /// Whether `screenPoint` stands over the part's own surface: its window in front there, and the nearest surface
    /// under the point the one holding the part.
    func isOverItsSurface(_ screenPoint: NSPoint, in window: NSWindow) -> Bool {
        guard Self.windowInFront(screenPoint) == window.windowNumber, view != nil, let content = window.contentView,
              let superview = content.superview else { return false }
        var under = content.hitTest(superview.convert(window.convertPoint(fromScreen: screenPoint), from: nil))
        while let each = under {
            if let surface = each as? AppKitZStackView, surface.takesLocalValues { return surface === owner() }
            under = each.superview
        }
        return false
    }

    /// A part's drag at `phase`, `x` across and `y` down from where it began, `from`, in the view's points.
    func dragged(_ phase: GesturePhase, x: Double, y: Double, from: Point) {
        onHeard(.drag(phase, x: x, y: y, from: from))
    }

    /// The drag of the view started.
    func started() {
        onHeard(.dragStarted)
    }

    /// The drag of the view ended, wherever it ended.
    func ended() {
        onHeard(.dragEnded)
    }
}
#endif
