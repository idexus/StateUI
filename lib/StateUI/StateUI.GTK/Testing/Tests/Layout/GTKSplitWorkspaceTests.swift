// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
import CStateUIGTK
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

private enum Sheet: SplitItem, Hashable { case one, two, three }

/// A tab is dragged as GTK's own drag and drop, its workspace's target telling its way.
@MainActor
final class GTKSplitWorkspaceTests: XCTestCase {
    /// A tab's editor stays one native editor, its selection where the user left it, through another tab selected, a
    /// move to another panel, a maximization and a restore.
    func testATabsEditorStaysOneNativeEditorThroughEveryEdit() throws {
        try onUIThread {
            let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one, .two]), .group([.three]))))
            let words = State(wrappedValue: "Words kept where they stand")
            let host = GTKRuntime.running(reducesMotion: true) {
                SplitWorkspace(layout.projectedValue) { tab in
                    SplitTab("\(tab.item)") { TextEditor(words.projectedValue).id("editor-\(tab.item)") }
                }
            }
            host.layOut()
            @MainActor func editor() -> GTKTextEditorView? {
                (host.runtime.tree.root?.first(id: .named("editor-one"))?.native as? GTKElement)?.view as? GTKTextEditorView
            }
            @MainActor func selection(_ editor: GTKTextEditorView) -> [Int32] {
                guard let found = GTKTestHost.descendants(of: editor.widget).first(where: {
                    GTKTestHost.holds($0, gtk_text_view_get_type())
                }), let buffer = gtk_text_view_get_buffer(found.of(GtkTextView.self)) else { return [] }
                var (start, end) = (GtkTextIter(), GtkTextIter())
                _ = gtk_text_buffer_get_selection_bounds(buffer, &start, &end)
                return [gtk_text_iter_get_offset(&start), gtk_text_iter_get_offset(&end)]
            }
            let one = try XCTUnwrap(editor())
            let widget = one.widget.opaque
            one.select(start: 6, length: 4)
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
            XCTAssertTrue(editor() === one, "one editor through it all")
            XCTAssertEqual(one.widget.opaque, widget, "on one widget")
            XCTAssertEqual(selection(one), [6, 10], "its selection where it was")
        }
    }

    /// No drag gesture of its own, a drag carrying nothing another view takes: taken away, it writes nothing; let go
    /// where the workspace takes it, it moves the tab with one write.
    func testATabIsDraggedAsGTKsOwnDragAndDropAndOneTakenAwayWritesNothing() throws {
        try onUIThread {
            let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one, .two]), .group([.three]))))
            // Every write an edit makes moves the layout's revision on by one.
            let revision = layout.wrappedValue.revision
            var writes: Int { Int(layout.wrappedValue.revision - revision) }
            let host = GTKRuntime.running(reducesMotion: true) {
                SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Rectangle() } }
            }
            host.layOut()
            let owner = try XCTUnwrap(host.runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
            let surface = try XCTUnwrap((owner.native as? GTKElement)?.view)
            let arrangement = try XCTUnwrap(owner.value(SplitWorkspaceContract.arrangement.token)
                .flatMap(SplitWorkspaceArrangement.init(memberValue:)))
            guard case .branch(let columns) = arrangement.root, case .group(let left) = columns.children[0].content,
                  case .group(let right) = columns.children[1].content else { return XCTFail("two groups side by side") }
            let tab = try XCTUnwrap(owner.children.first { $0.id == left.tabs.first })
            let view = try XCTUnwrap((tab.native as? GTKElement)?.view)
            XCTAssertFalse(view.hearing.contains(.drags), "no drag gesture of its own")
            let part = try XCTUnwrap(view.dragAndDrop)
            XCTAssertTrue(part.carriesPart)
            XCTAssertTrue(part.belongs(to: surface.widget))

            // The middle of the right panel's frame, in the surface's widget.
            let frame = try XCTUnwrap((owner.children.first { $0.id == right.frame }?.native as? GTKElement)?.view)
            var middle = graphene_point_t(x: Float(frame.placedFrame.width / 2), y: Float(frame.placedFrame.height / 2))
            var onSurface = graphene_point_t()
            XCTAssertNotEqual(gtk_widget_compute_point(frame.widget, surface.widget, &middle, &onSurface), 0)
            let over = Point(x: Double(onSurface.x), y: Double(onSurface.y))
            let first = layout.wrappedValue.tabs(in: left.node).first?.id
            part.preparePart(nil, at: Point(x: 8, y: 8))
            part.dragged(.began, x: 0, y: 0, from: Point(x: 8, y: 8))
            XCTAssertNotNil(GTKSplitView.part(over: surface.number, at: over), "the surface takes its own part")
            part.partEnded(taken: false)
            host.layOut()
            XCTAssertEqual(writes, 0, "taken away, the drag writes nothing")
            XCTAssertEqual(layout.wrappedValue.tabs(in: left.node).first?.id, first, "and the tab stands where it stood")

            part.preparePart(nil, at: Point(x: 8, y: 8))
            part.dragged(.began, x: 0, y: 0, from: Point(x: 8, y: 8))
            _ = GTKSplitView.part(over: surface.number, at: over)
            part.partEnded(taken: true)
            host.layOut()
            XCTAssertEqual(writes, 1, "let go where the workspace takes it, one write")
            XCTAssertEqual(layout.wrappedValue.tabs(in: right.node).map(\.item), [.three, .one], "the tab joins the other panel")
        }
    }
}

