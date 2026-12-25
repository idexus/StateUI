// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What the user does: clicks, reported values, gestures, scrolling and frame reports.
extension AppKitElement {
    /// AppKit converts a point by frames alone, a layer's drawing left out.
    var pressStandsOverItsFrame: Bool { true }

    /// A menu's entry or a bar's item chosen (`MountedElement.chosen`).
    @objc func clicked(_ sender: Any?) {
        guard let host else { return }
        element.chosen(in: host.runtime)
    }

    /// A row of a picker's group chosen (`MountedElement.chosen(_:in:)`).
    @objc func optionChosen(_ sender: NSMenuItem) {
        guard let host, let option = sender.representedObject as? MenuOption else { return }
        element.chosen(option, in: host.runtime)
    }

    /// The item showing `option`'s row: its value's own, while the value is among the options.
    func optionItem(_ option: MenuOption) -> NSMenuItem {
        if option.index == 0 {
            let standing = Set(element.optionNumbers)
            platformOptionItems = platformOptionItems.filter { standing.contains($0.key) }
        }
        if let item = platformOptionItems[option.number] { return item }
        let item = NSMenuItem()
        platformOptionItems[option.number] = item
        return item
    }

    /// A value the user changed in the view.
    func report(_ property: PropertyKey, _ event: EventKey?, _ value: MemberValue) {
        guard let host else { return }
        element.reportUserChange(property, event, value, in: host.runtime)
    }

    /// What a recognizer heard, turned into the element's events by the host layer's rule; whether the element
    /// took it.
    @discardableResult
    func hear(_ heard: HeardInput) -> Bool {
        guard let host else { return false }
        return element.hear(heard, in: host.runtime)
    }

    /// The user moved the scroller from `old` to `new`, as the display's frame saw it.
    func scrolled(from old: NSPoint, to new: NSPoint) {
        guard let host else { return }
        element.reportScrolled(
            from: Point(x: Double(old.x), y: Double(old.y)), to: Point(x: Double(new.x), y: Double(new.y)),
            in: host.runtime)
    }

    func scrollStopped() {
        send(.scrollStopped, [])
    }

    /// An event the view raised, with what it carries.
    func send(_ event: EventKey, _ values: [MemberValue]) {
        guard let host else { return }
        element.send(event, values, in: host.runtime)
    }

    /// Follows where the view stands while the tree reads it (`MountedElement.readsOwnFrame`): the host layer asks
    /// the view on the display's frames after anything moved, and the view's ancestors are watched for moving.
    /// Design: docs/design/platforms/appkit/input.md#where-a-view-stands
    func viewFrameReadersChanged() {
        guard view != nil, let host else { return }
        let reads = element.readsOwnFrame
        host.runtime.frames.follow(self, of: element, reads: reads)

        if !reads {
            if observesFrame {
                NotificationCenter.default.removeObserver(
                    self, name: NSView.frameDidChangeNotification, object: nil)
                NotificationCenter.default.removeObserver(
                    self, name: NSView.boundsDidChangeNotification, object: nil)
                frameObservedViews.removeAll(keepingCapacity: true)
                observesFrame = false
            }
            return
        }

        observesFrame = true
        refreshFrameObservationChain()
        host.runtime.frames.laidOut()
    }

