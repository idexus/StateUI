// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An ItemsView: UIKit's own collection view over the list's identities, a cell holding each entry's subtree as the
/// collection asks for it (`ItemHolders`). UIKit scrolls, reuses its cells, selects and tells VoiceOver; StateUI
/// builds what a cell holds.
/// Design: docs/design/platforms/uikit/items.md
@MainActor
final class UIKitItemsView: UIView, UICollectionViewDelegate, UIKitRefreshing, UIKitPageScroller {
    let holders: ItemHolders
    private(set) var collection: UICollectionView

    /// Where the list stood as the program's item was last stood, while the list has moved nowhere since.
    private var stoodAt: CGPoint?

    /// The entry held in its place since the records changed: how far past the list's offset it is to begin, where in the content
    /// it began and the offset then - while nobody but UIKit has moved the list since.
    private var keptEntry: (identity: String, past: Double, begins: Double, offset: Double)?
    private(set) lazy var refresh = UIKitRefresh(collection)
    private var source: UICollectionViewDiffableDataSource<String, String>!
    private var layout = ItemsLayout.list()
    private var mode = SelectionMode.none

    /// Whether the layout stands the list's own header and footer - which UIKit fixes as the layout is made.
    private var framed = (header: false, footer: false)

    /// Whether each group stands a header and a footer, as last applied.
    private var groupsFramed: [Bool] = []

    /// Whether the motion of a scroll the tree asks for is left out.
    private let reducesMotion: () -> Bool

    init(holders: ItemHolders, reducesMotion: @escaping () -> Bool) {
        self.holders = holders
        self.reducesMotion = reducesMotion
        let entering = UIKitEnteringCollection(frame: .zero, collectionViewLayout: UICollectionViewFlowLayout())
        collection = entering
        super.init(frame: .zero)
        entering.laidOut = { [weak self] in self?.standAgain() }
        collection.backgroundColor = .clear
        // What it keeps clear of the bars over it is the page's word (`keepClear`), never UIKit's own guess.
        collection.contentInsetAdjustmentBehavior = .never
        // A drag takes the keyboard down with the finger. Design: docs/design/types/keyboard.md#the-keyboard-down
        collection.keyboardDismissMode = .interactive
        collection.allowsSelection = false
        collection.delegate = self
        collection.setCollectionViewLayout(madeLayout(layout), animated: false)
        addSubview(collection)
        source = makeSource()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitItemsView is made in code")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let resized = collection.frame.size != bounds.size
        if collection.frame != bounds { collection.frame = bounds }
        holders.showing(shownIdentities)
        guard resized else { return }
        // At its end it stays there, before its cells are laid out in the room: the last would end showing and come back.
        // The item the program scrolled to stands again.
        let size = Size(width: bounds.width, height: bounds.height)
        let turn = room.turned(to: size, standing: kept.stands(collection), within: 1)
        if let turn, turn.end != nil || turn.wasAtEnd && holders.endStands, !gliding, !glideOwed {
            if holders.keepsItsEnd() { return settle() }
            // Its entries stand in other rows in the new width: its end is known once they do.
            if turn.end == nil { collection.layoutIfNeeded() }
            let end = turn.end ?? kept.stands(collection).reach
            return collection.setContentOffset(kept.native(of: end), animated: false)
        }
        roomChanged()
    }

    /// The room its items stand in.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    private var room = ScrollerRoom()

