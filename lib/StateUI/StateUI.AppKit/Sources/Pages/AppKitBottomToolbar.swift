// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The bar at a page's foot (`.toolbar(.bottom)`): a strip of AppKit's accessory bar controls, its leading groups at
/// its start and the rest at its end, a More button opening the menu of those placed in the overflow - each group's
/// items close together, the groups apart, behind More each a section.
/// Design: docs/design/platforms/appkit/runtime.md#the-bar-at-the-foot
@MainActor
final class AppKitBottomToolbar: NSView, AppKitHidingContents, AppKitDirectedLayout, SearchHolding {
    override func accessibilityChildren() -> [Any]? {
        AppKitHiddenContents.children(of: self) { super.accessibilityChildren() }
    }
    /// How tall the strip stands.
    static let height = 28.0
    private var isSidebarStatus = false
    var preferredHeight: CGFloat { search.map { $0.fieldHeight + 12 } ?? (isSidebarStatus ? 36 : Self.height) }

    /// The direction the strip is read in: its leading groups at the reading's start, each run's groups in its order.
    /// Design: docs/design/host/pages.md#room-on-a-bar
    var direction = LayoutDirection.leftToRight {
        didSet {
            guard direction != oldValue else { return }
            for run in runs { run.userInterfaceLayoutDirection = direction == .rightToLeft ? .rightToLeft : .leftToRight }
            needsLayout = true
        }
    }

    private let leading = NSStackView()
    private let trailing = NSStackView()

    /// The room between two groups, and between the strip's edge and its controls.
    static let groupSpacing = 12.0
    static let inset = 8.0

    /// The ground a toolbar standing in content paints behind its controls; a page's foot stands on its holder's.
    /// Design: docs/design/platforms/appkit/runtime.md#a-toolbar-standing-in-content
    private let band = AppKitBandView()

    var itemLook = BarItemLook.automatic {
        didSet {
            guard itemLook != oldValue else { return }
            itemGrounds.forEach { $0.removeFromSuperview() }
            itemGrounds.removeAll()
            needsLayout = true
        }
    }

    private var itemGrounds: [NSView] = []

    /// The actions as the strip last drew them: the leading groups, the trailing, the overflow.
    private var shown: (leading: [[AppKitToolbarAction]], trailing: [[AppKitToolbarAction]], overflow: [[AppKitToolbarAction]])
        = ([], [], [])

    /// What each control performs, by its identifier; taken again at every showing.
    private var actions: [NSUserInterfaceItemIdentifier: AppKitToolbarAction] = [:]

    /// The menu the More button opens.
    private let overflowMenu = NSMenu()

    /// The strip's search; nil for none.
    private(set) var search: AppKitBarSearch?

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        addSubview(band)
        for stack in [leading, trailing] {
            stack.orientation = .horizontal
            stack.spacing = Self.groupSpacing
            addSubview(stack)
        }
        overflowMenu.autoenablesItems = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    /// Its two runs of groups, the leading and the trailing; and what paints its ground.
    var runs: [NSStackView] { [leading, trailing] }
    var ground: AppKitBrush {
        get { band.brush }
        set { band.brush = newValue }
    }

    /// Whether the strip holds anything to show.
    var holdsItems: Bool {
        !(shown.leading.isEmpty && shown.trailing.isEmpty && shown.overflow.isEmpty)
    }

