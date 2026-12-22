// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// What a render changes of the windows' chrome: what it is made of, and nothing a page holds beside it.
@MainActor
final class RenderedChromeTests: XCTestCase {
    private let runtime = HostRuntime.still()

    override func setUp() async throws {
        runtime.tree.apply(Self.window(), complete: true)
        XCTAssertTrue(runtime.tree.takeChromeTouched(), "a first render makes the window")
    }

    /// A PAGE'S CONTENT CHANGED TOUCHES NO CHROME: its words, and a layout's children in a new order.
    func testAPagesContentChangedTouchesNoChrome() {
        var words = HostPatch(id: .named("words"), type: .text)
        words.properties[.text] = .string("changed")
        XCTAssertFalse(touches(Self.content(.changed([words]))), "the page's words")

        XCTAssertFalse(touches(Self.content(.changed([Self.cards(["b", "a"])]))), "cards in a new order")
    }

    /// WHAT THE CHROME IS MADE OF TOUCHES IT: the page's title, and what an action holds.
    func testWhatTheChromeIsMadeOfTouchesIt() {
        var page = HostPatch(id: .named("page"), type: .page)
        page.properties[PageElementContract.title.token] = .string("Drafts")
        XCTAssertTrue(touches(Self.window(page: page)), "the page's title")

        var words = HostPatch(id: .named("action words"), type: .text)
        words.properties[.text] = .string("Send")
        var action = HostPatch(id: .named("action"), type: .toolbarButton)
        action.children = .changed([words])
        var group = HostPatch(id: .named("group"), type: .toolbarGroup)
        group.children = .changed([action])
        XCTAssertTrue(touches(Self.content(.changed([Self.holder(.changed([group]))]))), "an action's words")
    }

    /// A DECLARATION MADE OR LET GO TOUCHES THE CHROME, however deep in the page it stands.
    func testADeclarationMadeOrLetGoTouchesTheChrome() {
        var menu = HostPatch(id: .named("menu"), type: .menuBar)
        menu.children = .arranged([])
        let words = HostPatch(id: .named("x"), type: .text)
        XCTAssertTrue(touches(Self.content(.changed([Self.holder(.arranged([words, Self.group(), menu]))]))), "made")
        XCTAssertTrue(touches(Self.content(.changed([Self.holder(.arranged([words, Self.group()]))]))), "let go")
    }

    /// A BOTTOM VIEW MADE OR LET GO TOUCHES THE CHROME, AND WHAT IT HOLDS CHANGED DOES NOT: its room lays what it holds
    /// as a page's own view, a word typed into it showing no bar again.
    func testABottomViewMadeOrLetGoTouchesTheChromeAndWhatItHoldsDoesNot() {
        let words = HostPatch(id: .named("x"), type: .text)
        var draft = HostPatch(id: .named("draft"), type: .text)
        var bar = HostPatch(id: .named("bar"), type: .bottomView)
        bar.children = .arranged([draft])
        XCTAssertTrue(touches(Self.content(.changed([Self.holder(.arranged([words, Self.group(), bar]))]))), "made")

        draft.properties[.text] = .string("Hello")
        var typed = HostPatch(id: .named("bar"), type: .bottomView)
        typed.children = .changed([draft])
        XCTAssertFalse(touches(Self.content(.changed([Self.holder(.changed([typed]))]))), "what it holds")

        XCTAssertTrue(touches(Self.content(.changed([Self.holder(.arranged([words, Self.group()]))]))), "let go")
    }

    /// CHILDREN IN A NEW ORDER TOUCH THE CHROME WHERE ONE HOLDS A DECLARATION: the actions stand in the order the
    /// page's tree gives them.
    func testChildrenInANewOrderTouchTheChromeWhereOneHoldsADeclaration() {
        let holder = HostPatch(id: .named("holder"), type: .stack)
        let (words, cards) = (HostPatch(id: .named("words"), type: .text), HostPatch(id: .named("cards"), type: .zStack))

        XCTAssertTrue(touches(Self.content(.arranged([words, holder, cards]))))
    }

