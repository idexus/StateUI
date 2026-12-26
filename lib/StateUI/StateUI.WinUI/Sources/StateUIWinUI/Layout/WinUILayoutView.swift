// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A StateUI layout over the relay's panel: WinUI asks it to measure and arrange, and the host layer's arithmetic answers.
/// Design: docs/design/platforms/winui/layout.md#a-layout-is-a-panel
@MainActor
class WinUILayoutView: WinUIView {
    /// The sizes measured in the pass under way, by the width offered.
    let measurements = MeasurementCache()

    /// The children, in order.
    private(set) var items: [WinUILayoutChild] = []

    /// The direction the children are laid out in, the element's; a turn lays them out again.
    var direction = LayoutDirection.leftToRight {
        didSet { if direction != oldValue { invalidateMeasurements() } }
    }

    /// The layout's own box: what fills it, its outline, its shape and whether it cuts what it shows.
    struct Box: Equatable {
        var fill: MemberValue?
        var stroke: MemberValue?
        var width: Double?
        var shape: MemberValue?
        var clips = false
    }

    /// The box as the element says it.
    private(set) var box = Box()

    /// The shape drawn behind the children; nil while the box paints nothing.
    private(set) var boxView: WinUIBoxView?

    /// The cut last written, over the size it was written at.
    private var cut: (outline: BoxShape, width: Double, height: Double)?

    /// The elements the panel holds, in the order it draws them, back to front.
    private var held: [WinUIView] = []
    private var heldBox: WinUIBoxView?

    /// The views of children kept as they leave: held after the items', and laid out by nobody; whether they
    /// changed since the panel last held its children.
    /// Design: docs/design/platforms/winui/layout.md#a-view-kept-as-it-leaves
    private(set) var leaving: [WinUIView] = []
    private var keptChanged = false

    /// The mounts of the views kept as they leave, in their order, and of every view the panel presents, in the
    /// order they stand.
    private(set) var keptMounts: [UInt64] = []
    private(set) var presented: [UInt64] = []

    init() {
        super.init { number in stateui_winui_panel_make(number) }
    }

    /// Says the views of children kept as they leave, before the items are set: the panel holds them on, after
    /// its items' views, and lets go of one kept no more.
    /// Design: docs/design/platforms/winui/layout.md#a-view-kept-as-it-leaves
    func keep(_ leaving: [(mount: UInt64, view: WinUIView)], presented: [UInt64]) {
        (keptMounts, self.presented) = (leaving.map(\.mount), presented)
        let views = leaving.map(\.view)
        guard views.count != self.leaving.count || !zip(views, self.leaving).allSatisfy({ $0 === $1 })
        else { return }

        self.leaving = views
        keptChanged = true
    }

    /// Puts `items` in the panel, in order, where they differ from the children it holds; whether they did.
    @discardableResult
    func setItems(_ items: [WinUILayoutChild]) -> Bool {
        let changed = items.count != self.items.count
            || !zip(items, self.items).allSatisfy({ $0.arranges(like: $1) })
        guard changed || keptChanged else { return false }

        keptChanged = false
        if changed {
            self.items = items
            for item in items { item.view.placingLayout = self }
        }
        holdChildren()
        if changed { invalidateMeasurements() }
        return changed
    }

    /// The views the panel holds, in the order it draws them: every child's, unless a layout shows fewer.
    func heldViews() -> [WinUIView] {
        items.map(\.view)
    }

    /// Holds the views this layout shows now, under the title heading it where a page or a tab view is headed,
    /// and after them those kept as they leave.
    func holdChildren() {
        let own = heldViews()
        setChildren((heading?.views ?? []) + own + leaving.filter { kept in !own.contains { $0 === kept } })
    }

    /// The title heading the page or tab view this layout is; nil for none.
    private(set) var heading: WinUIPageHeading?

    /// Heads the page or tab view with `title`, its content under it; nil takes the heading away.
    /// Design: docs/design/platforms/winui/pages.md#a-pages-heading
    func setHeading(_ title: String?) {
        guard title != heading?.view.text else { return }
        if let title, let heading {
            heading.view.setText(title)
        } else {
            heading = title.map(WinUIPageHeading.init)
            holdChildren()
        }
        invalidateMeasurements()
    }