    /// Shows `actions`, its controls made again only where they draw otherwise.
    func show(_ actions: ChromeActions, inSidebar: Bool = false) {
        let make = { (parts: [BarPart]) in AppKitWindowController.groups(parts) }
        let overflow = actions.overflowSections.map { $0.map(AppKitWindowController.action) }
        let next = (leading: make(actions.start), trailing: make(actions.end), overflow: overflow)
        self.actions = Dictionary(
            (next.leading + next.trailing + next.overflow).joined().map { (Self.identifier($0), $0) },
            uniquingKeysWith: { first, _ in first })
        let status = inSidebar && !self.actions.isEmpty && self.actions.values.allSatisfy(\.isLabel)
        if status != isSidebarStatus {
            isSidebarStatus = status
            needsLayout = true
        }
        let same = { (one: [[AppKitToolbarAction]], other: [[AppKitToolbarAction]]) in
            one.count == other.count && zip(one, other).allSatisfy { pair in
                pair.0.count == pair.1.count && zip(pair.0, pair.1).allSatisfy { $0.draws(like: $1) }
            }
        }
        guard !same(next.leading, shown.leading) || !same(next.trailing, shown.trailing)
            || !same(next.overflow, shown.overflow) || drawsAgain
        else { return }
        shown = next
        drawsAgain = false
        hold(searchOf: (next.leading + next.trailing).joined().compactMap(\.search).first)
        leading.setViews(next.leading.map(group), in: .leading)
        let more = next.overflow.isEmpty ? [] : [moreButton(words: CoreLink().chromeWords)]
        trailing.setViews(next.trailing.map(group) + more, in: .leading)
        // Words yield the room the actions need, the last words first.
        let labels = (leading.views + trailing.views).flatMap { ($0 as? NSStackView)?.views ?? [] }
        for (place, label) in labels.compactMap({ $0 as? AppKitBarLabel }).enumerated() {
            label.yields(at: .defaultLow - Float(place))
        }
        fillOverflow(next.overflow)
        needsLayout = true
    }

    /// Holds `said` as the strip's search, its field over the strip; the one it held stays as it stands.
    private func hold(searchOf said: (field: AppKitSearchFieldView, collapses: Bool)?) {
        if search?.field !== said?.field {
            search?.field.leaves(self)
            search?.release()
            said?.field.stands(on: self)
            search = said.map { said in AppKitBarSearch(said.field) { [weak self] in self?.needsLayout = true } }
            if let search {
                addSubview(search.field)
                addSubview(search.close)
            }
        }
        if let said { search?.take(collapses: said.collapses, saying: CoreLink().chromeWords) }
    }

    /// Lets its field go as another bar takes the search, holding none; what it draws around it is drawn again next time.
    /// Design: docs/design/host/pages.md#a-bars-search
    func letGoOfSearch() {
        search?.release()
        search = nil
        drawsAgain = true
    }
    private var drawsAgain = false

    /// What the strip's room is identified by.
    static let roomIdentifier = NSUserInterfaceItemIdentifier("StateUI.room")

    /// The strip's room: as wide as it says, else as wide as the strip leaves it.
    private static func room(width: Double?) -> NSView {
        let room = NSView()
        room.identifier = roomIdentifier
        room.translatesAutoresizingMaskIntoConstraints = false
        if let width {
            room.widthAnchor.constraint(equalToConstant: CGFloat(width)).isActive = true
        } else {
            room.setContentHuggingPriority(.init(1), for: .horizontal)
            room.widthAnchor.constraint(greaterThanOrEqualToConstant: 0).isActive = true
        }
        return room
    }

    /// One group's controls, close together.
    private func group(_ actions: [AppKitToolbarAction]) -> NSView {
        if actions.count == 1, actions[0].search != nil, let search { return search.part }
        // Room stands bare, taking what the strip leaves.
        if actions.count == 1, actions[0].isRoom {
            return control(actions[0])
        }
        let stack = NSStackView(views: actions.map(control))
        stack.orientation = .horizontal
        stack.spacing = 2
        return stack
    }

