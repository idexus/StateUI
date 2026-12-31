// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a window element asks its host to show, as it changes, the same on every host: the arrangement of pages
/// among its children, its sheets, what it lays over them, its frame, its bounds, its traits and whether its scene
/// hides it - each said where it changed - while the page the user sees hears it is shown, and the window that it was
/// made.
/// Design: docs/design/host/tree.md#a-window-shown
@_spi(Host) @MainActor public final class ShownWindow {
    /// What changed of a window since it was last shown.
    public struct Changes {
        /// The arrangement shown before, and the one shown now; nil where it is the same.
        public var arrangement: (previous: MountedElement?, shown: MountedElement?)?

        /// The pages its views present as sheets, the last on top, where they changed.
        public var sheets: [MountedElement]?

        /// What the window lays over its pages, under its sheets, where that changed: each layer, the first lowest.
        public var overlays: [MountedElement]?

        /// What each sheet lays over itself, in the sheets' order, where any of it changed: each layer, the first
        /// lowest.
        public var sheetOverlays: [(sheet: MountedElement, overlays: [MountedElement])]?

        /// The place and size the tree changed, each alone; nil where it changed none.
        public var frame: WindowFrameRequest?

        /// The least and greatest size, where they changed - the first time whatever they are.
        public var sizeLimits: WindowSizeLimits?

        /// What the window is - its buttons, its backdrop, whether it floats - where that changed, the first time
        /// whatever it is.
        public var traits: WindowTraits?

        /// Whether its scene hides it, where that changed - the first time whatever it is.
        public var hidden: Bool?
    }

    /// The arrangement of pages shown.
    public private(set) var arrangement: MountedElement?

    /// The pages shown as sheets over it, the last on top.
    public private(set) var sheets: [MountedElement] = []

    /// What is laid over the pages, under the sheets, each layer an overlay element, the first lowest.
    public private(set) var overlays: [MountedElement] = []

    /// What each sheet lays over itself, in the sheets' order.
    public private(set) var sheetOverlays: [(sheet: MountedElement, overlays: [MountedElement])] = []

    /// The page the user sees on top: the top sheet's, else the arrangement's.
    public var frontPage: MountedElement? { (sheets.last ?? arrangement)?.visiblePage }
    private weak var created: MountedElement?
    private var requested = WindowFrameRequest()
    private var sizeLimits: WindowSizeLimits?
    private var traits: WindowTraits?
    private var hidden: Bool?

    /// Nothing shown yet.
    public init() {}

    /// What `window` asks to show that changed since it was last shown, standing in `lifecycle`. The page the user
    /// sees - the top sheet, else the arrangement - hears it is shown, the one before it that it is not, and then a
    /// window new here hears it was made: all in their turn, told before the host shows the window, and so before it
    /// comes to the front.
    public func show(_ window: MountedElement, in sessionPhases: SessionPhases) -> Changes {
        var changes = Changes()
        let previousVisible = sheets.last ?? arrangement
        let hadSheets = !sheets.isEmpty

        // The window's page, and over it the pages its views present as sheets, in the order they showed.
        // Design: docs/design/host/tree.md#a-window-shown
        let arrangement = window.arrangedChildren.first { NodeType.pageTypes.contains($0.type) }
        if arrangement !== self.arrangement {
            changes.arrangement = (self.arrangement, arrangement)
            self.arrangement = arrangement
        }
        let sheets = window.tree?.presentedSheets(in: window) ?? []
        if !sheets.elementsEqual(self.sheets, by: ===) {
            changes.sheets = sheets
            self.sheets = sheets
        }
        let overlays = Self.overlays(along: arrangement) + window.children.filter { $0.type == .overlay }
        if !overlays.elementsEqual(self.overlays, by: ===) {
            changes.overlays = overlays
            self.overlays = overlays
        }
        let sheetOverlays = sheets.map { (sheet: $0, overlays: Self.overlays(along: $0)) }
        if !sheetOverlays.elementsEqual(self.sheetOverlays, by: { $0.sheet === $1.sheet
            && $0.overlays.elementsEqual($1.overlays, by: ===) })
        {
            changes.sheetOverlays = sheetOverlays
            self.sheetOverlays = sheetOverlays
        }
        let requested = WindowFrameRequest(of: window)
        let frame = requested.changes(since: self.requested)
        self.requested = requested
        if !frame.isEmpty { changes.frame = frame }
        let sizeLimits = WindowSizeLimits(of: window)
        if sizeLimits != self.sizeLimits {
            changes.sizeLimits = sizeLimits
            self.sizeLimits = sizeLimits
        }
        let traits = WindowTraits(of: window, in: sessionPhases)
        if traits != self.traits {
            changes.traits = traits
            self.traits = traits
        }
        let hidden = sessionPhases.isHiddenByScene(window)
        if hidden != self.hidden {
            changes.hidden = hidden
            self.hidden = hidden
        }

        if sheets.contains(where: \.losesItsItemsInASheet) { Complaints.say(ChromeActions.sheetWithNoBarWords) }

        let visible = sheets.last ?? arrangement
        if visible !== previousVisible {
            let reason: PagePresentationReason = hadSheets || !sheets.isEmpty ? .navigation : .window
            previousVisible?.setPagePresented(false, reason: reason)
            visible?.setPagePresented(true, reason: reason)
        }
        if window !== created {
            created = window
            window.tellPhase(.created)
        }
        return changes
    }

    /// The way back the window offers: the top sheet's own stack, else the top sheet going, else the stack of the
    /// arrangement; nil where there is none.
    /// Design: docs/design/host/pages.md#the-way-back
    public var backNavigation: BackNavigation? {
        if let top = sheets.last {
            return top.visibleBackStack.map(BackNavigation.pop) ?? .dismissSheets([top])
        }
        return arrangement?.visibleBackStack.map(BackNavigation.pop)
    }

    /// Whether a system's Back is taken and goes nowhere: with no sheet, the page pushed on top keeps no way back -
    /// its user finishes it, and does not leave the application by it.
    /// Design: docs/design/host/pages.md#the-way-back
    public var holdsBack: Bool { sheets.isEmpty && arrangement?.refusesItsWayBack == true }

    /// The layers declared along the path to the page `shown` shows - an arrangement's, a sheet's - the outer under
    /// the inner, the first lowest.
    /// Design: docs/design/host/pages.md#the-overlays-of-a-window
    private static func overlays(along shown: MountedElement?) -> [MountedElement] {
        shown?.visiblePage?.declared(.overlay).map(\.element) ?? []
    }

    /// Whether a window lays `overlay` over anything: its own, or one declared along the page the window or the overlay's sheet
    /// shows - none declared where no window looks, in a popover or a list's row.
    static func shows(_ overlay: MountedElement) -> Bool {
        guard let window = overlay.enclosing(type: .window) else { return false }
        if overlay.parent === window { return true }
        let shown = overlay.enclosing(type: .sheet)?.children.first?.placed
            ?? window.arrangedChildren.first { NodeType.pageTypes.contains($0.type) }
        return overlays(along: shown).contains { $0 === overlay }
    }
}
