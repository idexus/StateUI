// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The collection view of an ItemsView: AppKit selects as a click is let go, and the click then opens what it left
/// selected; Return goes to the list first (`ItemsTap`, `ItemsKey`).
/// Design: docs/design/platforms/appkit/items.md#a-click-and-a-key
@MainActor
final class AppKitCollectionView: NSCollectionView {
    /// A click let go on the item it was pressed on, at its index path - the `count`th of its run.
    var onClicked: ((IndexPath, Int) -> Void)?
    /// A press begun on the item at an index path, nil for none.
    var onPressed: ((IndexPath?) -> Void)?
    /// A key pressed alone while the collection holds the keyboard; whether the list took it.
    var onKey: ((Key) -> Bool)?
    override func mouseDown(with event: NSEvent) {
        onPressed?(indexPathForItem(at: convert(event.locationInWindow, from: nil)))
        super.mouseDown(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)
        guard let released = indexPathForItem(at: convert(event.locationInWindow, from: nil)) else { return }
        onClicked?(released, event.clickCount)
    }

    override func keyDown(with event: NSEvent) {
        guard let pressed = AppKitShortcuts.shortcut(key: event.charactersIgnoringModifiers ?? "", modifiers: event.modifierFlags),
              pressed.modifiers.isEmpty, onKey?(pressed.key) == true else {
            return super.keyDown(with: event)
        }
    }
}

