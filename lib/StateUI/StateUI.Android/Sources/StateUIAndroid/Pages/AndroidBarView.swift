// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A navigation stack's bar: Android's own toolbar, the host's `StateUIBar`.
/// Design: docs/design/platforms/android/pages.md#the-bar
@MainActor
final class AndroidBarView: AndroidView, SearchHolding {
    /// The view's click is its own - its buttons' - which a press on it leaves be; a toolbar standing in content
    /// is a view like any other, hearing the hand on its own room.
    override var ownsClick: Bool { !standsInContent }

    /// What the navigation button does.
    enum Navigation: Equatable {
        case none
        case back
        /// The sidebar's toggle, in the platform's own glyph.
        case sidebar
        /// The sheet the stack stands in closing.
        case close
    }

    /// What the bar says and shows: its title and the mark before it, its colors, its actions, and the page's menus
    /// behind its overflow.
    struct Content: Equatable {
        /// The title; nil where the page shows none, which leaves the bar's place for it empty.
        var title: String? = ""
        var mark: HostPicture?
        var background: MemberValue?
        var foreground: MemberValue?
        var navigation = Navigation.none
        /// What the button after the navigation button does: none, or the way back where the sidebar's toggle
        /// takes the navigation button.
        var afterNavigation = Navigation.none
        /// What the button at the bar's end does: none, or the sidebar's toggle.
        var endButton = Navigation.none
        var actions: [AndroidMenus.Item] = []
        var menus: [AndroidMenus.Entry] = []
        /// What each item is chosen for, in the order the menu numbers them.
        var targets: [AndroidMenus.Target] = []
    }

    /// The number each thing the bar offers is chosen by, its own while the bar offers it: a menu left open chooses what its
    /// row was shown for, though the bar's items are written anew under it. Below zero, where no place in the context menu a
    /// toolbar in content opens can be taken for one.
    /// Design: docs/design/platforms/android/pages.md#the-bar
    private var numbers: [AndroidMenus.Target: Int32] = [:]
    private var lastNumber: Int32 = 0

    /// What the bar offers under `number`; nil for nothing it offers now.
    func target(numbered number: Int) -> AndroidMenus.Target? {
        numbers.first { $0.value == number }?.key
    }

    /// What choosing one of the bar's own items does, handed its number.
    var onBarChose: ((Int) -> Void)?

    override func menuChose(_ item: Int) {
        item < 0 ? onBarChose?(item) : super.menuChose(item)
    }

    /// What the navigation button does when the user presses it.
    var onNavigation: (() -> Void)?

    /// What the button after the navigation button does when the user presses it.
    var onAfterNavigation: (() -> Void)?

    /// What the button at the bar's end does when the user presses it.
    var onEndButton: (() -> Void)?

    /// The elements the bar's items stand for, in the order its menu numbers them: the actions, then the menus'
    /// items.
    var items: [MountedElement] = []

    private(set) var content = Content()
    private var shown = false

    /// The page's search it shows, the field of its search action: held until the bar shows another or none, as one let
    /// go before would leave its magnifier.
    private(set) var search: AndroidView?

    /// The theme the bar's actions take their words from: Android's overlay for a dark bar - light words - or a
    /// light one, by the host layer's reading of the bar's color (`BandTextColor.light`); the activity's where the tree
    /// paints no bar.
    /// Design: docs/design/platforms/android/pages.md#the-bar
    enum Words: Int32 {
        case platform = 0, light = 1, dark = 2

        /// The words a bar painted `background` takes.
        init(on background: MemberValue?) {
            self = background.flatMap(BandTextColor.light(on:)).map { $0 ? .light : .dark } ?? .platform
        }
    }

    /// The theme the bar's actions take their words from, fixed as the bar is made.
    let words: Words

    /// Whether the bar is a toolbar standing in content: a view its layout measures; a stack's bar and a page's
    /// foot are placed by their holders.
    /// Design: docs/design/platforms/android/pages.md#a-toolbar-standing-in-content
    let standsInContent: Bool

    init(words: Words = .platform, standsInContent: Bool = false) {
        self.words = words
        self.standsInContent = standsInContent
        super.init { number in
            Java.new(JavaAPI.bar, JavaAPI.newBar, .object(AndroidRuntime.context), .long(number), .int(words.rawValue))
        }
    }