extension GTKSplitWorkspaceTests {
    /// A list under its panel's header reaches under it and stands its first row clear of it; scrolled, GTK makes its
    /// rows on under the header, in the padding that keeps the header's depth clear.
    func testAListUnderItsHeaderKeepsItsFirstRowClearAndMakesRowsUnderIt() throws {
        try onUIThread {
            let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one]), .group([.two]))))
            let host = GTKRuntime.running(reducesMotion: true) {
                SplitWorkspace(layout.projectedValue) { tab in
                    SplitTab("\(tab.item)") {
                        VStack { ItemsView(0..<100) { Text("Item \($0)").padding(12).height(40) } }.ignoresSafeArea(.top)
                    }
                }
                .headerSpacing(8)
            }
            host.layOut()
            let list = try XCTUnwrap(host.views(GTKItemsView.self).first)
            host.settle { list.rowPlaces.count > 2 }
            let first = try XCTUnwrap(list.rowPlaces.first)
            XCTAssertGreaterThan(first.top, 8, "the first row clear of the header, its spacing and more")

            // Scrolled two rows and the header's depth on: row 2 stands at the list's top, in the band under the header.
            let clear = first.top
            list.scrollDown(to: clear + 2 * (first.bottom - first.top))
            host.settle { list.rowPlaces.contains { abs($0.top) < 1 } }
            XCTAssertTrue(list.rowPlaces.contains { abs($0.top) < 1 }, "a row made under the header: \(list.rowPlaces.map(\.top))")
        }
    }
}

extension GTKSplitWorkspaceTests {
    /// A press just below a panel's header reaches the panel's content: a header's pane stands no taller than its place,
    /// though GTK's scroller would ask room for its bar.
    func testAPressJustBelowAHeaderReachesTheContent() throws {
        try onUIThread {
            let layout = State(wrappedValue: SplitLayout<Sheet>(.group([.one])))
            let host = GTKRuntime.running(reducesMotion: true) {
                SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { VStack { Rectangle().fill(.blue) }.id("content") } }
                    .headerSpacing(8)
            }
            for _ in 0..<3 {
                host.runtime.pump.turn()
                host.layOut()
            }
            let content = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("content"))?.native as? GTKElement)?.view?.widget)
            let root = try XCTUnwrap(gtk_widget_get_root(content))
            let window = UnsafeMutableRawPointer(root).assumingMemoryBound(to: GtkWidget.self)
            var bounds = graphene_rect_t()
            XCTAssertNotEqual(gtk_widget_compute_bounds(content, window, &bounds), 0)
            for below in [2.0, 8, 14] {
                let picked = gtk_widget_pick(window, Double(bounds.origin.x) + 20, Double(bounds.origin.y) + below, GTK_PICK_DEFAULT)
                XCTAssertTrue(picked == content || picked.map { gtk_widget_is_ancestor($0, content) != 0 } == true,
                              "a press \(below) points below the header reaches the content")
            }
        }
    }
}

private extension GTKItemsView {
    /// Where the rows GTK shows stand down the view, in order.
    var rowPlaces: [(top: Double, bottom: Double)] {
        guard let list else { return [] }
        var places: [(top: Double, bottom: Double)] = []
        var row = gtk_widget_get_first_child(list)
        while let each = row {
            var bounds = graphene_rect_t()
            if gtk_widget_get_mapped(each) != 0, gtk_widget_compute_bounds(each, widget, &bounds) != 0 {
                places.append((Double(bounds.origin.y), Double(bounds.origin.y + bounds.size.height)))
            }
            row = gtk_widget_get_next_sibling(each)
        }
        return places.sorted { $0.top < $1.top }
    }

    /// Scrolls the list down to `offset`, as the user's wheel would.
    func scrollDown(to offset: Double) {
        var scrolled = gtk_widget_get_first_child(widget)
        while let each = scrolled, g_type_check_instance_is_a(each.of(GTypeInstance.self), gtk_scrolled_window_get_type()) == 0 {
            scrolled = gtk_widget_get_first_child(each)
        }
        guard let scrolled, let down = gtk_scrolled_window_get_vadjustment(scrolled.opaque) else { return }
        gtk_adjustment_set_value(down, offset)
    }
}
