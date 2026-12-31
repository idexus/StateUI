// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A NavigationStack: libadwaita's `AdwNavigationView`, each page in a frame with its own header bar, pushed and
/// popped as the path changes - with GTK's slide, its back button, its swipe and its keys.
/// Design: docs/design/platforms/gtk/pages.md#a-navigation-stack
@MainActor
final class GTKNavigationStackView: GTKLayoutView {
    /// Says the user took the top page away, handed how many pages remain.
    var onPopped: ((Int) -> Void)?

    /// The pages the view holds, bottom first, each in its frame and its navigation page.
    private(set) var stack: [(bars: GTKPageBars, page: GTKWidget)] = []

    private let navigation = GTKWidgetView { adw_navigation_view_new() }

    /// The pages' titles as the tree says them, in the pages' order - what a page pushed is named before its chrome
    /// is composed.
    var titles: [String] = []

    override init() {
        super.init()
        navigation.placingLayout = self
        setChildren([navigation])
        connectSignal(UnsafeMutableRawPointer(navigation.widget), "popped", number: number) { _, page, data in
            nonisolated(unsafe) let page = page
            MainActor.assumeIsolated {
                (GTKView.find(viewNumber(data)) as? GTKNavigationStackView)?.popped(page?.assumingMemoryBound(to: GtkWidget.self))
            }
        }
    }

    /// The frame of every page, bottom first.
    var pageBars: [GTKPageBars] { stack.map(\.bars) }

    /// The pages as the host layer says they change (`StackPathChange`) - pushed, the last arriving; popped to the
    /// pages that stay; replaced otherwise - each as the program's move.
    /// Design: docs/design/host/pages.md#a-path-that-changes
    @discardableResult
    override func setItems(_ items: [GTKLayoutChild]) -> Bool {
        let pages = items.map(\.view)
        guard let change = StackPathChange.of(from: stack.map(\.bars.page), to: pages, same: ===) else { return false }
        for page in pages { page.placingLayout = nil }

        ProgramWrite.perform {
            switch change {
            case .push:
                // Pages joining under the last stand at once, the last arrives over them.
                let top = pages.count - 1
                adw_navigation_view_set_animate_transitions(navigation.widget.opaque, 0)
                for index in stack.count..<top {
                    stack.append(entry(for: pages[index], at: index))
                    adw_navigation_view_push(navigation.widget.opaque, stack[index].page.of(AdwNavigationPage.self))
                }
                adw_navigation_view_set_animate_transitions(navigation.widget.opaque, 1)
                stack.append(entry(for: pages[top], at: top))
                adw_navigation_view_push(navigation.widget.opaque, stack[top].page.of(AdwNavigationPage.self))
            case .pop(let staying):
                adw_navigation_view_pop_to_page(
                    navigation.widget.opaque, stack[staying - 1].page.of(AdwNavigationPage.self))
                letGo(stack[staying...].map(\.page))
                stack.removeLast(stack.count - staying)
            case .replace:
                let previous = stack
                stack = pages.enumerated().map { index, page in
                    previous.first { $0.bars.page === page } ?? entry(for: page, at: index)
                }
                let going = previous.map(\.page).filter { page in !stack.contains { $0.page == page } }
                let focused = takeFocus(from: going)
                var natives = stack.map { Optional($0.page.of(AdwNavigationPage.self)) }
                adw_navigation_view_replace(navigation.widget.opaque, &natives, Int32(natives.count))
                if focused, let top = stack.last?.page { _ = gtk_widget_child_focus(top, GTK_DIR_TAB_FORWARD) }
                letGo(going)
            }
        }
        invalidateMeasurements()
        return true
    }

    /// A page in a frame, in a navigation page of its own, named as the tree names it (`name(ofPage:)`).
    private func entry(for page: GTKView, at index: Int) -> (bars: GTKPageBars, page: GTKWidget) {
        let bars = GTKPageBars(page: page)
        let native = adw_navigation_page_new(
            bars.widget, Self.name(ofPage: titles.indices.contains(index) ? titles[index] : ""))!.of(GtkWidget.self)
        g_object_ref_sink(native)
        return (bars, native)
    }

    /// The name libadwaita holds for a page titled `title`: the title, else the application's name, else a space -
    /// libadwaita asks every page for one.
    static func name(ofPage title: String, application: String? = nil) -> String {
        let application = application ?? g_get_application_name().map { String(cString: $0) } ?? ""
        return !title.isEmpty ? title : !application.isEmpty ? application : " "
    }

    /// Names a page, for its header bar and for assistive technology, and says whether the user may take it away.
    func describe(_ bars: GTKPageBars, title: String, canPop: Bool) {
        guard let native = stack.first(where: { $0.bars === bars })?.page else { return }
        adw_navigation_page_set_title(native.of(AdwNavigationPage.self), Self.name(ofPage: title))
        adw_navigation_page_set_can_pop(native.of(AdwNavigationPage.self), canPop ? 1 : 0)
    }

    /// A page left the view: the program's pop is its write's echo; the user's - the back button, the swipe, the
    /// keys - says how many remain.
    private func popped(_ page: GTKWidget?) {
        guard !ProgramWrite.isWriting, let index = stack.firstIndex(where: { $0.page == page }) else { return }
        letGo(stack[index...].map(\.page))
        stack.removeLast(stack.count - index)
        onPopped?(stack.count)
    }

    /// Takes the window's focus out of `pages` before they are replaced away - whether one held it.
    /// Design: docs/design/platforms/gtk/pages.md#a-page-replaced-with-the-focus-in-it
    private func takeFocus(from pages: [GTKWidget]) -> Bool {
        guard let root = gtk_widget_get_root(navigation.widget), let focus = gtk_root_get_focus(root),
              pages.contains(where: { focus == $0 || gtk_widget_is_ancestor(focus, $0) != 0 }) else { return false }
        gtk_root_set_focus(root, nil)
        return true
    }

    /// Lets go of navigation pages the view no longer holds - libadwaita keeps its own while it shows one going - and
    /// every widget in them with them.
    private func letGo(_ pages: [GTKWidget]) {
        for page in pages { g_object_unref(page) }
    }

    /// Takes the top page away as the user's back does; whether there was one below it.
    func popByUser() -> Bool {
        adw_navigation_view_pop(navigation.widget.opaque) != 0
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        navigation.measure(width: width, height: height)
    }

    override func arrange(in bounds: Rect) {
        navigation.layout(bounds)
    }

    override func detach() {
        super.detach()
        onPopped = nil
    }

    isolated deinit {
        for entry in stack { g_object_unref(entry.page) }
    }
}