/// An ItemsView: AppKit's own collection view over the list's identities, a cell holding each entry's subtree as the
/// collection asks for it (`ItemHolders`). AppKit scrolls, reuses its cells, selects and tells VoiceOver; StateUI
/// builds what a cell holds.
/// Design: docs/design/platforms/appkit/items.md
@MainActor
final class AppKitItemsView: NSView, AppKitHidingContents, AppKitRoom, AppKitWidthConstrainedMeasuring,
    NSCollectionViewDelegate, InsetScroller {
    override func accessibilityChildren() -> [Any]? {
        AppKitHiddenContents.children(of: self) { super.accessibilityChildren() }
    }
    let holders: ItemHolders
    let collection = AppKitCollectionView()
    private let scroller = NSScrollView()
    private var source: NSCollectionViewDiffableDataSource<String, String>!
    private var layoutShape = ItemsLayout.list()
    private var mode = SelectionMode.none
    /// The entries whose cells ask for another size, measured again on the next layout.
    private var resizing: Set<String> = []
    private let reducesMotion: () -> Bool

    override var isFlipped: Bool { true }

    init(holders: ItemHolders, reducesMotion: @escaping () -> Bool) {
        self.holders = holders
        self.reducesMotion = reducesMotion
        super.init(frame: .zero)
        collection.isSelectable = false
        collection.allowsEmptySelection = true
        collection.backgroundColors = [.clear]
        collection.delegate = self
        lay(layoutShape)
        collection.onClicked = { [weak self] indexPath, count in self?.clicked(indexPath, count: count) }
        // The press is the item's it began on, by its identity, whatever stands at its place by the release.
        collection.onPressed = { [weak self] indexPath in
            guard let self else { return }
            holders.pressBegan(on: indexPath.flatMap { self.source.itemIdentifier(for: $0) })
        }
        // Return alone is the list's; the arrows stay AppKit's own.
        collection.onKey = { [weak self] key in key == .return && self?.holders.userPressed(key).isTaken == true }
        // Design: docs/design/platforms/appkit/views.md#scroll-bars
        scroller.scrollerStyle = .overlay
        scroller.documentView = collection
        scroller.hasVerticalScroller = true
        scroller.drawsBackground = false
        scroller.autoresizingMask = [.width, .height]
        scroller.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: scroller.contentView)
        // Rows come or gone move how far it reaches, and no scroll.
        collection.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(scrolled), name: NSView.frameDidChangeNotification, object: collection)
        NotificationCenter.default.addObserver(
            self, selector: #selector(userScrolls), name: NSScrollView.willStartLiveScrollNotification, object: scroller)
        NotificationCenter.default.addObserver(
            self, selector: #selector(userScrolled), name: NSScrollView.didEndLiveScrollNotification, object: scroller)
        NotificationCenter.default.addObserver(
            self, selector: #selector(userMoved), name: NSScrollView.didLiveScrollNotification, object: scroller)
        addSubview(scroller)
        source = makeSource()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitItemsView is made in code")
    }

    private static let item = NSUserInterfaceItemIdentifier("StateUI.item")

    /// As wide as it is offered and as tall as nothing asks: its room is what its layout gives it.
    func fittingContentSize(width: CGFloat?) -> NSSize {
        NSSize(width: width ?? 0, height: 0)
    }

    override func layout() {
        super.layout()
        let resized = scroller.frame.size != bounds.size
        if scroller.frame != bounds { scroller.frame = bounds }
        measureResized()
        holders.showing(shownIdentities)
        // At its end it stays there; the item the program scrolled to stands again.
        let turn = room.laidOut(in: Size(width: bounds.width, height: bounds.height), from: stoodBefore ?? standing)
        stoodBefore = nil
        if let turn, turn.end != nil || turn.wasAtEnd && holders.endStands { standAtTheEnd() }
        if resized || turn != nil { roomChanged() }
    }

    /// Its last entry stands at its end again, wherever that is now; a glide goes on.
    private func standAtTheEnd() {
        guard !gliding, !holders.keepsItsEnd() else { return }
        layoutSubtreeIfNeeded()
        stand(at: standing.reach)
    }

    /// The room its items stand in, and where the list stood as its size last turned: resized, AppKit's layout works the
    /// items' heights out again and says another reach until they are measured.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    private var room = ScrollerRoom()
    private var stoodBefore: ScrollerRoom.Standing?

    override func setFrameSize(_ newSize: NSSize) {
        if newSize != frame.size, stoodBefore == nil { stoodBefore = standing }
        super.setFrameSize(newSize)
    }

    // MARK: - A page's scroller

    /// What the list keeps clear of the bars over it, where it is its page's scroller; its offsets are counted from
    /// its first item clear of them.
    private var clearance = Clearance.none

    var scrollClearances = ScrollClearances()

    /// Keeps `clearance` clear: its first and last items scroll out from under the bars, its end kept where they
    /// grow (`ScrollArithmetic.keptAtEnd`), and the item the program scrolled to stood again in the room they leave.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    func applyClearance(_ clearance: Clearance) {
        holders.viewportInsets = clearance
        guard clearance != self.clearance else { return }
        let before = standing
        let reflows = layoutShape.parts(of: clearance).sides != layoutShape.parts(of: self.clearance).sides
        self.clearance = clearance
        scroller.automaticallyAdjustsContentInsets = false
        scroller.contentInsets = NSEdgeInsets(
            top: clearance.top, left: clearance.left, bottom: clearance.bottom, right: clearance.right)
        let end = ScrollArithmetic.keptAtEnd(before.offset, reach: before.reach, now: standing.reach)
        stand(at: end ?? before.offset)
        // Its entries stand in other rows between other sides: it ends elsewhere, though it lost nothing along its way.
        if reflows, holders.endStands, ScrollArithmetic.standsAtEnd(before.offset, reach: before.reach) { standAtTheEnd() }
        roomChanged()
    }

    var standing: (offset: Point, reach: Point) {
        let origin = scroller.contentView.bounds.origin
        let size = collection.frame.size
        let viewport = scroller.contentView.bounds.size
        let reach = Point(
            x: max(0, size.width + clearance.left + clearance.right - viewport.width),
            y: max(0, size.height + clearance.top + clearance.bottom - viewport.height))
        return (SafeAreaArithmetic.offset(native: Point(x: origin.x, y: origin.y), clearance: clearance), reach)
    }

    /// Stands the list at `offset`, counted from its first item kept clear.
    private func stand(at offset: Point) {
        let native = SafeAreaArithmetic.native(offset: offset, clearance: clearance)
        scroller.contentView.scroll(to: NSPoint(x: native.x, y: native.y))
        scroller.reflectScrolledClipView(scroller.contentView)
    }

    /// The list's room changed - its size, or what it keeps clear of the bars over it: the item the program scrolled
    /// to stands again where it put it (`ItemHolders.roomChanged`), a glide going on there.
    /// Design: docs/design/platforms/appkit/items.md#scrolling-to-an-item
    private func roomChanged() {
        guard let target = holders.roomChanged(), let indexPath = source.indexPath(for: target.identity) else { return }
        layoutSubtreeIfNeeded()
        guard let point = self.target(of: indexPath, alignment: target.alignment) else { return }
        if gliding { glide(to: point) } else {
            scroller.contentView.scroll(to: point)
            scroller.reflectScrolledClipView(scroller.contentView)
        }
    }

    // MARK: - What the tree says

    /// The entries, the layout, how many may be selected and which are.
    func apply(layout: ItemsLayout, mode: SelectionMode) {
        if holders.bringItem == nil {
            holders.bringItem = { [weak self] identity in
                guard let self else { return }
                guard let path = source.indexPath(for: identity) else { return }
                collection.scrollToItems(at: [path], scrollPosition: layoutShape.isAcross ? .left : .top)
                layoutSubtreeIfNeeded()
            }
            holders.shiftContent = { [weak self] delta in
                guard let self else { return }
                stand(at: ScrollArithmetic.moved(standing.offset, by: delta, across: layoutShape.isAcross, reach: standing.reach))
            }
        }
        let read = read
        holders.laterRecordsMoveItems = !isScrolledLive
        let changes = holders.takeEntries()
        if layout != layoutShape {
            layoutShape = layout
            scroller.hasVerticalScroller = !layout.isAcross
            scroller.hasHorizontalScroller = layout.isAcross
            lay(layout)
        }
        if changes != nil {
            // The list's own header and footer each stand alone in a section of its own, known by their identities.
            // Design: docs/design/platforms/appkit/items.md#the-layout
            let entries = holders.entries
            var snapshot = NSDiffableDataSourceSnapshot<String, String>()
            for content in AppKitItemsLayout.sections(of: entries) {
                switch content {
                case .listHeader(let identity), .listFooter(let identity): snapshot.appendSections([identity])
                case .listSection(let index):
                    snapshot.appendSections([entries.sections[index].identity])
                    snapshot.appendItems(entries.sections[index].items, toSection: entries.sections[index].identity)
                }
            }
            source.apply(snapshot, animatingDifferences: changes?.isEmpty == false && !reducesMotion())
            if let read, let changes, holders.keepsPlace || holders.stands(read.identity, after: changes) { leave(read) }
        }
        if mode != self.mode {
            self.mode = mode
            collection.isSelectable = mode != .none
            collection.allowsMultipleSelection = mode == .multiple
        }
        select(holders.selected)
    }

    /// The first item in the list's sight past what it keeps clear, and how far past the list's offset it begins.
    private var read: (identity: String, past: Double)? {
        let origin = along(scroller.contentView.bounds.origin)
        let begins = origin + (layoutShape.isAcross ? clearance.left : clearance.top)
        return collection.indexPathsForVisibleItems().sorted().lazy.compactMap { [self] path in
            guard let frame = collection.layoutAttributesForItem(at: path)?.frame, let identity = source.itemIdentifier(for: path),
                  (layoutShape.isAcross ? frame.maxX : frame.maxY) > begins else { return nil }
            return (identity, along(frame.origin) - origin)
        }.first
    }

    /// Leaves what is read where it is as records come or go after it, at once: AppKit guesses the height of each item out of sight
    /// again at every change, and the same offset is another item's then.
    /// Design: docs/design/platforms/appkit/items.md#the-layout
    private func leave(_ read: (identity: String, past: Double)) {
        collection.layoutSubtreeIfNeeded()
        guard let path = source.indexPath(for: read.identity), let frame = collection.layoutAttributesForItem(at: path)?.frame else { return }
        let moved = along(frame.origin) - along(scroller.contentView.bounds.origin) - read.past
        guard abs(moved) > 0.5 else { return }
        stand(at: ScrollArithmetic.moved(standing.offset, by: moved, across: layoutShape.isAcross, reach: standing.reach))
    }

    private func along(_ point: NSPoint) -> Double { layoutShape.isAcross ? point.x : point.y }

    /// Lays the collection out as `layout` says, and tells it the cells it makes: a new layout forgets the
    /// registrations made before it.
    /// Design: docs/design/platforms/appkit/items.md#the-layout
    private func lay(_ layout: ItemsLayout) {
        collection.collectionViewLayout = AppKitItemsLayout.make(layout) { [holders] in holders.entries }
        collection.register(AppKitItemCell.self, forItemWithIdentifier: Self.item)
        for kind in AppKitItemsLayout.kinds {
            collection.register(
                AppKitItemSupplement.self, forSupplementaryViewOfKind: kind,
                withIdentifier: NSUserInterfaceItemIdentifier(kind))
        }
    }

    /// Selects what the tree says is selected, as the program: nothing is told back.
    private func select(_ identities: [String]) {
        let wanted = Set(identities.compactMap { source.indexPath(for: $0) })
        guard wanted != collection.selectionIndexPaths else { return }
        ProgramWrite.perform { collection.selectionIndexPaths = wanted }
    }

    /// The tree's entries changed: every cell shows the subtree its entry has now (`ItemHolders.childrenChanged`), and
    /// the item the program scrolled to stands again from the cells measured.
    func childrenChanged() {
        for case let holder as AppKitItemHolder in holders.childrenChanged() { resized(holder) }
        guard holders.scrollTarget != nil, !gliding else { return }
        layoutSubtreeIfNeeded()
        settle()
    }

    /// The cell of `holder` may ask for another size: measured again where it does - its item alone. AppKit tells
    /// a cell its size changed as it merely places it, and a whole invalidation makes it ask for every cell again.
    /// Design: docs/design/platforms/appkit/items.md#a-cell
    private func resized(_ holder: AppKitItemHolder) {
        guard let identity = holder.identity, let place = place(of: identity),
              holder.asksAnotherSize(than: place.view.frame.size)
        else { return }
        resizing.insert(identity)
        needsLayout = true
    }

    /// Where the entry of `identity` stands now, and in what view: an item in its cell, or a header or a footer in its
    /// view of `kind`. Nil for one no view on screen holds.
    private func place(of identity: String) -> (view: NSView, path: IndexPath, kind: String?)? {
        if let path = source.indexPath(for: identity) { return collection.item(at: path).map { ($0.view, path, nil) } }
        for kind in AppKitItemsLayout.kinds {
            for path in collection.indexPathsForVisibleSupplementaryElements(ofKind: kind)
            where supplement(kind, at: path) == identity {
                return (collection.supplementaryView(forElementKind: kind, at: path) as NSView?).map { ($0, path, kind) }
            }
        }
        return nil
    }

    /// Asks the layout again for the views whose entries changed size: an item is measured as it is said to be stale, a
    /// header or a footer only as the layout is handed the size it asks for.
    /// Design: docs/design/platforms/appkit/items.md#a-cell
    private func measureResized() {
        guard !resizing.isEmpty, let layout = collection.collectionViewLayout else { return }
        let places = resizing.sorted().compactMap { place(of: $0) }
        resizing = []
        let items = Set(places.filter { $0.kind == nil }.map(\.path))
        if !items.isEmpty {
            let context = NSCollectionViewLayoutInvalidationContext()
            context.invalidateItems(at: items)
            layout.invalidateLayout(with: context)
        }
        for place in places {
            guard let kind = place.kind, let holder = (place.view as? AppKitItemSupplement)?.holder,
                  let stands = layout.layoutAttributesForSupplementaryView(ofKind: kind, at: place.path),
                  // The layout may have it so already, the view's frame a pass behind.
                  holder.asksAnotherSize(than: stands.size) else { continue }
            layout.invalidateLayout(with: layout.invalidationContext(
                forPreferredLayoutAttributes: holder.fitting(stands), withOriginalAttributes: stands))
        }
    }

    // MARK: - The cells

    private func makeSource() -> NSCollectionViewDiffableDataSource<String, String> {
        let source = NSCollectionViewDiffableDataSource<String, String>(collectionView: collection) {
            [weak self] collection, indexPath, identity in
            guard let cell = collection.makeItem(withIdentifier: Self.item, for: indexPath) as? AppKitItemCell
            else { return nil }
            self?.hold(identity, in: cell.holder, of: cell.view)
            return cell
        }
        source.supplementaryViewProvider = { [weak self] collection, kind, indexPath in
            guard let view = collection.makeSupplementaryView(
                ofKind: kind, withIdentifier: NSUserInterfaceItemIdentifier(kind), for: indexPath) as? AppKitItemSupplement
            else { return nil }
            if let self, let identity = self.supplement(kind, at: indexPath) {
                self.hold(identity, in: view.holder, of: view)
            }
            return view
        }
        return source
    }

    /// Holds the entry of `identity` in a cell, as the host layer keeps one cell an entry.
    private func hold(_ identity: String, in holder: AppKitItemHolder, of view: NSView) {
        holder.across = layoutShape.isAcross
        (view as? AppKitItemCellView)?.holder = holder
        (view as? AppKitItemStandingView)?.resized = { [weak self, weak holder] in holder.map { self?.resized($0) } }
        holders.hold(identity, in: holder)
    }

    /// The identity of the header or footer of `kind` at `indexPath`.
    private func supplement(_ kind: String, at indexPath: IndexPath) -> String? {
        let entries = holders.entries
        let contents = AppKitItemsLayout.sections(of: entries)
        guard contents.indices.contains(indexPath.section) else { return nil }
        switch (kind, contents[indexPath.section]) {
        case (AppKitItemsLayout.listHeader, .listHeader(let identity)): return identity
        case (AppKitItemsLayout.listFooter, .listFooter(let identity)): return identity
        case (AppKitItemsLayout.header, .listSection(let index)): return entries.sections[index].header
        case (AppKitItemsLayout.footer, .listSection(let index)): return entries.sections[index].footer
        default: return nil
        }
    }

    /// The identities AppKit shows now.
    private var shownIdentities: [String] {
        collection.indexPathsForVisibleItems().compactMap { source.itemIdentifier(for: $0) }
    }

    @objc private func scrolled() {
        holders.showing(shownIdentities)
        scrollEdgesChanged()
    }

    // MARK: - What the user does

    func collectionView(
        _ collection: NSCollectionView, willDisplay item: NSCollectionViewItem, forRepresentedObjectAt indexPath: IndexPath
    ) {
        guard let identity = source.itemIdentifier(for: indexPath), let cell = item as? AppKitItemCell else { return }
        cell.holder.across = layoutShape.isAcross
        holders.show(identity, in: cell.holder)
        holders.showing(shownIdentities + [identity])
    }

    func collectionView(
        _ collection: NSCollectionView, didEndDisplaying item: NSCollectionViewItem,
        forRepresentedObjectAt indexPath: IndexPath
    ) {
        guard let cell = item as? AppKitItemCell else { return }
        holders.endShowing(in: cell.holder)
    }

    func collectionView(
        _ collection: NSCollectionView, willDisplaySupplementaryView view: NSView,
        forElementKind kind: NSCollectionView.SupplementaryElementKind, at indexPath: IndexPath
    ) {
        guard let holder = (view as? AppKitItemSupplement)?.holder, let identity = supplement(kind, at: indexPath)
        else { return }
        holders.show(identity, in: holder)
    }

    func collectionView(
        _ collection: NSCollectionView, didEndDisplayingSupplementaryView view: NSView,
        forElementOfKind kind: NSCollectionView.SupplementaryElementKind, at indexPath: IndexPath
    ) {
        guard let holder = (view as? AppKitItemSupplement)?.holder else { return }
        holders.endShowing(in: holder)
    }

    func collectionView(_ collection: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
        userSelected()
    }

    func collectionView(_ collection: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) {
        userSelected()
    }

    /// Tells the tree every item selected now.
    private func userSelected() {
        holders.userSelected(collection.selectionIndexPaths.compactMap { source.itemIdentifier(for: $0) })
    }

    // MARK: - Acts

    /// Scrolls until the item of `identity` stands where `alignment` says; nearest scrolls only where it is not wholly
    /// in view, the shorter way. The place is worked out from the item's frame as the layout holds it once the cells
    /// around it are measured - AppKit's own scroll to an item goes by the sizes it estimated.
    /// Design: docs/design/platforms/appkit/items.md#scrolling-to-an-item
    func scroll(to identity: String, alignment: ScrollAlignment, answering call: HostActCall?) {
        holders.scroll(to: identity, alignment: alignment, answering: call)
        glides += 1
        gliding = false
        guard let indexPath = source.indexPath(for: identity) else { return }
        guard !ItemsScrollTarget.glides(reducingMotion: reducesMotion()) else {
            // An item standing where it was asked already glides nowhere: it stands as it is.
            guard let target = target(of: indexPath, alignment: alignment) else { return settle() }
            gliding = true
            return glide(to: target)
        }
        collection.scrollToItems(at: [indexPath], scrollPosition: layoutShape.isAcross ? .left : .top)
        layoutSubtreeIfNeeded()
        settle()
    }

    /// Glides the clip view to `target`, the item stood again as the glide ends - unless another glide, or the user,
    /// took over.
    private func glide(to target: NSPoint) {
        glides += 1
        let glide = glides
        NSAnimationContext.runAnimationGroup({ _ in
            scroller.contentView.animator().setBoundsOrigin(target)
        }, completionHandler: { [weak self] in
            // AppKit ends an animation group on the main thread.
            MainActor.assumeIsolated {
                guard let self, glide == self.glides else { return }
                self.gliding = false
                self.settle()
            }
        })
    }

    /// Whether a scroll the program asked for glides now, which stands its item again as it stops; and how many
    /// glides began, so a glide another took over stands nothing.
    private var gliding = false
    private var glides = 0

    /// Stands the item the program scrolled to where its alignment says, from the frames the layout holds now - and
    /// so after every pass that brings cells their entries, while the host layer holds it.
    /// Design: docs/design/platforms/appkit/items.md#scrolling-to-an-item
    private func settle() {
        guard !gliding, let scrolledTo = holders.laidOut(), let indexPath = source.indexPath(for: scrolledTo.identity),
              let target = target(of: indexPath, alignment: scrolledTo.alignment)
        else { return }
        scroller.contentView.scroll(to: target)
        scroller.reflectScrolledClipView(scroller.contentView)
        layoutSubtreeIfNeeded()
        scrolled()
        // The stand makes cells whose entries stand built already, which no later pass tells: counted at once.
        guard let again = holders.laidOut(), holders.scrollTarget == nil,
              let place = self.target(of: indexPath, alignment: again.alignment) else { return }
        scroller.contentView.scroll(to: place)
        scroller.reflectScrolledClipView(scroller.contentView)
    }

    /// Whether the user's hand, or its momentum, moves the list now.
    private var isScrolledLive = false

    @objc private func userScrolled() { isScrolledLive = false }

    @objc private func userScrolls() {
        isScrolledLive = true
        userTakes()
    }

    /// The user moved the list, a step of a live scroll or a notch of a wheel, which stands in none: what was on its way back is
    /// given up, and stands where the records' coming left it at once (`leave`).
    @objc private func userMoved() { userTakes() }

    /// The user takes the list: where it stands is theirs.
    private func userTakes() {
        glides += 1
        gliding = false
        holders.userScrolled()
    }

    /// Where the clip view stands for the item at `indexPath` to stand where `alignment` says, within reach; nil where
    /// the item is nowhere, or where it stands wholly in view and the alignment is nearest.
    private func target(of indexPath: IndexPath, alignment: ScrollAlignment) -> NSPoint? {
        guard let item = collection.layoutAttributesForItem(at: indexPath)?.frame else { return nil }
        let visible = scroller.contentView.bounds
        let size = collection.frame.size
        let across = layoutShape.isAcross
        // Within the room the bars over the list leave it, its offsets counted from the clip view's.
        let (before, after) = across ? (clearance.left, clearance.right) : (clearance.top, clearance.bottom)
        let (start, length, side, now) = across
            ? (item.minX, item.width, visible.width, visible.minX)
            : (item.minY, item.height, visible.height, visible.minY)
        let content = across ? size.width : size.height
        guard let offset = alignment.offset(
            of: start, length: length, side: side, content: content, before: before, after: after, at: now)
        else { return nil }
        return across ? NSPoint(x: offset, y: visible.minY) : NSPoint(x: visible.minX, y: offset)
    }

    // MARK: - For the tests

    /// The items AppKit holds selected, in the order they show.
    var selectedForTesting: [String] {
        let selected = Set(collection.selectionIndexPaths.compactMap { source.itemIdentifier(for: $0) })
        return holders.identities.filter(selected.contains)
    }

    /// How many items AppKit lets the user select.
    var modeForTesting: SelectionMode {
        collection.isSelectable ? (collection.allowsMultipleSelection ? .multiple : .single) : .none
    }

    /// The item at `place` among all the items selected, or let go where it was selected and many may be -
    /// as a click does.
    func chooseForTesting(_ place: Int) {
        let items = holders.entries.sections.flatMap(\.items)
        guard collection.isSelectable, items.indices.contains(place),
              let indexPath = source.indexPath(for: items[place]) else { return }
        if collection.selectionIndexPaths.contains(indexPath), collection.allowsMultipleSelection {
            collection.deselectItems(at: [indexPath])
            collectionView(collection, didDeselectItemsAt: [indexPath])
        } else {
            let before = collection.allowsMultipleSelection ? collection.selectionIndexPaths : []
            collection.selectionIndexPaths = before.union([indexPath])
            collectionView(collection, didSelectItemsAt: [indexPath])
        }
    }

    /// The item of `identity` opened, as a double-click on it does.
    /// A click let go on the item at `indexPath` - the `count`th of its run - after AppKit selected for it: it opens
    /// what the click left selected (`ItemsTap.opens`).
    private func clicked(_ indexPath: IndexPath, count: Int) {
        guard let identity = holders.pressEnded(on: source.itemIdentifier(for: indexPath)) else { return }
        let selected = collection.selectionIndexPaths.compactMap { source.itemIdentifier(for: $0) }
        if ItemsTap.opens(identity, in: holders.selectionMode, selected: selected, count: count) {
            holders.userActivated(identity)
        }
    }

    /// A quick run of `count` clicks on the item of `identity`, each pressed and let go at its middle and handed to
    /// the collection as AppKit's window hands them; false where the item shows no cell.
    func clickForTesting(_ identity: String, count: Int) -> Bool {
        guard let indexPath = source.indexPath(for: identity), let window = collection.window,
              let cell = collection.item(at: indexPath)?.view else { return false }
        let point = cell.convert(NSPoint(x: cell.bounds.midX, y: cell.bounds.midY), to: nil)
        for click in 1...max(count, 1) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                guard let event = NSEvent.mouseEvent(
                    with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: click,
                    pressure: type == .leftMouseDown ? 1 : 0)
                else { return false }
                if type == .leftMouseDown { collection.mouseDown(with: event) } else { collection.mouseUp(with: event) }
            }
        }
        return true
    }

    /// Scrolls to `target`, kept within reach.
    func scrollForTesting(to target: Point) {
        layoutSubtreeIfNeeded()
        let size = collection.frame.size
        let visible = scroller.contentView.bounds.size
        // `target` counts from the first item kept clear, as the list says where it stands.
        let native = SafeAreaArithmetic.native(offset: target, clearance: clearance)
        let (left, top) = (clearance.left, clearance.top)
        scroller.contentView.scroll(to: NSPoint(
            x: RangeArithmetic.clamped(native.x, lower: -left, upper: max(-left, size.width + clearance.right - visible.width)),
            y: RangeArithmetic.clamped(native.y, lower: -top, upper: max(-top, size.height + clearance.bottom - visible.height))))
        scroller.reflectScrolledClipView(scroller.contentView)
        layoutSubtreeIfNeeded()
        scrolled()
    }
}
#endif