    /// A BRANCH TURNED DISABLED TOUCHES THE CHROME WHERE IT HOLDS A DECLARATION, whose actions it disables.
    func testABranchTurnedDisabledTouchesTheChromeWhereItHoldsADeclaration() {
        var cards = Self.cards(["a", "b"])
        cards.properties[.isEnabled] = .bool(false)
        XCTAssertFalse(touches(Self.content(.changed([cards]))), "a branch holding none")

        var holder = HostPatch(id: .named("holder"), type: .stack)
        holder.properties[.isEnabled] = .bool(false)
        XCTAssertTrue(touches(Self.content(.changed([holder]))), "the branch holding the page's actions")
    }

    // MARK: - A window over a page

    /// A VIEW TURNING INTO A WRAPPER TOUCHES THE CHROME WHERE ITS OWN STRUCTURE HELD A DECLARATION: it declares for
    /// the page no longer.
    func testChangingTheContentRoleChangesTheChromePath() {
        var wrapper = HostPatch(id: .named("wrap"), type: .zStack)
        wrapper.children = .arranged([HostPatch(id: .named("body"), type: .text), Self.holder(.arranged([Self.group()]))])
        _ = touches(Self.content(.arranged([wrapper])))

        var role = HostPatch(id: wrapper.id, type: wrapper.type)
        role.wrapsContent = true
        XCTAssertTrue(touches(Self.content(.changed([role]))))
    }

    /// AN ACTION IN AN INSET'S LAYER CHANGED TOUCHES NO CHROME OF THE PAGE: it is no declaration of the page.
    func testChangingAnInsetsPrivateActionTouchesNoPageChrome() {
        var layer = HostPatch(id: .named("layer"), type: .zStack)
        layer.children = .arranged([Self.group()])
        var inset = HostPatch(id: .named("inset"), type: .safeAreaInset)
        inset.wrapsContent = true
        inset.children = .arranged([HostPatch(id: .named("body"), type: .text), layer])
        _ = touches(Self.content(.arranged([inset])))

        var words = HostPatch(id: .named("action words"), type: .text)
        words.properties[.text] = .string("Changed")
        var action = HostPatch(id: .named("action"), type: .toolbarButton)
        action.children = .changed([words])
        var group = HostPatch(id: .named("group"), type: .toolbarGroup)
        group.children = .changed([action])
        var changedLayer = HostPatch(id: .named("layer"), type: .zStack)
        changedLayer.children = .changed([group])
        var changedInset = HostPatch(id: .named("inset"), type: .safeAreaInset)
        changedInset.children = .changed([changedLayer])
        XCTAssertFalse(touches(Self.content(.changed([changedInset]))))
    }

    /// A VIEW TURNING INTO A WRAPPER TOUCHES THE CHROME WHERE ITS CONTENT HOLDS A DECLARATION: the declaration's depth
    /// moved, and with it its place on the bar.
    func testARoleTurnMovingADeclarationsDepthTouchesTheChrome() {
        var wrapper = HostPatch(id: .named("wrap"), type: .zStack)
        wrapper.children = .arranged([Self.holder(.arranged([Self.group()])), HostPatch(id: .named("decoration"), type: .text)])
        _ = touches(Self.content(.arranged([wrapper])))

        var role = HostPatch(id: wrapper.id, type: wrapper.type)
        role.wrapsContent = true
        XCTAssertTrue(touches(Self.content(.changed([role]))))
    }

