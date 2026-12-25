// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What the user does to an element's native control, carried into the runtime alike on every host.
/// Design: docs/design/host/runtime.md#a-users-change
extension MountedElement {
    /// What the user's hand begins on a control: a click and a press - never its release, which ends what began.
    static let handBeginnings: Set<EventKey> = [.clicked, .pressed]

    /// An event the control raised, with what it carries, to the handler the tree listens with; a link chosen opens
    /// its address as a launched one opens; a field submitted whose return says Next hands the keyboard on
    /// (`NextField`).
    public func send(_ event: EventKey, _ values: [MemberValue], in runtime: HostRuntime) {
        // What a view that left tells late has no effect: no handler, no link opened, no focus moved.
        // Design: docs/design/host/tree.md#leaving
        guard lifecycle == .active else { return }
        if type == SplitDividerContract.nodeType, event == .isFocusedChanged, let focus = values.first?.bool {
            parent?.splitPresentation?.focus(focus, on: self)
        }
        // The hand begins nothing on a control no input reaches - a disabled branch's, one hidden since - whatever its toolkit
        // says; a release still ends a press begun before. What is chosen from an open menu (`chosen`) outlives what opened it.
        // Design: docs/design/host/runtime.md#a-disabled-branch
        let isChoice = event == .clicked && (type == .menuItem || type == .toolbarButton)
        guard !Self.handBeginnings.contains(event) || isTarget && (isChoice || isShownThroughout) else { return }
        // A button holding an address - a link - opens it before its click is heard.
        if event == .clicked, let address = ButtonForm.address(of: self) { runtime.toolkit?.open(link: address) }
        if let handler = handler(event) { runtime.dispatch(handler, payload: values) }
        if event == .submitted, let next = NextField.after(self) { runtime.toolkit?.focus(next) }
    }

    /// Tells every element this one holds that follows its focus - the sheet an arrangement keeps apart from its
    /// pages included - where the focus now is, where that changed since it was last told: `holds` saying whether
    /// the focus stands in an element's view, nil where it shows none, what a toolkit telling only that the focus
    /// moved asks, once the move has settled.
    /// Design: docs/design/host/runtime.md#the-focus
    public func reportFocus(in runtime: HostRuntime, holds: (MountedElement) -> Bool?) {
        guard lifecycle == .active else { return }
        if handler(.isFocusedChanged) != nil, let focused = holds(self), focused != reportedFocus {
            reportedFocus = focused
            send(.isFocusedChanged, [.bool(focused)], in: runtime)
        }
        reportFocusWithin(holds: holds)
        for child in held { child.reportFocus(in: runtime, holds: holds) }
    }

    /// Reports focus containment to the layouts in this window after a native focus change.
    /// Design: docs/design/host/runtime.md#the-focus
    public func reportLayoutFocus(holds: (MountedElement) -> Bool?) {
        guard lifecycle == .active else { return }
        reportFocusWithin(holds: holds)
        for child in held { child.reportLayoutFocus(holds: holds) }
    }

    private func reportFocusWithin(holds: (MountedElement) -> Bool?) {
        guard let handler = handler(LayoutElementContract.focusWithinChanged.token), let inside = holds(self),
              inside != reportedFocusWithin else { return }
        reportedFocusWithin = inside
        tree?.raise(handler, [.bool(inside)])
    }

    /// Reports whether a docked on-screen keyboard covers part of this window.
    public func reportOnScreenKeyboard(_ visible: Bool) {
        guard type == WindowContract.nodeType, lifecycle == .active, visible != reportedKeyboardVisible,
              let handler = handler(WindowContract.keyboardVisibilityChanged.token) else { return }
        reportedKeyboardVisible = visible
        tree?.raise(handler, [.bool(visible)])
    }

    /// A value the user changed: onto the state carrying it, then the event with it, where the element raises one.
    /// What the program writes reports nothing.
    public func reportUserChange(_ property: PropertyKey, _ event: EventKey?, _ value: MemberValue, in runtime: HostRuntime) {
        guard !ProgramWrite.isWriting else { return }
        carry(property, value, then: event, [value], in: runtime)
    }

    /// The user moved the scroller from `old` to `new`, as the display's frame saw it: onto its state, as one
    /// user's transaction. Where its offset is read by key the readings are told there, so a rest said after the
    /// move in the same frame is heard with the last reading taken.
    /// Design: docs/design/host/runtime.md#what-a-view-shows-read
    public func reportScrolled(from old: Point, to new: Point, in runtime: HostRuntime) {
        guard lifecycle == .active else { return }
        runtime.performUserTransaction {
            if old != new, let attachment = driven[.scrollOffset] {
                runtime.take([new.x, new.y], through: attachment)
            }
            if old != new, tree?.shownReads.reads(.scrollOffset, of: self) == true {
                runtime.displayCycle.tellReadings()
            }
        }
    }

    /// One value onto the state that carries it - a channel the host carries, else a report - then the event with
    /// what it carries, where there is one; with no handler, a turn renders what the state changed. A value no state took is the
    /// control's own: where it is read by key, the readings are told, since no frame comes to say it, and a turn
    /// works out what a reading wrote - a render, an engine following it. One the state refused, or never heard - a
    /// control still tied to what the state held before - is no event: the control goes back to what the state holds.
    /// Design: docs/design/host/runtime.md#what-a-view-shows-read
    func carry(
        _ property: PropertyKey, _ value: MemberValue, then event: EventKey?, _ payload: [MemberValue], in runtime: HostRuntime
    ) {
        guard lifecycle == .active else { return }
        var (reported, refused) = (false, false)
        if let carried = CarriedForm(carrying: value), let attachment = driven[property], attachment.direction != .out {
            let refusals = runtime.core.refusals(of: attachment.state)
            if case .lanes(let lanes) = carried, attachment.door == .animated {
                reported = runtime.take(lanes, through: attachment)
            } else {
                reported = runtime.report(carried, through: attachment)
            }
            refused = !reported || runtime.core.refusals(of: attachment.state) != refusals
        }

        if let event, let handler = handler(event), !refused {
            runtime.dispatch(handler, payload: payload)
        } else if reported {
            runtime.pump.turn()
        }
        if !reported, tree?.shownReads.reads(property, of: self) == true {
            runtime.displayCycle.tellReadings()
            runtime.pump.turnIfWanted()
        }
    }
}