    /// A toolbar standing in content lets its element's gestures see the touches its buttons get, before they do.
    override func watchTouches(_ hearing: Hearing) {
        Java.call(reference, JavaAPI.watchBar, .object(listener.reference))
    }

    /// What a toolbar standing in content asks of its layout (`ToolbarRoom`), in pixels: the width offered by
    /// Android's own height for a bar, its own width where none is offered. Holding nothing it is hidden by the host
    /// layer's rule, and asked nothing.
    override func measure(width: Int32, height: Int32) -> (width: Int32, height: Int32) {
        let natural = super.measure(width: width, height: height)
        guard standsInContent else { return natural }
        let offered = AndroidViewConstants.mode(width) == AndroidViewConstants.unspecified
            ? nil : Double(AndroidViewConstants.size(width))
        let asked = ToolbarRoom.size(
            offered: offered,
            natural: Size(width: Double(natural.width), height: Double(natural.height)))
        return (AndroidPixels.size(asked.width), AndroidPixels.size(asked.height))
    }

    /// The background a toolbar standing in content is given as a view. It and the bar's ground are the one view's
    /// background: the bar's stands while it is given one, the view's own where it is not - whichever was written
    /// last.
    /// Design: docs/design/platforms/android/pages.md#a-toolbar-standing-in-content
    private var ownBackground: MemberValue?

    override func setBackground(_ value: MemberValue?) {
        guard standsInContent else { return super.setBackground(value) }
        ownBackground = value
        paintGround()
    }

    /// Paints the bar's ground, or - given none - the background of the view it is.
    private func paintGround() {
        super.setBackground(content.background ?? ownBackground)
    }

    /// Wears the ground a toolbar standing in content says; what it shows stays.
    func wear(background: MemberValue?) {
        var next = content
        next.background = background
        if next.title == "" { next.title = nil }
        show(next)
    }

    /// Shows `content`, writing only the parts that changed - every part on its first showing.
    func show(_ content: Content) {
        let previous = shown ? self.content : nil
        shown = true
        self.content = content
        func changed<Part: Equatable>(_ part: (Content) -> Part) -> Bool {
            previous.map { part($0) != part(content) } ?? true
        }
        let tint = content.foreground.flatMap(Self.argb) ?? 0

        // A color or a gradient, drawn as a view's background is - fitted to each size the bar is placed at.
        if changed(\.background) { paintGround() }
        if changed(\.title) || changed(\.foreground) {
            let title = content.title.flatMap(Java.string)
            Java.call(reference, JavaAPI.showBar, .object(title), .int(tint))
            Java.release(local: title)
        }
        if changed(\.navigation) || changed(\.foreground) { showNavigation(content.navigation, tint: tint) }
        if changed(\.afterNavigation) || changed(\.foreground) {
            showAfterNavigation(content.afterNavigation, tint: tint)
        }
        if changed(\.endButton) || changed(\.foreground) { showEndButton(content.endButton, tint: tint) }
        if changed(\.mark) {
            let bitmap = content.mark.flatMap(AndroidPictures.bitmap)
            withExtendedLifetime(bitmap) { Java.call(reference, JavaAPI.setBarMark, .object(bitmap?.reference)) }
        }
        if changed(\.actions) || changed(\.menus) || changed(\.foreground) || changed(\.targets) {
            let before = numbers
            numbers = [:]
            for target in content.targets where numbers[target] == nil {
                if before[target] == nil { lastNumber -= 1 }
                numbers[target] = before[target] ?? lastNumber
            }
            showActions(content.actions, menus: content.menus, numbers: content.targets.map { numbers[$0]! })
        }
    }

    private func showNavigation(_ navigation: Navigation, tint: Int32) {
        let said = CoreLink().chromeWords
        let (kind, description): (AndroidBarNavigation, String) = switch navigation {
        case .none: (.none, "")
        case .back: (.back, said.back)
        case .sidebar: (.sidebar, said.sidebar)
        case .close: (.close, said.close)
        }
        let words = Java.string(description)
        Java.call(reference, JavaAPI.setBarNavigation, .int(kind.rawValue), .int(tint), .object(words))
        Java.release(local: words)
    }

