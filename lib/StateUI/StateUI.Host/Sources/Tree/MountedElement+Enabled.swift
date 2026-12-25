// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A view the tree disables takes no input, and neither does anything standing in it - the same on every host.
/// Design: docs/design/host/runtime.md#a-disabled-branch
extension MountedElement {
    /// Whether the user's hand reaches the element: neither it nor any element holding it says `isEnabled(false)`.
    public var isEffectivelyEnabled: Bool {
        !measuringOnly && value(.isEnabled)?.bool != false && parent?.isEffectivelyEnabled != false
    }

    /// Whether this branch can receive a new action in the front layer of its window.
    public var acceptsAction: Bool { lifecycle == .active && standsInSight && isEffectivelyEnabled }

    /// Whether contact can begin here, before testing the point against the native layout.
    public var acceptsContact: Bool { isEffectivelyEnabled && isUnderTheHand }

    /// Whether a hand meets the view, one that is disabled too: in sight, drawn at a size, nothing around it ignoring input.
    public var isUnderTheHand: Bool {
        guard lifecycle == .active, standsInSight, isDrawnAtASize else { return false }
        var ancestor: MountedElement? = self
        while let view = ancestor {
            if view.ignoresInput { return false }
            ancestor = view.drawnIn
        }
        return true
    }

    /// What this element is drawn in: its parent, but for what stands elsewhere whatever view declared it - a sheet, a popover or a
    /// bar's group in none, an overlay over the page.
    private var drawnIn: MountedElement? {
        type == .sheet || type == .popover || type == .toolbarGroup && !standsInAToolbar ? nil : standsOn
    }

    /// Whether neither the view nor anything it is drawn in is hidden - a bar's group by the bars its window shows.
    var isShownThroughout: Bool { isShown(inAShutPanel: true) }

    /// Whether a hand can be on the view: shown throughout, and in no panel its split shut to nothing.
    var isInReach: Bool { isShown(inAShutPanel: false) }

    /// `inAShutPanel`: whether a panel shut to nothing, as its split was last laid out, still counts as showing what it holds.
    private func isShown(inAShutPanel: Bool) -> Bool {
        guard standsShown else { return false }
        if type == .toolbarGroup, !standsInAToolbar, let window = enclosing(type: .window) {
            return window.groupsOnShownBars.contains(ObjectIdentifier(self))
        }
        guard let holder = drawnIn else { return true }
        return (inAShutPanel || holder.splitPresentation?.shuts(id) != true) && holder.isShown(inAShutPanel: inAShutPanel)
    }

    /// Whether the view is drawn at a size: its own scale and the scale of every element holding it are numbers
    /// other than nought. One drawn at none is under no hand.
    /// Design: docs/design/host/runtime.md#a-view-drawn-at-no-size
    var isDrawnAtASize: Bool {
        let scale = number(.scale) ?? 1
        let (across, down) = (scale * (number(.scaleX) ?? 1), scale * (number(.scaleY) ?? 1))
        return across.isFinite && down.isFinite && across != 0 && down != 0 && drawnIn?.isDrawnAtASize != false
    }

    /// Whether the user's input may begin on the view: enabled, and drawn at a size.
    var isTarget: Bool { isEffectivelyEnabled && isDrawnAtASize }

    /// `property` as the element's view presents it: its own value - but `isEnabled` false in a disabled branch,
    /// `isRefreshEnabled` true where the element hears the pull and says nothing of it and false where it is
    /// disabled, `ignoresInput` true while it fades out, and no picture on a button or a toggle standing content.
    public func presented(_ property: PropertyKey) -> MemberValue? {
        switch property {
        case .isEnabled where measuringOnly || parent?.isEffectivelyEnabled == false: .bool(false)
        case .isVisible where measuringOnly: .bool(false)
        case .ignoresInput where measuringOnly: .bool(true)
        case .isRefreshEnabled: isEffectivelyEnabled ? offeredRefresh : offeredRefresh.map { _ in .bool(false) }
        case .ignoresInput where isFadingOut: .bool(true)
        // A control standing content in place of its words and picture presents no picture of its own.
        // Design: docs/design/host/tree.md#a-controls-content
        case .icon where standsContent, .offIcon where standsContent: nil
        default: value(property)
        }
    }

    /// Whether a button or a toggle stands content in place of its words and picture.
    private var standsContent: Bool {
        showsContent && (type == .button || type == .toggle)
    }

    /// The branch's enablement turned: every element in it presents again what follows its enablement.
    func enablementTurned() {
        cancelUnownedDrag()
        for child in children + slots {
            child.native.applied(changed: child.followingEnablement, wasDescribed: true)
            child.enablementTurned()
        }
    }

    /// What the element presents as its enablement turns: its `isEnabled`, and the pull it offers - none while it
    /// is disabled.
    var followingEnablement: Set<PropertyKey> {
        offeredRefresh == nil ? [.isEnabled] : [.isEnabled, .isRefreshEnabled]
    }
}