    /// XAML requires a child to leave its old panel before another panel inserts it.
    func releaseForTransfer(_ view: WinUIView) {
        guard held.contains(where: { $0 === view }) else { return }
        setChildren(held.filter { $0 !== view })
        view.placingLayout = nil
    }

    /// Holds `views` in the panel in this order, the one it draws them in, over the box.
    func setChildren(_ views: [WinUIView]) {
        guard boxView !== heldBox || views.count != held.count || !zip(views, held).allSatisfy({ $0 === $1 })
        else { return }

        let handles: [StateUIObjectRef?] = (boxView.map { [$0.handle] } ?? []) + views.map(\.handle)
        stateui_winui_panel_set_children(handle, handles, Int32(handles.count))
        held = views
        heldBox = boxView
    }

    /// What fills the box: a color or a brush; nil for nothing.
    override func setBackground(_ value: MemberValue?) {
        box.fill = value
        paintBox()
    }

    /// The box's outline, its shape, and whether it cuts what the layout shows to that shape.
    func setOutline(stroke: MemberValue?, width: Double?, shape: MemberValue?, clips: Bool) {
        box.stroke = stroke
        box.width = width
        box.shape = shape
        box.clips = clips
        paintBox()
    }

    /// The box behind the children is hit as the layout's empty space is: said to let a press through, it is not.
    override func emptySpaceChanged() {
        boxView?.setIgnoresInput(letsEmptySpaceThrough)
    }

    /// Paints the box behind the children, made, remade for another outline, or let go of, and asks for an
    /// arrangement to place it and its cut.
    /// Design: docs/design/platforms/winui/drawing.md#a-box-and-its-brush
    private func paintBox() {
        let outline = BoxArithmetic.outline(box.shape)
        let fill = WinUIBrush(box.fill)
        let stroke = WinUIBrush(box.stroke)
        let width = BoxArithmetic.outlineWidth(stroke: box.stroke, width: box.width)

        if fill == .none, stroke == .none || width == 0 {
            boxView = nil
        } else {
            let ellipse = outline == .ellipse
            if boxView?.isEllipse != ellipse {
                boxView = WinUIBoxView(ellipse: ellipse)
                boxView?.setIgnoresInput(letsEmptySpaceThrough)
            }
            boxView?.paint(outline: outline, fill: fill, stroke: stroke, width: width)
        }
        setChildren(held)
        invalidateArrange()
    }

    /// Asks WinUI to arrange the children again: a place in the air lands in the pass it asks for.
    func invalidateArrange() {
        stateui_winui_invalidate_arrange(handle)
    }

    /// Forgets the kept sizes and asks WinUI to measure again.
    func invalidateMeasurements() {
        forgetMeasurements()
        invalidateMeasure()
    }

    /// Forgets the sizes this layout keeps.
    func forgetMeasurements() {
        measurements.invalidate()
    }

    /// Answers WinUI's measure, every child measured again: no room where a StateUI layout places this one, which
    /// reads its size from `naturalSize(width:height:)`, and otherwise the room the children take, within the room offered.
    /// Design: docs/design/platforms/winui/layout.md#no-room-asked
    func measure(width: Double, height: Double) -> Size {
        Self.measuring += 1
        WinUIView.measures.append(WinUIView.arranging)
        defer {
            Self.measuring -= 1
            WinUIView.measures.removeLast()
        }

        forgetMeasurements()
        let offered = width.isFinite ? width : nil
        let offeredHeight = height.isFinite ? height : nil
        let size = naturalSize(width: offered, height: offeredHeight)
        boxView?.expect(Size(width: offered ?? size.width, height: offeredHeight ?? size.height))
        _ = boxView?.measure(width: width, height: height)
        reportChange(of: size, offered: offered, height: offeredHeight)
        guard placingLayout == nil else { return .zero }
        return Size(width: min(size.width, width), height: min(size.height, height))
    }

    /// How many StateUI layouts are measuring, one inside another.
    private static var measuring = 0

    /// The width of the place this layout was last put in; nil before its first.
    var standsAt: Double?

    /// The natural size last measured and the offer on each axis.
    private var measured: (offered: Double?, height: Double?, size: Size)?