    /// As wide as it is offered and as tall as nothing asks: its room is what its layout gives it.
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        CGSize(width: size.width < .greatestFiniteMagnitude ? size.width : 0, height: 0)
    }

    // MARK: - A page's scroller

    /// What the list keeps clear of the bars over it, where it is its page's scroller (`UIKitScrollClearance`).
    private let kept = UIKitScrollClearance()

    var scroller: UIScrollView { collection }

    var scrollClearances = ScrollClearances()

    /// Keeps `clearance` clear: its first and last items scroll out from under the bars, its end kept as they grow.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    func applyClearance(_ clearance: Clearance) {
        guard clearance != holders.viewportInsets else { return }
        let (sides, place) = (sides(of: layout), place)
        holders.viewportInsets = clearance
        // A new inset ends a glide under way, and UIKit tells that as the glide's end: the glide takes the inset alone,
        // is owed still, and sets out again to its item in the room the inset leaves.
        let glides = gliding || glideOwed
        keeping = true
        // UIKit may still be taking a list at its end back by what its rows measured short of their estimate, from wherever it
        // stands: that ends here, and the user's own motion never does.
        // Design: docs/design/platforms/uikit/items.md#the-layout
        if case .end? = place, !glides, !collection.isTracking, !collection.isDecelerating {
            collection.setContentOffset(collection.contentOffset, animated: false)
        }
        let turned = self.sides(of: layout) != sides
        if turned { collection.setCollectionViewLayout(madeLayout(layout), animated: false) }
        let ends = layout.parts(of: clearance).ends
        if glides { kept.inset(ends, on: collection) } else { kept.keep(ends, on: collection) { $0() } }
        keeping = false
        if glides { (gliding, glideOwed) = (false, true) }
        if turned, !glides, let place, takes(place) { return }
        roomChanged()
    }

    /// Where the list stands, by what it shows and by no number: at its start, at its end, or its first item in sight and how far
    /// past what the list keeps clear it begins. A layout made anew guesses each item's height again, so the same offset
    /// is another item's.
    /// Design: docs/design/platforms/uikit/items.md#the-layout
    private enum Place {
        case start, end
        case item(IndexPath, past: Double)
    }

    private var place: Place? {
        let (standing, reach) = kept.stands(collection)
        if along(standing) <= 1 { return .start }
        if along(reach) - along(standing) <= 1 { return .end }
        let top = start
        return collection.indexPathsForVisibleItems.sorted().lazy.compactMap { path -> Place? in
            guard let frame = self.collection.layoutAttributesForItem(at: path)?.frame else { return nil }
            let (begins, ends) = self.layout.isAcross ? (frame.minX, frame.maxX) : (frame.minY, frame.maxY)
            return ends > top ? .item(path, past: begins - top) : nil
        }.first
    }

    private func along(_ point: Point) -> Double { layout.isAcross ? point.x : point.y }

    /// Where along the content the list's first sight past what it keeps clear is.
    private var start: Double {
        layout.isAcross ? collection.contentOffset.x + collection.contentInset.left
            : collection.contentOffset.y + collection.contentInset.top
    }

    /// Stands the list at `place` in its layout made anew, within its reach, the items it brings in sight measured on the way.
    /// Whether it stands for good: at its end the room's own rule holds it.
    private func takes(_ place: Place) -> Bool {
        let atEnd = if case .end = place { true } else { false }
        if atEnd, holders.keepsItsEnd() {
            settle()
            return true
        }
        for _ in 0..<10 {
            collection.layoutIfNeeded()
            let (standing, reach) = kept.stands(collection)
            let wanted: Double
            switch place {
            // One pulled past its start, a refresh under way, stays pulled.
            case .start: wanted = min(0, along(standing))
            case .end: wanted = along(reach)
            case .item(let path, let past):
                guard let frame = collection.layoutAttributesForItem(at: path)?.frame else { return false }
                let begins = layout.isAcross ? frame.minX : frame.minY
                wanted = RangeArithmetic.clamped(along(standing) + begins - past - start, lower: 0, upper: along(reach))
            }
            let away = wanted - along(standing)
            guard abs(away) > 0.5 else { break }
            var offset = collection.contentOffset
            if layout.isAcross { offset.x += away } else { offset.y += away }
            collection.contentOffset = offset
        }
        return atEnd
    }

    /// What the list keeps clear at the sides of its way, between which its layout lays the items.
    /// Design: docs/design/host/items.md#between-the-sides
    private func sides(of layout: ItemsLayout) -> NSDirectionalEdgeInsets {
        let kept = layout.parts(of: holders.viewportInsets).sides
        let mirrored = collection.effectiveUserInterfaceLayoutDirection == .rightToLeft
        return NSDirectionalEdgeInsets(
            top: kept.top, leading: mirrored ? kept.right : kept.left,
            bottom: kept.bottom, trailing: mirrored ? kept.left : kept.right)
    }

    /// Whether the list is taking a new inset, which ends a glide with no end of the glide's own.
    private var keeping = false

    /// The list's room changed - its size, or what it keeps clear of the bars over it: the item the program scrolled
    /// to stands again where it put it (`ItemHolders.roomChanged`), a glide the change cut short going on from where it
    /// stopped.
    /// Design: docs/design/platforms/uikit/items.md#scrolling-to-an-item
    private func roomChanged() {
        guard let target = holders.roomChanged() else { return }
        guard !gliding, !glideOwed else { return glide(to: target) }
        collection.layoutIfNeeded()
        stand(target, animated: false)
    }

    // MARK: - What the tree says

    /// The entries, the layout, how many may be selected and which are.
    func apply(layout: ItemsLayout, mode: SelectionMode) {
        if holders.bringItem == nil {
            holders.bringItem = { [weak self] identity in
                guard let self else { return }
                keptEntry = nil
                _ = stand(ItemsScrollTarget(identity: identity, alignment: .start), animated: false)
            }
            holders.shiftContent = { [weak self] delta in
                guard let self else { return }
                keptEntry = nil
                // UIKit takes an offset past the list's end or before its start as it is given.
                let (standing, reach) = kept.stands(collection)
                let moved = ScrollArithmetic.moved(standing, by: delta, across: self.layout.isAcross, reach: reach)
                collection.setContentOffset(kept.native(of: moved), animated: false)
            }
            holders.keptEntryStands = { [weak self] identity in
                guard let self else { return }
                keptEntry = nil
                if let identity, let begins = begins(identity) { holdPlace(of: identity, past: begins - offset) }
            }
        }
        // UIKit takes no snapshot while it asks for a view: a change rendered meanwhile stands once it has the view.
        // Design: docs/design/platforms/uikit/items.md#a-cell-asked-for
        guard !asking else { return wait(applying: (layout, mode)) }
        let changes = holders.takeEntries()
        let framed = (header: holders.entries.header != nil, footer: holders.entries.footer != nil)
        if layout != self.layout { keptEntry = nil }
        if layout != self.layout || framed != self.framed {
            self.layout = layout
            self.framed = framed
            collection.setCollectionViewLayout(madeLayout(layout), animated: false)
            kept.keep(layout.parts(of: holders.viewportInsets).ends, on: collection) { $0() }
        }
        if let changes {
            applyEntries(changes)
        }
        if mode != self.mode {
            self.mode = mode
            collection.allowsSelection = mode != .none
            collection.allowsMultipleSelection = mode == .multiple
            collection.allowsFocus = mode == .single
            collection.selectionFollowsFocus = mode == .single
        }
        select(holders.selected)
    }

    /// The identities as UIKit's snapshot, one section a group known by its name; a header or a footer is the
    /// section's own.
    private func applyEntries(_ changes: ItemsChanges) {
        var snapshot = NSDiffableDataSourceSnapshot<String, String>()
        for section in holders.entries.sections {
            snapshot.appendSections([section.identity])
            snapshot.appendItems(section.items, toSection: section.identity)
        }
        // A group's header or footer added or taken away changes the layout's shape; nothing else drops what the
        // layout measured. Design: docs/design/platforms/uikit/items.md#the-layout
        let groupsFramed = holders.entries.sections.flatMap { [$0.header != nil, $0.footer != nil] }
        let read = groupsFramed != self.groupsFramed ? read : nil
        if groupsFramed != self.groupsFramed {
            self.groupsFramed = groupsFramed
            collection.collectionViewLayout.invalidateLayout()
        }
        if asking { appliedWhileAskingForTesting += 1 }
        source.apply(snapshot, animatingDifferences: !changes.isEmpty && !reducesMotion())
        // What a group comes or goes after is held where it is, though the sizes before it are guessed and measured again.
        if holders.keepsPlace, let read, holders.stands(read.identity, after: changes) {
            holdPlace(of: read.identity, past: read.past)
            standAgain()
        }
    }

    /// Selects what the tree says is selected, as the program: nothing is told back.
    private func select(_ identities: [String]) {
        let wanted = Set(identities.compactMap { source.indexPath(for: $0) })
        let now = Set(collection.indexPathsForSelectedItems ?? [])
        guard wanted != now else { return }
        ProgramWrite.perform {
            for gone in now.subtracting(wanted) { collection.deselectItem(at: gone, animated: false) }
            for added in wanted.subtracting(now) { collection.selectItem(at: added, animated: false, scrollPosition: []) }
        }
    }

    /// The tree's entries changed: every cell shows the subtree its entry has now (`ItemHolders.childrenChanged`), and
    /// the item the program scrolled to stands again from the cells measured.
    func childrenChanged() {
        holders.childrenChanged()
        settle()
    }

    /// An entry's size would change: the cell holding it is measured again - none, for an entry still on its way
    /// into a cell, which measures it as it takes it.
    /// Design: docs/design/platforms/uikit/items.md#a-cell
    func remeasure(_ item: MountedElement) {
        guard let identity = holders.identity(of: item) else { return }
        (holders.holder(of: identity) as? UIKitItemHolder)?.forget()
    }

    /// The entries whose cells said, since the display's last commit, that their size may have changed.
    private var said: Set<String> = []

    /// Runs as a commit of the display is done, while anything was said before it.
    private lazy var committed: UIUpdateLink = {
        let link = UIUpdateLink(view: self)
        link.addAction(to: .afterCATransactionCommit) { [weak self] _, _ in self?.sayAgain() }
        link.isEnabled = false
        return link
    }()

    /// UIKit hears the cells' sizes twice before a commit and lets the rest fall: what still stands at another size than it
    /// asks for once the commit is done says so again.
    /// Design: docs/design/platforms/uikit/items.md#a-cell
    private func sayAgain() {
        committed.isEnabled = false
        let asked = said.sorted()
        said = []
        for identity in asked { (holders.holder(of: identity) as? UIKitItemHolder)?.sayAgain() }
    }

    // MARK: - The cells

    private func makeSource() -> UICollectionViewDiffableDataSource<String, String> {
        let cell = UICollectionView.CellRegistration<UIKitItemCell, String> { [weak self] cell, _, identity in
            self?.hold(identity, in: cell.holder)
        }
        let source = UICollectionViewDiffableDataSource<String, String>(collectionView: collection) {
            collection, indexPath, identity in
            collection.dequeueConfiguredReusableCell(using: cell, for: indexPath, item: identity)
        }
        let kinds = [UIKitItemsLayout.header, UIKitItemsLayout.footer, UIKitItemsLayout.listHeader,
                     UIKitItemsLayout.listFooter]
        let registrations = kinds.map { kind in
            UICollectionView.SupplementaryRegistration<UIKitItemSupplement>(elementKind: kind) { [weak self] view, kind, indexPath in
                guard let self, let identity = self.supplement(kind,
                    at: indexPath) else { return self?.holders.endShowing(in: view.holder) ?? () }
                self.hold(identity, in: view.holder)
            }
        }
        source.supplementaryViewProvider = { collection, kind, indexPath in
            guard let registration = zip(kinds, registrations).first(where: { $0.0 == kind })?.1 else { return nil }
            return collection.dequeueConfiguredReusableSupplementary(using: registration, for: indexPath)
        }
        return source
    }

    /// Holds the entry of `identity` in a cell, as the host layer keeps one cell an entry.
    private func hold(_ identity: String, in holder: UIKitItemHolder) {
        holder.across = layout.isAcross
        asking = true
        holder.collection = holders
        holder.said = { [weak self, weak holder] in
            guard let self, let identity = holder?.identity else { return }
            said.insert(identity)
            committed.isEnabled = true
        }
        holders.hold(identity, in: holder)
        asking = false
    }

    /// Whether the collection is asking for a cell or a supplement now, its entry built for it as it waits.
    private var asking = false

    /// What a change rendered while the collection asked for a view brings, done once it has the view: the layout
    /// and selection to apply, and whether the item scrolled to stands again.
    private var waiting: (applying: (layout: ItemsLayout, mode: SelectionMode)?, settles: Bool)?

    private func wait(applying: (layout: ItemsLayout, mode: SelectionMode)? = nil, settles: Bool = false) {
        if waiting == nil { Task { @MainActor [weak self] in self?.doWaiting() } }
        waiting = (applying ?? waiting?.applying, settles || waiting?.settles == true)
    }

    private func doWaiting() {
        guard let waiting else { return }
        self.waiting = nil
        if let applying = waiting.applying { apply(layout: applying.layout, mode: applying.mode) }
        if waiting.settles { settle() }
    }

    /// The snapshots applied while the collection asked for a view; read by a test.
    private(set) var appliedWhileAskingForTesting = 0

    /// The identity of the header or footer of `kind` at `indexPath`.
    private func supplement(_ kind: String, at indexPath: IndexPath) -> String? {
        let entries = holders.entries
        switch kind {
        case UIKitItemsLayout.listHeader: return entries.header
        case UIKitItemsLayout.listFooter: return entries.footer
        default:
            guard entries.sections.indices.contains(indexPath.section) else { return nil }
            let section = entries.sections[indexPath.section]
            return kind == UIKitItemsLayout.header ? section.header : section.footer
        }
    }

    /// The identities UIKit shows now.
    private var shownIdentities: [String] {
        collection.indexPathsForVisibleItems.compactMap { source.itemIdentifier(for: $0) }
    }

    // MARK: - What the user does

    /// An item coming on screen holds its entry - UIKit shows again, without asking for it, a cell that ended
    /// showing the item a moment before and let it go - and may be near the end.
    /// Design: docs/design/platforms/uikit/items.md#one-cell-an-entry
    func collectionView(
        _ collection: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath
    ) {
        guard let identity = source.itemIdentifier(for: indexPath) else { return }
        if let holder = (cell as? UIKitItemCell)?.holder {
            holder.across = layout.isAcross
            holders.show(identity, in: holder)
        }
        holders.showing(shownIdentities + [identity])
    }

    func collectionView(
        _ collection: UICollectionView, willDisplaySupplementaryView view: UICollectionReusableView,
        forElementKind kind: String, at indexPath: IndexPath
    ) {
        guard let holder = (view as? UIKitItemSupplement)?.holder, let identity = supplement(kind, at: indexPath)
        else { return }
        holder.across = layout.isAcross
        holders.show(identity, in: holder)
    }

    func collectionView(
        _ collection: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath
    ) {
        guard let holder = (cell as? UIKitItemCell)?.holder else { return }
        holders.endShowing(in: holder)
    }

    func collectionView(
        _ collection: UICollectionView, didEndDisplayingSupplementaryView view: UICollectionReusableView,
        forElementOfKind kind: String, at indexPath: IndexPath
    ) {
        guard let holder = (view as? UIKitItemSupplement)?.holder else { return }
        holders.endShowing(in: holder)
    }

    func collectionView(_ collection: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        userSelected()
    }

    func collectionView(_ collection: UICollectionView, didDeselectItemAt indexPath: IndexPath) {
        userSelected()
    }

    /// A tap extends a selection of many: UIKit selects the item alone where it performs a primary action.
    func collectionView(_ collection: UICollectionView, canPerformPrimaryActionForItemAt indexPath: IndexPath) -> Bool {
        ItemsTap.opens(in: mode)
    }

    func collectionView(_ collection: UICollectionView, performPrimaryActionForItemAt indexPath: IndexPath) {
        guard let identity = source.itemIdentifier(for: indexPath) else { return }
        holders.userActivated(identity)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        holders.showing(shownIdentities)
        scrollEdgesChanged()
    }

    /// Tells the tree every item selected now.
    private func userSelected() {
        let identities = (collection.indexPathsForSelectedItems ?? []).compactMap { source.itemIdentifier(for: $0) }
        holders.userSelected(identities)
    }

    // MARK: - Acts

    /// Scrolls until the item of `identity` stands where `alignment` says, by the host layer's rule
    /// (`ScrollAlignment.place`), within the room the collection's insets leave and within its reach - gliding there
    /// unless the user asks for less motion.
    /// Design: docs/design/platforms/uikit/items.md#scrolling-to-an-item
    func scroll(to identity: String, alignment: ScrollAlignment, answering call: HostActCall?) {
        holders.scroll(to: identity, alignment: alignment, answering: call)
        gliding = false
        glideOwed = ItemsScrollTarget.glides(reducingMotion: reducesMotion())
        settle()
    }

    /// Stands the item the program scrolled to, lays out what that brings into view, and stands it again from the
    /// cells measured - and so after every pass that brings cells their entries, while the host layer holds it. A
    /// scroll still owing its glide glides there instead.
    /// Design: docs/design/platforms/uikit/items.md#scrolling-to-an-item
    private func settle() {
        guard !asking else { return wait(settles: true) }
        guard !gliding, let target = holders.scrollTarget else { return }
        guard !glideOwed else { return glide(to: target) }
        stand(target, animated: false)
        collection.layoutIfNeeded()
        if let target = holders.laidOut() { stand(target, animated: false) }
    }

    /// Glides to `target` where it can stand now; owed still where it cannot - an item come a moment ago and not
    /// laid out yet glides there once it is, never jumps.
    private func glide(to target: ItemsScrollTarget) {
        collection.layoutIfNeeded()
        gliding = stand(target, animated: true)
        guard !gliding else { return glideOwed = false }
        // An item standing where it was asked already glides nowhere: it stands as it is.
        guard let indexPath = source.indexPath(for: target.identity),
              collection.layoutAttributesForItem(at: indexPath) != nil else { return }
        glideOwed = false
        if let target = holders.laidOut() { stand(target, animated: false) }
    }

    /// Whether a scroll the program asked for glides now, which stands its item again as it stops.
    private var gliding = false

    /// Whether a scroll the program asked for to glide has not set out yet: its item could not stand.
    private var glideOwed = false

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        userScrolled()
    }

    /// The user tapped the status bar.
    func scrollViewDidScrollToTop(_ scrollView: UIScrollView) {
        userScrolled()
    }

    private func userScrolled() {
        (gliding, glideOwed) = (false, false)
        holders.userScrolled()
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        guard !keeping else { return }
        gliding = false
        settle()
    }

    /// The program's item, or the entry held since the records changed, stands where it was put though the rows before it
    /// take another room now: UIKit measures cells it makes ahead of the list's sight in its own time, and shifts what shows
    /// by what they turn out to be. A list anything else moved since is left where it is.
    /// Design: docs/design/platforms/uikit/items.md#scrolling-to-an-item
    private func standAgain() {
        // A bar come over the list moves its offset and nothing of what is read.
        guard !keeping, !gliding, !glideOwed else { return }
        if let target = holders.roomChanged() {
            if stoodAt == collection.contentOffset { stand(target, animated: false) }
        } else if let held = keptEntry, let begins = begins(held.identity) {
            // UIKit moves the list by what it measured before the entry, or by a part of it; any other move is the user's or the
            // program's, and lets the entry go.
            let (measured, moved) = (begins - held.begins, offset - held.offset)
            guard moved >= min(0, measured) - 0.5, moved <= max(0, measured) + 0.5 else { return holders.userScrolled() }
            let away = begins - offset - held.past
            if abs(away) > 0.5 { holders.shiftContent?(away) }
            // Where UIKit measured nothing, a slow hand's steps are counted from the same place, and add up to a move.
            if abs(away) > 0.5 || abs(measured) > 0.5 { holdPlace(of: held.identity, past: held.past) }
        }
    }

    /// Holds the entry of `identity` as far past the list's offset as `past` says, from where both stand now.
    private func holdPlace(of identity: String, past: Double) {
        keptEntry = begins(identity).map { (identity, past, $0, offset) }
    }

    /// The list's offset along its content, past what it keeps clear.
    private var offset: Double { along(kept.standing(of: collection)) }

    /// Where along the content the entry of `identity` begins, as the layout holds it now.
    private func begins(_ identity: String) -> Double? {
        frame(of: identity).map { layout.isAcross ? $0.minX : $0.minY }
    }

    /// The first entry in sight past what the list keeps clear, and how far past the list's offset it begins.
    private var read: (identity: String, past: Double)? {
        let top = start
        let kinds = [UIKitItemsLayout.listHeader, UIKitItemsLayout.header, UIKitItemsLayout.footer, UIKitItemsLayout.listFooter]
        let framing = kinds.flatMap { kind in
            collection.indexPathsForVisibleSupplementaryElements(ofKind: kind).compactMap { supplement(kind, at: $0) }
        }
        let shown = (shownIdentities + framing).compactMap { identity in frame(of: identity).map { (identity, $0) } }
        let first = shown.filter { (layout.isAcross ? $1.maxX : $1.maxY) > top }
            .min { layout.isAcross ? $0.1.minX < $1.1.minX : $0.1.minY < $1.1.minY }
        return first.map { ($0, (layout.isAcross ? $1.minX : $1.minY) - offset) }
    }

    /// Where the layout holds the entry of `identity`: an item, or a header or a footer the list shows.
    private func frame(of identity: String) -> CGRect? {
        if let path = source.indexPath(for: identity) { return collection.layoutAttributesForItem(at: path)?.frame }
        for kind in [UIKitItemsLayout.listHeader, UIKitItemsLayout.header, UIKitItemsLayout.footer, UIKitItemsLayout.listFooter] {
            for path in collection.indexPathsForVisibleSupplementaryElements(ofKind: kind)
            where supplement(kind, at: path) == identity {
                return collection.layoutAttributesForSupplementaryElement(ofKind: kind, at: path)?.frame
            }
        }
        return nil
    }

    /// Stands `target` where its alignment says from the frames the layout holds now; whether the collection moved.
    @discardableResult
    private func stand(_ target: ItemsScrollTarget, animated: Bool) -> Bool {
        defer { stoodAt = animated ? nil : collection.contentOffset }
        let alignment = target.alignment
        guard let indexPath = source.indexPath(for: target.identity),
              let item = collection.layoutAttributesForItem(at: indexPath)?.frame
        else { return false }
        let across = layout.isAcross
        let insets = collection.adjustedContentInset
        let (before, after) = across ? (insets.left, insets.right) : (insets.top, insets.bottom)
        let (bounds, size, standing) = (collection.bounds, collection.contentSize, collection.contentOffset)
        let (start, length, side, content, now) = across
            ? (item.minX, item.width, bounds.width, size.width, standing.x)
            : (item.minY, item.height, bounds.height, size.height, standing.y)
        guard let offset = alignment.offset(
            of: start, length: length, side: side, content: content, before: before, after: after, at: now)
        else { return false }
        var point = collection.contentOffset
        if across { point.x = offset } else { point.y = offset }
        guard point != collection.contentOffset else { return false }
        collection.setContentOffset(point, animated: animated)
        return true
    }

    // MARK: - The layout

    /// The layout `layout` says, over the cells' entries, a list's item swiping to its actions.
    private func madeLayout(_ layout: ItemsLayout) -> UICollectionViewCompositionalLayout {
        UIKitItemsLayout.make(
            layout, between: sides(of: layout), entries: { [holders] in holders.entries }, swipe: { [weak self] in self?.swipeActions(at: $0) })
    }

    /// The item's actions at `indexPath` as its swipe shows them: its context menu's (`ItemHolders.actions`); nil for
    /// none.
    private func swipeActions(at indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard let identity = source.itemIdentifier(for: indexPath) else { return nil }
        let actions = holders.actions(of: identity).map { entry in
            let action = UIContextualAction(style: entry.isDestructive ? .destructive : .normal, title: entry.title) {
                [weak element = entry.element] _, _, done in
                element?.uiKit.choose()
                done(true)
            }
            action.image = entry.icon.flatMap(UIKitRuntime.image)
            return action
        }
        return actions.isEmpty ? nil : UISwipeActionsConfiguration(actions: actions)
    }

    /// The swipe actions of `identity`'s item, as the list's swipe asks for them.
    func swipeActionsForTesting(_ identity: String) -> UISwipeActionsConfiguration? {
        source.indexPath(for: identity).flatMap(swipeActions(at:))
    }

    // MARK: - For the tests

    /// The items UIKit holds selected, in the order they show.
    var selectedForTesting: [String] {
        let selected = Set((collection.indexPathsForSelectedItems ?? []).compactMap { source.itemIdentifier(for: $0) })
        return holders.identities.filter(selected.contains)
    }

    /// How many items UIKit lets the user select.
    var modeForTesting: SelectionMode {
        collection.allowsSelection ? (collection.allowsMultipleSelection ? .multiple : .single) : .none
    }

    /// The item at `place` among all the items selected, or let go where it was selected and many may be -
    /// as a tap does.
    func chooseForTesting(_ place: Int) {
        let items = holders.entries.sections.flatMap(\.items)
        guard items.indices.contains(place), let indexPath = source.indexPath(for: items[place]) else { return }
        selectForTesting(indexPath)
    }

    /// A tap on the item of `identity`, as UIKit takes one: the collection selects it - or takes it away from a
    /// selection of many - then performs its primary action where it has one.
    func tapForTesting(_ identity: String) {
        guard let indexPath = source.indexPath(for: identity) else { return }
        selectForTesting(indexPath)
        if collectionView(collection, canPerformPrimaryActionForItemAt: indexPath) {
            collectionView(collection, performPrimaryActionForItemAt: indexPath)
        }
    }

    /// The item at `indexPath` selected as a tap selects it, told to the delegate as UIKit tells it.
    private func selectForTesting(_ indexPath: IndexPath) {
        guard collection.allowsSelection else { return }
        if collection.indexPathsForSelectedItems?.contains(indexPath) == true, collection.allowsMultipleSelection {
            collection.deselectItem(at: indexPath, animated: false)
            collectionView(collection, didDeselectItemAt: indexPath)
        } else {
            collection.selectItem(at: indexPath, animated: false, scrollPosition: [])
            collectionView(collection, didSelectItemAt: indexPath)
        }
    }

    /// Scrolls to `target`, kept within reach, and rests there: the cells it brings are measured, which may end the
    /// content nearer than UIKit guessed - past its end UIKit would set out on an animated way back.
    func scrollForTesting(to target: Point) {
        collection.layoutIfNeeded()
        // `target` counts from the first item kept clear, as the list says where it stands.
        let inset = collection.adjustedContentInset
        var native = CGPoint(x: target.x - inset.left, y: target.y - inset.top)
        for _ in 0..<10 {
            let (size, bounds) = (collection.contentSize, collection.bounds.size)
            let within = CGPoint(
                x: RangeArithmetic.clamped(native.x, lower: -inset.left, upper: max(-inset.left, size.width + inset.right - bounds.width)),
                y: RangeArithmetic.clamped(native.y, lower: -inset.top, upper: max(-inset.top, size.height + inset.bottom - bounds.height)))
            guard within != native || collection.contentOffset != within else { return }
            native = within
            collection.setContentOffset(within, animated: false)
            collection.layoutIfNeeded()
        }
    }
}
#endif