    /// WHAT CHANGES IN AN INSET'S LAYER TOUCHES NO CHROME OF THE PAGE: its enablement turned, its holders put in
    /// another order.
    func testAnInsetsLayerTurningTouchesNoPageChrome() {
        var layer = HostPatch(id: .named("layer"), type: .zStack)
        layer.children = .arranged([Self.holder(.arranged([Self.group()])), HostPatch(id: .named("other"), type: .stack)])
        var inset = HostPatch(id: .named("inset"), type: .safeAreaInset)
        inset.wrapsContent = true
        inset.children = .arranged([HostPatch(id: .named("body"), type: .text), layer])
        _ = touches(Self.content(.arranged([inset])))

        var disabled = HostPatch(id: .named("layer"), type: .zStack)
        disabled.properties[.isEnabled] = .bool(false)
        var changedInset = HostPatch(id: .named("inset"), type: .safeAreaInset)
        changedInset.children = .changed([disabled])
        XCTAssertFalse(touches(Self.content(.changed([changedInset]))), "enablement turned")

        var reordered = HostPatch(id: .named("layer"), type: .zStack)
        reordered.children = .arranged([HostPatch(id: .named("other"), type: .stack), Self.holder(.arranged([Self.group()]))])
        changedInset.children = .changed([reordered])
        XCTAssertFalse(touches(Self.content(.changed([changedInset]))), "holders in another order")
    }

    /// AN INSET'S CONTENT REPLACED, ITS DECLARATION GONE WITH IT, TOUCHES THE CHROME: the page takes the group no
    /// longer, though the replacement stands first as the content did.
    func testAnInsetsContentReplacedWithItsDeclarationTouchesTheChrome() {
        var inset = HostPatch(id: .named("inset"), type: .safeAreaInset)
        inset.wrapsContent = true
        inset.children = .arranged([Self.holder(.arranged([Self.group()])), HostPatch(id: .named("layer"), type: .zStack)])
        _ = touches(Self.content(.arranged([inset])))

        var replaced = HostPatch(id: .named("inset"), type: .safeAreaInset)
        replaced.children = .arranged([HostPatch(id: .named("plain"), type: .text), HostPatch(id: .named("layer"), type: .zStack)])
        XCTAssertTrue(touches(Self.content(.changed([replaced]))), "the group left the page")
    }

    /// AN INSET'S LAYER REPLACED TOUCHES NO CHROME OF THE PAGE: what left stood off the page's path, as what came.
    func testAnInsetsLayerReplacedTouchesNoPageChrome() {
        var layer = HostPatch(id: .named("layer"), type: .zStack)
        layer.children = .arranged([Self.holder(.arranged([Self.group()]))])
        var inset = HostPatch(id: .named("inset"), type: .safeAreaInset)
        inset.wrapsContent = true
        inset.children = .arranged([HostPatch(id: .named("body"), type: .text), layer])
        _ = touches(Self.content(.arranged([inset])))

        var another = HostPatch(id: .named("another layer"), type: .zStack)
        another.children = .arranged([HostPatch(id: .named("words"), type: .text)])
        var replaced = HostPatch(id: .named("inset"), type: .safeAreaInset)
        replaced.children = .arranged([HostPatch(id: .named("body"), type: .text), another])
        XCTAssertFalse(touches(Self.content(.changed([replaced]))), "a private layer went")
    }

    /// A DECLARATION MOVED FROM AN INSET'S CONTENT INTO ITS LAYER TOUCHES THE CHROME: the two children traded their
    /// places, and the page takes the group no longer.
    func testADeclarationMovedIntoAnInsetsLayerTouchesTheChrome() {
        let holding = Self.holder(.arranged([Self.group()]))
        let plain = HostPatch(id: .named("plain"), type: .zStack)
        var inset = HostPatch(id: .named("inset"), type: .safeAreaInset)
        inset.wrapsContent = true
        inset.children = .arranged([holding, plain])
        _ = touches(Self.content(.arranged([inset])))

        var traded = HostPatch(id: .named("inset"), type: .safeAreaInset)
        traded.children = .arranged([plain, holding])
        XCTAssertTrue(touches(Self.content(.changed([traded]))), "the group left the page's path")
    }

