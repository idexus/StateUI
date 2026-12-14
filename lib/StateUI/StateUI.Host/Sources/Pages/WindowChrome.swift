// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The one chrome a window composes from what it shows, the same on every host: its title and the line under it, the
/// way back, and what its visible path declares - the actions, what stands in the title's place, the bars' colors,
/// the menus - with the sidebar view it stands over, its sidebar's toggle and the title area its sidebar's page names
/// the application with: elements and values a host turns into its toolkit's chrome.
/// Design: docs/design/host/pages.md#the-windows-chrome
@_spi(Host) @MainActor public struct WindowChrome {
    /// The title of the page that names the window (`titledPage`), else the window's - an empty one says none; nil
    /// where neither names one, which leaves the host's own.
    public var title: String?

    /// Whether the chrome shows the title: false where the page naming the window says it shows none, which
    /// leaves the title naming the window to the system alone.
    public var showsTitle = true

    /// Where the title stands on the bar, as the page naming the window says: `.automatic` where it says nothing.
    public var titlePosition = TitlePosition.automatic

    /// The stack whose top page the way back takes, and the way back's words.
    public var back: (stack: MountedElement, title: String)?

    /// The actions the visible page declares, composed: under a sidebar view, its bar's detail pane.
    public var actions = ChromeActions()

    /// The actions in the sidebar's pane of the sidebar view's bar, from the sidebar's page; none while the sidebar is
    /// not shown, its pane's then standing among `actions`, or where the window shows no sidebar view.
    public var sidebarActions = ChromeActions()

    /// What stands in the title's place: the title view the visible page's path declares.
    public var center: MountedElement?

    /// The page's search on the window's one bar: the detail's, else the sidebar's part's - a window's bar holds one, a
    /// second left out and said once (`ChromeActions.secondSearchWords`).
    public var search: MountedElement?

    /// What names the application over the sidebar view's sidebar - its page's title area; nil where the window
    /// shows no sidebar view.
    public var titleArea: TitleArea?

    /// The bars' color - their material as a host that blurs nothing paints it: the nearest declared on the visible
    /// page's path.
    public var background: MemberValue?

    /// What the bars are made of: the nearest declared on the visible page's path; empty for the platform's own.
    public var material = HostMaterial(nil)

    /// The color of what stands on the bars: the nearest declared on the visible page's path.
    public var foreground: MemberValue?

    /// How the bars' buttons stand: the nearest declared on the visible page's path, `.automatic` where none is.
    public var barButtonStyle = BarButtonStyle.automatic

    /// How what scrolls under the bars shows at their edge: the nearest declared on the visible page's path.
    public var barScrollEdge = ScrollEdgeTreatment.automatic

    /// The room between the bars' groups: the nearest declared on the visible page's path; nil for the host's own.
    public var barGroupSpacing: Double?

    /// The menus the visible page's path declares, composed.
    public var menus = ChromeMenus()

    /// The sidebar view the window shows, whose bar the chrome is: its sidebar's part beside the detail's.
    public var sidebarView: MountedElement?

    /// Whether the chrome offers the toggle showing and hiding the sidebar view's sidebar: where the window shows one
    /// that does not say it offers none.
    public var showsSidebarToggle = false

    /// The chrome of `window` showing `arrangement`.
    public init(window: MountedElement, arrangement: MountedElement?) {
        let page = arrangement?.visiblePage
        title = Self.title(of: arrangement?.titledPage, in: window)
        showsTitle = arrangement?.titledPage?.value(.showsTitle)?.bool != false
        titlePosition = arrangement?.titledPage?.titlePosition ?? .automatic
        back = arrangement?.visibleBackStack.map { stack in
            (stack, stack.arrangedChildren.dropLast().last?.value(.backButtonTitle)?.string
                ?? window.tree?.core.chromeWords.back ?? "")
        }
        if let page { actions = page.chromeActions }
        if let sidebar = arrangement?.sidebarPage { sidebarActions = sidebar.chromeActions }
        center = page?.chromeTitleView
        search = actions.search ?? sidebarActions.search
        if actions.search != nil, sidebarActions.search != nil { Complaints.say(ChromeActions.secondSearchWords) }
        let area = arrangement?.sidebarPage?.titleArea(applicationName: window.tree?.core.applicationName ?? "")
        titleArea = area?.isEmpty == false ? area : nil
        (background, foreground) = page?.barColors ?? (nil, nil)
        material = page?.barMaterial ?? HostMaterial(nil)
        barButtonStyle = page?.barButtonStyle ?? .automatic
        barGroupSpacing = page?.barGroupSpacing
        barScrollEdge = page?.barScrollEdge ?? .automatic
        if let page { menus = page.chromeMenus }
        sidebarView = arrangement?.type == .sidebarView ? arrangement : nil
        showsSidebarToggle = sidebarView?.offersSidebarToggle ?? false
    }

    /// What names `window` while `page` names it (`titledPage`): the page's title, else the window's session's - an
    /// empty title says none; nil where neither says one, which leaves the host's own.
    /// Design: docs/design/host/pages.md#the-windows-chrome
    public static func title(of page: MountedElement?, in window: MountedElement?) -> String? {
        [page?.value(PageElementContract.title.token)?.string, window?.value(WindowContract.title.token)?.string]
            .lazy.compactMap { $0 }.first { !$0.isEmpty }
    }

    /// What names the application in the chrome: a title and a picture by name.
    public struct TitleArea: Equatable, Sendable {
        /// The title; nil where the bar says none.
        public let title: String?

        /// The picture beside the title; nil for none.
        public let icon: HostPicture?

        /// An area saying `title` and `icon`.
        public init(title: String?, icon: HostPicture?) {
            self.title = title
            self.icon = icon
        }

        /// Whether the area says nothing.
        public var isEmpty: Bool { title == nil && icon == nil }
    }

    /// Whether the chrome shows what an element of `type` moves on a frame in `changed`: a window's frame, an
    /// arrangement's bar colors, a page's words on its bar, a bottom view's edge - the chrome is composed again as
    /// they move.
    public static func follows(_ type: NodeType, changed: Set<PropertyKey>) -> Bool {
        followed.contains(type) || type == .page && !changed.isDisjoint(with: pageValues)
            || type == .bottomView && changed.contains(.scrollEdge)
    }

    private static let followed: Set<NodeType> = [.window, .navigationStack, .tabView, .sidebarView]

    /// What of a page the chrome shows - its title, where it stands and its picture, its way back, its bar and the
    /// back button's words: a change to one shows the chrome again, from a state too.
    public static let pageValues: Set<PropertyKey> = [
        PageElementContract.title.token, .icon, .showsBackButton, .showsCloseButton, .backButtonTitle,
        .showsNavigationBar, .showsTitle, .titlePosition,
    ]
}