    /// A stationary child's window-space origin changes when an ancestor moves
    /// or a clip view scrolls. Observe the current native chain and rebuild it
    /// after reparenting instead of treating the child's frame as sufficient.
    func refreshFrameObservationChain() {
        guard observesFrame, let view else { return }
        var chain: [NSView] = []
        var current: NSView? = view

        while let candidate = current {
            chain.append(candidate)
            if candidate === view.window?.contentView { break }
            current = candidate.superview
        }

        let unchanged = chain.count == frameObservedViews.count
            && zip(chain, frameObservedViews).allSatisfy { $0 === $1 }
        guard !unchanged else { return }

        NotificationCenter.default.removeObserver(
            self, name: NSView.frameDidChangeNotification, object: nil)
        NotificationCenter.default.removeObserver(
            self, name: NSView.boundsDidChangeNotification, object: nil)
        frameObservedViews = chain

        for observed in chain {
            observed.postsFrameChangedNotifications = true
            observed.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(frameDidChange(_:)),
                name: NSView.frameDidChangeNotification,
                object: observed)
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(frameDidChange(_:)),
                name: NSView.boundsDidChangeNotification,
                object: observed)
        }
    }

    /// Installs the recognizers for what the element asks to hear (`MountedElement.hearing`) and for a drag of it
    /// between views (`MountedElement.dragAndDropOffer`), and takes away those it no longer does.
    /// Design: docs/design/platforms/appkit/input.md#what-the-user-does
    func configureGestures() {
        guard let view else { return }
        let hearing = element.hearing
        let heard: (HeardInput) -> Void = { [weak self] input in self?.hear(input) }

        tapRecognizer = installed(tapRecognizer, hearing.contains(.taps), on: view) { AppKitTapRecognizer(onHeard: heard) }
        tapRecognizer?.countsRuns = element.countsTapRuns
        // A press is told for a tap's sake, or for the view's own press, which no tap comes of.
        pressRecognizer = installed(pressRecognizer, !hearing.isDisjoint(with: [.taps, .presses]), on: view) {
            AppKitPressRecognizer(onHeard: heard)
        }
        (view as? AppKitPanelView)?.pressAction = hearing.contains(.taps)
            ? { [weak self] in self?.hear(.tap(run: 0)) }
            : nil
        longPressRecognizer = installed(longPressRecognizer, hearing.contains(.longPresses), on: view) {
            AppKitLongPressRecognizer(onHeard: heard)
        }
        longPressRecognizer?.wait(element.longPressDuration)
        // A private value is dragged as AppKit's own drag and drop, its picture following the hand.
        let carried = element.carriesLocalValue
        panRecognizer = installed(panRecognizer, hearing.contains(.drags) && !carried, on: view) {
            AppKitPanRecognizer(onHeard: heard)
        }
        pinchRecognizer = installed(pinchRecognizer, hearing.contains(.pinches), on: view) {
            AppKitPinchRecognizer(onHeard: heard)
        }
        rotationRecognizer = installed(rotationRecognizer, hearing.contains(.rotations), on: view) {
            AppKitRotationRecognizer(onHeard: heard)
        }
        mirroredRecognizer = installed(mirroredRecognizer, element.hearsMirroredFingers, on: view) {
            AppKitMirroredRecognizer(onHeard: heard)
        }
        configureHand(hearing.contains(.hand), on: view, heard: heard)

        let offered = element.dragAndDropOffer
        dragSource = installed(dragSource, offered.words != nil || carried, on: view) { AppKitDragSource(onHeard: heard) }
        dragSource?.words = offered.words ?? ""
        dragSource?.carriesPart = carried
        // The surface owning the part is the host layer's to say: the one its source offers it to, no surface around.
        dragSource?.owner = { [weak self] in (self?.element.localDropTarget?.native as? AppKitElement)?.view }

        if hearing.contains(.pointer) {
            let recognizer = pointerRecognizer ?? AppKitPointerRecognizer(onHeard: heard)
            pointerRecognizer = recognizer
            recognizer.install(on: view)
        } else if let recognizer = pointerRecognizer {
            recognizer.detach()
            pointerRecognizer = nil
        }
    }

    /// The hand over a view whose interaction moves a value - a pointer dragged, a trackpad, a wheel - where
    /// `wanted`.
    private func configureHand(_ wanted: Bool, on view: NSView, heard: @escaping (HeardInput) -> Void) {
        guard wanted else {
            if let reader = handReader { view.removeGestureRecognizer(reader.dragging) }
            AppKitHandScroll.hear(nil, on: view)
            handReader = nil
            return
        }
        guard handReader == nil else { return }

        let reader = AppKitHandReader(
            taking: { [weak self] input in self?.hear(input) ?? false },
            takesFirst: { [weak self] first in
                self?.element.takesHand(first: first) ?? true
            })
        reader.dragging.handSpace = { [weak self] in (self?.element.handSpace?.native as? AppKitElement)?.view }
        view.addGestureRecognizer(reader.dragging)
        AppKitHandScroll.hear(reader, on: view)
        handReader = reader
    }

    /// `standing`, kept where `wanted` - made by `make` where there is none - on `view`; nil, taken off, where not.
    private func installed<Recognizer: NSGestureRecognizer>(
        _ standing: Recognizer?, _ wanted: Bool, on view: NSView, make: () -> Recognizer
    ) -> Recognizer? {
        guard wanted else {
            if let standing { view.removeGestureRecognizer(standing) }
            return nil
        }
        if let standing { return standing }
        let made = make()
        view.addGestureRecognizer(made)
        return made
    }

    /// The view or one of its ancestors moved: whoever reads a frame says it on the display's next frame.
    @objc func frameDidChange(_ notification: Notification) {
        refreshFrameObservationChain()
        host?.runtime.frames.laidOut()
    }

    /// Where the view stands now, as a frame report says it: in its parent, in its window, and from the window's
    /// content clear of its chrome - each from the top left; nil for a view in no window, or one no layout placed yet:
    /// StateUI's, or AppKit's giving it a size.
    /// Design: docs/design/platforms/appkit/input.md#where-a-view-stands
    func frameNumbers() -> [Double]? {
        guard let view, let content = view.window?.contentView,
              MountedElement.isLaidOut(placed: isPlaced, width: view.frame.width, height: view.frame.height)
        else { return nil }

        let parentFrame = topLeftFrame(view.frame, in: view.superview)
        let windowFrame = topLeftFrame(view.convert(view.bounds, to: content), in: content)
        // The space was said in the window's content or a pane; a view in neither stands in its window's own.
        let safeArea = element.safeAreaCorner { _ in
            var room = view.superview
            while let each = room, !(each is AppKitBarredRoom) { room = each.superview }
            return room.map { corner(of: $0.convert($0.bounds, to: content), in: content) }
        } ?? corner(of: content.safeAreaRect, in: content)
        return element.frameInSplit(MountedElement.frameNumbers(
            place: parentFrame.placed,
            corner: Point(x: Double(windowFrame.minX), y: Double(windowFrame.minY)),
            content: safeArea))
    }

    private func corner(of rect: NSRect, in content: NSView) -> Point {
        let frame = topLeftFrame(rect, in: content)
        return Point(x: Double(frame.minX), y: Double(frame.minY))
    }

    func topLeftFrame(_ frame: NSRect, in parent: NSView?) -> NSRect {
        guard let parent, !parent.isFlipped else { return frame }
        return NSRect(
            x: frame.minX,
            y: parent.bounds.height - frame.maxY,
            width: frame.width,
            height: frame.height)
    }
}

extension AppKitElement: ViewFrameReporter {
    /// Says where the element stands, where that changed (`MountedElement.reportFrame`).
    func reportFrame() {
        guard let host, let numbers = frameNumbers() else { return }
        element.reportFrame(numbers, in: host.runtime)
        // A Mac sidebar stands beside the detail alone.
        if view is AppKitSidebarView { element.reportSidebarOverlays(false, in: host.runtime) }
    }
}

/// A menu that enables its items by asking - the menu bar's - asks the element an item tells when chosen.
extension AppKitElement: NSMenuItemValidation {
    /// Whether the item can be chosen: as the tree says, out of reach in a disabled branch.
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        element.isEffectivelyEnabled
    }
}
#endif