    /// A natural size that changed outside the placing layout's own measure - a picture loaded, a word changed -
    /// asks that layout to measure again: WinUI hears no change from a layout that asks it for no room.
    /// Design: docs/design/platforms/winui/layout.md#a-change-told-upward
    private func reportChange(of size: Size, offered: Double?, height: Double?) {
        defer { measured = (offered, height, size) }
        guard let placingLayout, Self.measuring == 1, let measured, measured.offered == offered,
              measured.height == height, measured.size != size
        else { return }

        placingLayout.invalidateMeasurements()
    }

    /// The room the children take at the offered width and height, in DIPs, kept until the layout changes.
    func naturalSize(width: Double?, height: Double? = nil) -> Size {
        measurements.size(offering: width, height: height) {
            Self.sizings += 1
            return contentSize(width: width, height: height)
        }
    }

    /// How many times a layout has sized its children - what a test counts.
    static var sizings = 0

    /// How many times WinUI arranged a layout no other places - once a pass on a page of layouts alone, what a test counts.
    static var passes = 0

    /// Answers WinUI's arrange: places the box in `width` by `height` DIPs and every child in the room it is
    /// bound for, inside the pass.
    func arrange(width: Double, height: Double) {
        if placingLayout == nil { Self.passes += 1 }
        WinUIView.arranging += 1
        defer { WinUIView.arranging -= 1 }
        boxView?.layout(Rect(x: 0, y: 0, width: width, height: height))
        writeCut(width: width, height: height)
        let room = arrangementRoom ?? roomGiven(width: width, height: height)
        arrange(in: Rect(x: 0, y: 0, width: room.width, height: room.height))
    }

    /// The room the layout has at the size XAML arranges it in: the place its own layout gave it, where that is what XAML
    /// rounded to whole pixels - its children are measured there, and at another width would be measured again.
    /// Design: docs/design/platforms/winui/layout.md#a-place-xaml-rounds
    private func roomGiven(width: Double, height: Double) -> Size {
        guard placingLayout != nil, let placed, abs(placed.width - width) <= 1, abs(placed.height - height) <= 1
        else { return Size(width: width, height: height) }
        return Size(width: placed.width, height: placed.height)
    }

    /// The size the layout is bound for while its place travels: its children stand there meanwhile, as they will
    /// once it lands, its own box traveling around them. Design: docs/design/host/motion.md#a-layout-bound-for-a-size
    private(set) var arrangementRoom: Size? {
        didSet { if arrangementRoom != oldValue { invalidateArrange() } }
    }

    override func travels(to destination: Rect?) {
        arrangementRoom = destination.map { Size(width: $0.width, height: $0.height) }
    }

    /// A layout skipped with its children hides from assistive technology all that stands in it; the kind and the
    /// value its element says, its panel's peer tells.
    override func setAccessibility(_ description: AccessibilityDescription) {
        super.setAccessibility(description)
        stateui_winui_panel_hide_children(handle, description.presence == .hiddenWithContents)
        stateui_winui_panel_set_kind(handle, description.role.map(Self.controlType) ?? -1, description.value)
    }

    /// WinUI's `AutomationControlType` for a kind: a button, a check box for a toggle, a slider for something
    /// adjustable, a hyperlink, an image, text.
    static func controlType(_ role: AccessibilityRole) -> Int32 {
        switch role {
        case .button: 0
        case .toggle: 2
        case .adjustable: 15
        case .link: 5
        case .image: 6
        case .text: 20
        }
    }

    /// Cuts what the layout shows to its outline at its size, written only where it differs.
    private func writeCut(width: Double, height: Double) {
        let outline = BoxArithmetic.outline(box.shape)
        let wanted = box.clips ? (outline, width, height) : nil
        guard wanted?.0 != cut?.outline || wanted?.1 != cut?.width || wanted?.2 != cut?.height else { return }

        cut = wanted
        let relay = outline.relay(width: width, height: height)
        stateui_winui_set_clip(handle, box.clips, relay.outline, relay.radius, width, height)
    }

    /// The room the children take for the width offered, in DIPs.
    func contentSize(width: Double?, height: Double? = nil) -> Size {
        .zero
    }

    /// How far below its top its first line of words rests, laid out `width` wide, in DIPs; nil for a layout that
    /// answers none.
    /// Design: docs/design/host/layout.md#a-first-baseline
    func firstBaseline(width: Double?) -> Double? {
        nil
    }

    /// Places the children in `bounds`, in DIPs.
    func arrange(in bounds: Rect) {}
}