    /// The control standing for `action`: words for a text, a button for an action or a setting - its menu opened by
    /// its click where it has no click of its own (an arrow after its words where it says so), from an arrow beside it
    /// where its click is its own, or by a long press with no arrow - each an accessory bar control bare at rest, its
    /// ground under the pointer, as a desktop's thin bar stands its buttons.
    private func control(_ action: AppKitToolbarAction) -> NSView {
        if action.isRoom { return Self.room(width: action.roomWidth) }
        if action.isLabel {
            let label = AppKitBarLabel(action.title, image: action.image)
            label.identifier = Self.identifier(action)
            return label
        }
        guard let menu = action.menu else { return dressed(NSButton(), as: action) }
        switch menu.opening {
        case .none:
            return dressed(NSButton(), as: action)
        case .click:
            let button = dressed(AppKitBarMenuButton(), as: action)
            offer(menu, in: button.offered)
            if menu.showsArrow, action.image == nil {
                button.image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: nil)
                button.imagePosition = .imageTrailing
            }
            return button
        case .longPress:
            let button = dressed(AppKitBarLongPressButton(), as: action)
            offer(menu, in: button.offered)
            return button
        case .arrow:
            let split = AppKitBarSplit(button: dressed(NSButton(), as: action))
            offer(menu, in: split.arrow.offered)
            split.arrow.image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: nil)
            split.arrow.imagePosition = .imageOnly
            (split.arrow.bezelStyle, split.arrow.controlSize) = (.accessoryBarAction, .small)
            split.arrow.showsBorderOnlyWhileMouseInside = true
            split.arrow.isEnabled = action.isEnabled
            split.arrow.toolTip = action.title
            split.arrow.setAccessibilityLabel(action.title)
            return split
        }
    }

    /// `button` dressed as `action`'s: its words or its picture, its click choosing it, its state where it is a
    /// setting; an accessory bar control, small, bare at rest.
    private func dressed<Button: NSButton>(_ button: Button, as action: AppKitToolbarAction) -> Button {
        let image = action.barImage
        (button.title, button.target, button.action) = (image == nil ? action.title : "", self, #selector(choose(_:)))
        button.image = image
        button.imagePosition = image == nil ? .noImage : .imageOnly
        button.bezelStyle = .accessoryBarAction
        button.controlSize = .small
        button.showsBorderOnlyWhileMouseInside = true
        button.identifier = Self.identifier(action)
        button.isEnabled = action.isEnabled
        button.toolTip = action.title
        button.setAccessibilityLabel(action.title)
        if let isOn = action.isOn {
            button.setButtonType(.pushOnPushOff)
            button.state = isOn ? .on : .off
        }
        return button
    }

    /// The entries `menu` holds, moved into `shown`, whose items enable themselves no more.
    private func offer(_ menu: AppKitToolbarMenu, in shown: NSMenu) {
        shown.autoenablesItems = false
        AppKitMenus.items(menu.entries).forEach { item in
            item.menu?.removeItem(item)
            shown.addItem(item)
        }
    }

    /// The button opening the overflow's menu, named by `words`.
    private func moreButton(words: ChromeWords) -> NSView {
        let button = NSButton(title: "", target: self, action: #selector(openOverflow(_:)))
        button.image = NSImage(systemSymbolName: "ellipsis.circle", accessibilityDescription: words.more)
        button.imagePosition = .imageOnly
        button.bezelStyle = .accessoryBarAction
        button.controlSize = .small
        button.showsBorderOnlyWhileMouseInside = true
        button.toolTip = words.more
        button.identifier = Self.more
        return button
    }

    /// The overflow's menu: each action an item, a line between two groups' sections.
    private func fillOverflow(_ overflow: [[AppKitToolbarAction]]) {
        overflowMenu.removeAllItems()
        for (index, group) in overflow.enumerated() {
            if index > 0 { overflowMenu.addItem(.separator()) }
            for action in group { overflowMenu.addItem(overflowItem(action)) }
        }
    }

    /// The overflow's item for `action`: one opening a menu a submenu of the entries it shows there.
    private func overflowItem(_ action: AppKitToolbarAction) -> NSMenuItem {
        let item = NSMenuItem(title: action.title, action: #selector(choose(_:)), keyEquivalent: "")
        item.target = self
        item.identifier = Self.identifier(action)
        item.image = action.image
        item.isEnabled = action.isEnabled && !action.isLabel
        item.state = action.isOn == true ? .on : .off
        if let submenu = action.menu?.overflowSubmenu(titled: action.title) {
            (item.target, item.action) = (nil, nil)
            item.submenu = submenu
        }
        return item
    }

    @objc private func choose(_ sender: NSUserInterfaceItemIdentification) {
        guard let action = sender.identifier.flatMap({ actions[$0] }) else { return }
        // AppKit turned the button over by itself: it stands as the tree says, which makes another as that moves.
        if let isOn = action.isOn { (sender as? NSButton)?.state = isOn ? .on : .off }
        action.perform()
    }

    @objc private func openOverflow(_ sender: NSButton) {
        overflowMenu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY + 4), in: sender)
    }

    override func layout() {
        super.layout()
        band.frame = bounds
        let size = { (stack: NSStackView) in stack.fittingSize }
        if let search {
            // The room for its field: what the others leave, its magnifier counted among none of them.
            search.part.isField = false
            let others = size(leading).width + size(trailing).width - search.part.intrinsicContentSize.width
            search.stand(in: bounds.width - 3 * Self.inset - others)
            for run in runs { run.isHidden = search.standing == .opened }
        }
        let start = size(leading), end = size(trailing)
        // The leading groups take the room the trailing leave, an inset between, at the reading's start; the strip's
        // free room goes where the host layer's rule says (`BarFreeRoom`): to a run holding flexible room.
        let freeRoom = BarFreeRoom(start: leading.arrangedSubviews, end: trailing.arrangedSubviews, isFlexibleRoom: Self.isFlexibleRoom)
        for (run, flexes) in [(leading, freeRoom.start), (trailing, freeRoom.end)] { run.distribution = flexes ? .fill : .gravityAreas }
        let places = freeRoom.places(
            start: start.width, end: end.width, width: bounds.width, inset: isSidebarStatus ? 16 : Self.inset,
            direction: direction)
        leading.frame = NSRect(
            x: places.start.x, y: (bounds.height - start.height) / 2, width: places.start.width, height: start.height)
        trailing.frame = NSRect(
            x: places.end.x, y: (bounds.height - end.height) / 2, width: places.end.width, height: end.height)
        placeItemGrounds()
        placeSearchField()
    }

    /// One background per group and one for More. The controls keep their native parents and actions.
    private func placeItemGrounds() {
        guard itemLook == .glass || itemLook == .rounded else { return }
        var index = 0
        for run in runs where !run.isHidden {
            run.layoutSubtreeIfNeeded()
            for group in run.arrangedSubviews where !group.isHidden && group.identifier != Self.roomIdentifier {
                if (group as? AppKitBarSearchPart)?.isField == true { continue }
                let area = convert(group.bounds, from: group)
                guard !area.isEmpty else { continue }
                if index == itemGrounds.count {
                    let ground = makeItemGround()
                    addSubview(ground, positioned: .above, relativeTo: band)
                    itemGrounds.append(ground)
                }
                let ground = itemGrounds[index]
                let height = min(Self.height, bounds.height)
                ground.frame = NSRect(x: area.minX - 4, y: bounds.midY - height / 2, width: area.width + 8, height: height)
                    .intersection(bounds)
                (ground as? NSGlassEffectView)?.cornerRadius = ground.frame.height / 2
                index += 1
            }
        }
        while itemGrounds.count > index { itemGrounds.removeLast().removeFromSuperview() }
    }

    private func makeItemGround() -> NSView {
        if itemLook == .glass { return NSGlassEffectView() }
        let box = NSBox()
        box.boxType = .custom
        box.borderWidth = 0
        box.cornerRadius = 7
        box.fillColor = .quaternaryLabelColor
        return box
    }

    /// Stands the search's field over its part of the strip, or across the strip where the user opened it.
    private func placeSearchField() {
        guard let search, search.standing != .folded else { return }
        for run in runs { run.layoutSubtreeIfNeeded() }
        let room = search.standing == .opened ? bounds.insetBy(dx: Self.inset, dy: 0) : convert(search.part.bounds, from: search.part)
        let height = search.fieldHeight
        var field = NSRect(x: room.minX, y: (bounds.height - height) / 2, width: room.width, height: height)
        if search.standing == .opened {
            let edge: CGRectEdge = direction == .rightToLeft ? .minXEdge : .maxXEdge
            let (button, rest) = field.divided(atDistance: min(height, field.width), from: edge)
            search.close.frame = button
            field = rest.divided(atDistance: min(6, rest.width), from: edge).remainder
        }
        search.field.frame = field
    }

    /// Whether `view` is the strip's flexible room: room held to no width.
    private static func isFlexibleRoom(_ view: NSView) -> Bool {
        if let part = view as? AppKitBarSearchPart { return part.isField }
        return view.identifier == roomIdentifier && !view.constraints.contains { $0.firstAttribute == .width && $0.relation == .equal }
    }

    /// The identifier of `action`'s control, its toolbar item's.
    private static func identifier(_ action: AppKitToolbarAction) -> NSUserInterfaceItemIdentifier {
        NSUserInterfaceItemIdentifier(action.identifier.rawValue)
    }

    /// The identifier of the More button.
    static let more = NSUserInterfaceItemIdentifier("StateUI.overflow")

    // MARK: - What a test reads

    /// What the strip shows, each control by its identifier and whether it can be chosen: the leading groups, the
    /// trailing groups, and the overflow's items.
    var shownForTesting: (leading: [[(String, Bool)]], trailing: [[(String, Bool)]], overflow: [(String, Bool)]) {
        // Room says its identifier, and ":12" after it where it is 12 wide.
        let said = { (stack: NSStackView) -> [[(String, Bool)]] in
            stack.arrangedSubviews.compactMap { view -> [(String, Bool)]? in
                if view.identifier == Self.roomIdentifier {
                    let fixed = view.constraints.first { $0.firstAttribute == .width && $0.relation == .equal }
                    return [(Self.roomIdentifier.rawValue + (fixed.map { ":\(Int($0.constant))" } ?? ""), true)]
                }
                if view is AppKitBarSearchPart { return [(AppKitBarSearchPart.identifier.rawValue, true)] }
                guard let group = view as? NSStackView else { return nil }
                return group.arrangedSubviews.map { control in
                    (control.identifier?.rawValue ?? "", (control as? NSControl)?.isEnabled ?? true)
                }
            }
        }
        let items = overflowMenu.items.map { ($0.identifier?.rawValue ?? "", $0.isEnabled) }
        return (said(leading), said(trailing), items)
    }

    /// The control or overflow item standing for `identifier`; nil for none.
    func controlForTesting(_ identifier: String) -> NSUserInterfaceItemIdentification? {
        let controls = (leading.arrangedSubviews + trailing.arrangedSubviews).compactMap { $0 as? NSStackView }
            .flatMap(\.arrangedSubviews)
        return controls.first { ($0 as? AppKitBarSplit)?.button.identifier?.rawValue == identifier }
            ?? controls.first { $0.identifier?.rawValue == identifier }
            ?? overflowMenu.items.first { $0.identifier?.rawValue == identifier }
    }

    /// The menu the More button opens.
    var overflowMenuForTesting: NSMenu { overflowMenu }

    /// Chooses the overflow's item `item`, as the user does.
    func chooseForTesting(_ item: NSMenuItem) {
        // An item opening a submenu runs nothing chosen: the user chooses within it.
        guard item.isEnabled, item.submenu == nil else { return }
        choose(item)
    }
}

#endif