    /// A DECLARATION GONE AS ITS BRANCH MOVES INTO AN INSET'S LAYER TOUCHES THE CHROME: the branch, emptied in the same
    /// change that traded the two children's places, held the page's group before it.
    func testADeclarationGoneAsItsBranchMovesIntoTheLayerTouchesTheChrome() {
        let plain = HostPatch(id: .named("plain"), type: .zStack)
        var inset = HostPatch(id: .named("inset"), type: .safeAreaInset)
        inset.wrapsContent = true
        inset.children = .arranged([Self.holder(.arranged([Self.group()])), plain])
        _ = touches(Self.content(.arranged([inset])))

        var traded = HostPatch(id: .named("inset"), type: .safeAreaInset)
        traded.children = .arranged([plain, Self.holder(.arranged([]))])
        XCTAssertTrue(touches(Self.content(.changed([traded]))), "the group left the page")
    }

    /// A DECLARING BRANCH A SCOPE PARKS TOUCHES THE CHROME: the branch holding the page's group goes into the scope's
    /// keeping in a change that keeps the scope and its content, and the page takes the group no longer.
    func testADeclaringBranchAScopeParksTouchesTheChrome() throws {
        let bench = LayoutBench()
        let shown = State(wrappedValue: true)
        bench.mounted {
            VStack {
                if shown.wrappedValue { Text("Body").toolbar { ToolbarGroup { Button("Send") } }.id("branch") }
            }
            .identityScope(keeping: ["branch"])
            .node
        }
        let presented = Presented()
        bench.runtime?.toolkit = presented
        shown.wrappedValue = false
        bench.render()
        XCTAssertEqual(presented.touched, [true], "the group left the page")
    }

    /// A toolkit recording whether each render it shows touched the chrome.
    private final class Presented: RuntimeToolkit {
        var touched: [Bool] = []
        func presentRendered(touchedChrome: Bool) { touched.append(touchedChrome) }
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    private func touches(_ patch: HostPatch) -> Bool {
        runtime.tree.apply(patch, complete: false)
        return runtime.tree.takeChromeTouched()
    }

    /// The application's one window showing the page: made where `page` is nil, else the way down to `page`.
    private static func window(page: HostPatch? = nil) -> HostPatch {
        let down = { (child: HostPatch) -> HostChildrenUpdate in page == nil ? .arranged([child]) : .changed([child]) }
        var window = HostPatch(id: .named("window"), type: .window)
        window.children = down(page ?? Self.page())
        var scene = HostPatch(id: .named("scene"), type: .scene)
        scene.children = down(window)
        var application = HostPatch(id: .named("application"), type: .application)
        application.children = down(scene)
        return application
    }

    /// The page: its words, a stack holding its actions, and cards.
    private static func page() -> HostPatch {
        var content = HostPatch(id: .named("content"), type: .stack)
        content.children = .arranged([
            holder(.arranged([HostPatch(id: .named("x"), type: .text), group()])),
            HostPatch(id: .named("words"), type: .text),
            cards(["a", "b"]),
        ])
        var page = HostPatch(id: .named("page"), type: .page)
        page.children = .arranged([content])
        return page
    }

    /// The page's content as `children` change it.
    private static func content(_ children: HostChildrenUpdate) -> HostPatch {
        var content = HostPatch(id: .named("content"), type: .stack)
        content.children = children
        var page = HostPatch(id: .named("page"), type: .page)
        page.children = .changed([content])
        return window(page: page)
    }

    private static func holder(_ children: HostChildrenUpdate) -> HostPatch {
        var holder = HostPatch(id: .named("holder"), type: .stack)
        holder.children = children
        return holder
    }

    private static func group() -> HostPatch {
        var action = HostPatch(id: .named("action"), type: .toolbarButton)
        action.children = .arranged([HostPatch(id: .named("action words"), type: .text)])
        var group = HostPatch(id: .named("group"), type: .toolbarGroup)
        group.children = .arranged([action])
        return group
    }

    private static func cards(_ ids: [String]) -> HostPatch {
        var cards = HostPatch(id: .named("cards"), type: .zStack)
        cards.children = .arranged(ids.map { HostPatch(id: .named($0), type: .text) })
        return cards
    }
}
