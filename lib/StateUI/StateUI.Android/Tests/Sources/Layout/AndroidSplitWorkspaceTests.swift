// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

private enum Sheet: SplitItem, Hashable { case one, two, three }

/// A tab is dragged as Android's own drag and drop, its workspace's listener telling its way.
final class AndroidSplitWorkspaceTests: XCTestCase {
    static var allTests: [(String, (AndroidSplitWorkspaceTests) -> () throws -> Void)] {
        [
            ("testATabIsDraggedAsAndroidsOwnDragAndDropAndOneTakenAwayWritesNothing", testATabIsDraggedAsAndroidsOwnDragAndDropAndOneTakenAwayWritesNothing),
            ("testAFieldInATabIsTheKindThatRefusesAPartsDrag", testAFieldInATabIsTheKindThatRefusesAPartsDrag),
            ("testATabsEditorStaysOneNativeEditorThroughEveryEdit", testATabsEditorStaysOneNativeEditorThroughEveryEdit),
            ("testAListUnderItsHeaderIsPaddedClearOfIt", testAListUnderItsHeaderIsPaddedClearOfIt),
        ]
    }

    /// A tab's editor stays one native editor, its selection where the user left it, through another tab selected, a
    /// move to another panel, a maximization and a restore.
    func testATabsEditorStaysOneNativeEditorThroughEveryEdit() throws {
        try onMainActor {
            let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one, .two]), .group([.three]))))
            let words = State(wrappedValue: "Words kept where they stand")
            let host = AndroidRuntime.running(reducesMotion: true) {
                SplitWorkspace(layout.projectedValue) { tab in
                    SplitTab("\(tab.item)") { TextEditor(words.projectedValue).id("editor-\(tab.item)") }
                }
            }
            host.layOut()
            @MainActor func editor() -> AndroidTextInputView? {
                (host.runtime.tree.root?.first(id: .named("editor-one"))?.native as? AndroidElement)?.view as? AndroidTextInputView
            }
            let one = try XCTUnwrap(editor())
            one.select(from: 6, length: 4)
            let model = layout.wrappedValue
            let groups = model.regions.flatMap { model.groups(in: $0) }
            let first = model.tabs(in: groups[0])[0].id, second = model.tabs(in: groups[0])[1].id
            @MainActor func settle(_ edit: () throws -> Void) rethrows {
                try edit()
                for _ in 0..<3 {
                    host.runtime.pump.turn()
                    host.layOut()
                }
            }
            try settle { try layout.wrappedValue.select(second) }
            try settle { try layout.wrappedValue.move(.tab(first), to: .group(groups[1])) }
            try settle { try layout.wrappedValue.maximize(first) }
            try settle { try layout.wrappedValue.restore(first) }
            XCTAssertTrue(editor() === one, "one native editor through it all")
            XCTAssertEqual(Java.callInt(one.reference, JavaAPI.getSelectionStart), 6, "its selection where it was")
            XCTAssertEqual(Java.callInt(one.reference, JavaAPI.getSelectionEnd), 10)
        }
    }

    /// No drag of its own press, a long press starting a drag the listener tells: taken away, it writes nothing; let
    /// go where the workspace takes it, it moves the tab with one write.
    func testATabIsDraggedAsAndroidsOwnDragAndDropAndOneTakenAwayWritesNothing() throws {
        try onMainActor {
            let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one, .two]), .group([.three]))))
            let revision = layout.wrappedValue.revision
            let host = AndroidRuntime.running {
                SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Rectangle() } }
            }
            host.layOut()
            let owner = try XCTUnwrap(host.runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
            let arrangement = try XCTUnwrap(owner.value(SplitWorkspaceContract.arrangement.token)
                .flatMap(SplitWorkspaceArrangement.init(memberValue:)))
            guard case .branch(let columns) = arrangement.root, case .group(let left) = columns.children[0].content,
                  case .group(let right) = columns.children[1].content else { return XCTFail("two groups side by side") }
            let tab = try XCTUnwrap(owner.children.first { $0.id == left.tabs.first })
            let view = try XCTUnwrap((tab.native as? AndroidElement)?.view)
            XCTAssertTrue(view.carriesPart)
            XCTAssertTrue(view.takesLongPress, "a long press starts its drag")
            // The press on the tab and the middle of the right panel, as the surface places them, in pixels of a
            // window the surface stands at (100, 100) of - the drag's way is told as how far it came.
            let surface = try XCTUnwrap((owner.native as? AndroidElement)?.view)
            let frames = try XCTUnwrap(owner.splitPresentation).places(
                in: Rect(x: 0, y: 0, width: surface.placedFrame.width, height: surface.placedFrame.height))
            let children = owner.arrangedChildren
            @MainActor func placed(_ id: ElementID?) throws -> Rect {
                let index = try XCTUnwrap(children.firstIndex { $0.id == id })
                return try XCTUnwrap(frames[index])
            }
            let place = try placed(tab.id), panel = try placed(right.frame)
            let density = view.density
            let start = Point(x: (100 + place.x + 8) * density, y: (100 + place.y + 8) * density)
            let over = Point(x: (100 + panel.x + panel.width / 2) * density, y: (100 + panel.y + panel.height / 2) * density)
            view.partFrom = Point(x: 8, y: 8)
            view.heardPart(0, x: start.x, y: start.y)
            view.heardPart(1, x: over.x, y: over.y)
            view.heardPart(3, x: .nan, y: .nan)
            host.layOut()
            XCTAssertEqual(layout.wrappedValue.revision, revision, "taken away, the drag writes nothing")
            view.heardPart(0, x: start.x, y: start.y)
            view.heardPart(1, x: over.x, y: over.y)
            view.heardPart(2, x: .nan, y: .nan)
            host.layOut()
            XCTAssertEqual(layout.wrappedValue.revision, revision + 1, "let go where the workspace takes it, one write")
            XCTAssertEqual(layout.wrappedValue.tabs(in: right.node).map(\.item), [.three, .one], "the tab joins the other")
        }
    }

    /// A field in a tab is the host's own kind, which refuses a part's drag: carried over a note, a tab lands where
    /// its workspace shows, never as words in the note. Android makes no drag event a test could hand the field.
    func testAFieldInATabIsTheKindThatRefusesAPartsDrag() throws {
        try onMainActor {
            let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one]), .group([.two]))))
            let words = State(wrappedValue: "# Studio")
            let host = AndroidRuntime.running {
                SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { TextEditor(words.projectedValue) } }
            }
            host.layOut()
            let field = try XCTUnwrap(host.runtime.tree.root?.first(type: TextEditorContract.nodeType))
            let view = try XCTUnwrap((field.native as? AndroidElement)?.view)
            let refusing = Java.findClass("stateui/android/StateUITextInput")
            XCTAssertTrue(Java.frame { Java.jni.IsInstanceOf(Java.env, view.reference, refusing) != 0 })
        }
    }
}