    /// The way back after the navigation button, or none.
    private func showAfterNavigation(_ button: Navigation, tint: Int32) {
        let said = CoreLink().chromeWords
        let (kind, description): (AndroidBarNavigation, String) = switch button {
        case .back: (.back, said.back)
        case .close: (.close, said.close)
        case .none, .sidebar: (.none, "")
        }
        let words = Java.string(description)
        Java.call(reference, JavaAPI.setBarAfterNavigation, .int(kind.rawValue), .int(tint), .object(words))
        Java.release(local: words)
    }

    /// The sidebar's toggle at the bar's end, in the platform's glyph, or none.
    private func showEndButton(_ button: Navigation, tint: Int32) {
        guard button == .sidebar else { return Java.call(reference, JavaAPI.setBarEndToggle, .int(tint), .object(nil)) }
        let words = Java.string(CoreLink().chromeWords.sidebar)
        Java.call(reference, JavaAPI.setBarEndToggle, .int(tint), .object(words))
        Java.release(local: words)
    }

    /// The actions as the bar's menu, each of the bar's groups a group of Android's menu, then the menus as its
    /// submenus behind the overflow, after a line where actions stand there too; an item chosen reaches
    /// `onBarChose` by its own of `numbers`.
    private func showActions(_ actions: [AndroidMenus.Item], menus: [AndroidMenus.Entry], numbers: [Int32]) {
        let parted = !menus.isEmpty && actions.contains { !$0.onBar }
        let grouped = actions.enumerated().flatMap { place, action -> [AndroidMenus.Entry] in
            place > 0 && action.group != actions[place - 1].group ? [.separator, .item(action)] : [.item(action)]
        }
        let entries = grouped + (parted ? [.separator] : []) + menus
        AndroidMenus.encoded(entries) { kinds, texts, pictures in
            Java.call(reference, JavaAPI.setBarActions, .object(kinds), .object(texts), .object(pictures),
                      .object(Java.ints(numbers)))
        }
    }

    /// The bar's own height for `width` points - unbounded where nil - in points.
    func height(width: Double?) -> Double {
        let widthSpec = width.map {
            AndroidViewConstants.spec(AndroidViewConstants.exactly, AndroidPixels.size($0, density: density))
        } ?? AndroidViewConstants.unspecified
        return Double(measure(width: widthSpec, height: AndroidViewConstants.unspecified).height) / density
    }

    /// Shows `view` as the page's search, the bar's search action after its actions - the magnifier, expanded into
    /// the field across the bar as it is pressed - or none for nil.
    /// Design: docs/design/platforms/android/pages.md#the-bars-search
    func showSearch(_ view: AndroidView?) {
        guard view !== search else { return }
        (search as? any BarHeldSearch)?.leaves(self)
        (view as? any BarHeldSearch)?.stands(on: self)
        search = view
        view?.forgetPlace()
        searchTurned()
    }

    /// Hands Android the search as it stands: its field, and whether its magnifier takes input as the field does.
    func searchTurned() {
        let words = Java.string(CoreLink().chromeWords.search)
        Java.call(reference, JavaAPI.setBarSearch, .object(search?.reference), .object(words))
        Java.release(local: words)
    }

    /// Lets its field go as another bar takes the search, holding none; what it draws around it is drawn again next time.
    /// Design: docs/design/host/pages.md#a-bars-search
    func letGoOfSearch() {
        showSearch(nil)
    }

    /// The user pressed the navigation button.
    override func clicked() {
        onNavigation?()
    }

    /// The user pressed one of the bar's own buttons apart from its navigation button.
    override func chose(_ place: Int) {
        switch AndroidBarButtonPlace(rawValue: Int32(place)) {
        case .afterNavigation: onAfterNavigation?()
        case .atEnd: onEndButton?()
        case nil: break
        }
    }

    override func detach() {
        super.detach()
        onBarChose = nil
        onNavigation = nil
        onAfterNavigation = nil
        onEndButton = nil
        items = []
        (search as? any BarHeldSearch)?.leaves(self)
        search = nil
    }
}