extension AndroidSplitWorkspaceTests {
    /// A list under its panel's header is padded by the header's depth, its first row standing clear of it.
    func testAListUnderItsHeaderIsPaddedClearOfIt() throws {
        try onMainActor {
            let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one]), .group([.two]))))
            let host = AndroidRuntime.running(reducesMotion: true) {
                SplitWorkspace(layout.projectedValue) { tab in
                    SplitTab("\(tab.item)") {
                        VStack { ItemsView(0..<20) { _ in Rectangle().fill(.blue).height(40) }.height(150) }
                            .ignoresSafeArea(.top)
                    }
                }
                .headerSpacing(8)
            }
            for _ in 0..<3 {
                host.runtime.pump.turn()
                host.layOut()
            }
            let lists = host.runtime.tree.root.map { Self.all(.itemsView, in: $0) } ?? []
            XCTAssertEqual(lists.count, 2)
            for list in lists {
                let view = try XCTUnwrap((list.native as? AndroidElement)?.view as? AndroidItemsView)
                let padding = AndroidDriver.read(view.reference, "padding")?.split(separator: ",").compactMap { Double($0) } ?? []
                XCTAssertGreaterThan(padding.count > 1 ? padding[1] / view.density : 0, 8, "padded below the header: \(padding)")
            }
        }
    }

    @MainActor private static func all(_ type: NodeType, in element: MountedElement) -> [MountedElement] {
        (element.type == type ? [element] : []) + element.children.flatMap { all(type, in: $0) }
    }
}
