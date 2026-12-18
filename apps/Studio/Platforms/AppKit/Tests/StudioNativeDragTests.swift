import AppKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit
@testable import StudioUI

private struct DragDeskApp: Application {
    @MainActor static var desk: DeskSession!
    var body: some Scene {
        WindowGroup { StudioDesk(session: Self.desk) }
    }
}

@MainActor final class StudioNativeDragTests: XCTestCase {
    func testNativeTabDragMovesTheLiveEditorAndCancellationLeavesItInPlace() throws {
        _ = NSApplication.shared
        let desk = DeskSession(documents: StudioDocuments())
        desk.localization.language = .english
        desk.layout = .initial()
        DragDeskApp.desk = desk
        DragDeskApp.register()
        let preferences = try XCTUnwrap(UserDefaults(suiteName: "dev.stateui.studio.test.drag"))
        let host = AppKitRuntime(resourceDirectory: nil, presentsWindows: false, preferences: preferences, reducesMotion: { true })
        host.startRuntime()
        defer {
            host.runtime.toolkit = nil
            host.roster.update(root: nil, make: { _ in fatalError() }, close: { $0.closeFromTree() })
            host.runtime.tree.root?.leave()
            host.frameClock.stop()
            DragDeskApp.desk = nil
        }
        let window = try XCTUnwrap(host.roster.controllers.first?.window)
        func settle() {
            window.contentView?.layoutSubtreeIfNeeded()
            host.runtime.displayCycle.frame(now: ProcessInfo.processInfo.systemUptime)
            host.runtime.pump.turn()
            window.contentView?.layoutSubtreeIfNeeded()
        }
        settle()
        func words(in view: NSView) -> [String] {
            ((view as? NSTextField).map { [$0.stringValue] } ?? []) + view.subviews.flatMap(words)
        }
        let content = try XCTUnwrap(window.contentView)
        XCTAssertTrue(words(in: content).contains("Saved"), "the native status bar at the window's foot")
        desk.documents[.readme].text += " changed"
        settle()
        XCTAssertTrue(words(in: content).contains("Unsaved changes"), "the native status follows the active note")
        func find(_ name: String, in element: MountedElement) -> MountedElement? {
            if element.value(AutomationElementContract.accessibilityIdentifier.token)?.string == name { return element }
            for child in element.children + element.slots {
                if let found = find(name, in: child) { return found }
            }
            return nil
        }
        func native(_ name: String) throws -> AppKitElement {
            try XCTUnwrap(host.runtime.tree.root.flatMap { find(name, in: $0)?.native as? AppKitElement }, name)
        }
        let id = OpeningID(number: 1)
        let oldPanel = try XCTUnwrap(desk.layout.current.group(of: id))
        let tab = try native("studio.tab.1")
        let source = try XCTUnwrap(tab.dragSource)
        let tabView = try XCTUnwrap(tab.view)
        let editor = try XCTUnwrap(try native("studio.editor.1").view as? AppKitTextEditorView)
        let group = try XCTUnwrap(try native("studio.panel.\(oldPanel.id)").view)
        XCTAssertTrue(window.makeFirstResponder(editor.textView))
        let selection = NSRange(location: 1, length: 5)
        editor.textView.setSelectedRange(selection)
        let start = tabView.convert(NSPoint(x: tabView.bounds.midX, y: tabView.bounds.midY), to: nil)
        let drop = group.convert(NSPoint(x: group.bounds.maxX - 10, y: group.bounds.midY), to: nil)

        source.partBegan(at: start)
        source.partMoved(to: drop)
        settle()
        source.partEnded(at: drop, phase: .cancelled)
        settle()
        XCTAssertEqual(desk.layout.current.group(of: id)?.id, oldPanel.id)

        source.partBegan(at: start)
        source.partMoved(to: drop)
        settle()
        XCTAssertEqual(desk.layout.current.group(of: id)?.id, oldPanel.id, "dragging only previews")
        let marker = try XCTUnwrap(try native("studio.drop.preview").view)
        let preview = marker.convert(marker.bounds, to: content)
        source.partEnded(at: drop, phase: .ended)
        settle()
        let target = try XCTUnwrap(desk.layout.current.group(of: id))
        XCTAssertNotEqual(target.id, oldPanel.id)
        XCTAssertEqual(target.selected, id)
        let destination = try XCTUnwrap(try native("studio.panel.\(target.id)").view)
        let result = destination.convert(destination.bounds, to: content)
        XCTAssertEqual(preview.minX, result.minX, accuracy: 1)
        XCTAssertEqual(preview.minY, result.minY, accuracy: 1)
        XCTAssertEqual(preview.width, result.width, accuracy: 1)
        XCTAssertEqual(preview.height, result.height, accuracy: 1)
        XCTAssertEqual(desk.layout.current.nodes[oldPanel.id]?.tabs, [OpeningID(number: 2)])
        XCTAssertIdentical(try native("studio.editor.1").view, editor)
        XCTAssertEqual(editor.textView.selectedRange(), selection)
        XCTAssertIdentical(window.firstResponder, editor.textView)

        let moved = try native("studio.tab.1")
        let returnSource = try XCTUnwrap(moved.dragSource)
        let view = try XCTUnwrap(moved.view)
        let home = try XCTUnwrap(try native("studio.panel.\(oldPanel.id)").view)
        let origin = view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
        let center = home.convert(NSPoint(x: home.bounds.midX, y: home.bounds.midY), to: nil)
        returnSource.partBegan(at: origin)
        returnSource.partMoved(to: center)
        settle()
        XCTAssertEqual(desk.layout.current.group(of: id)?.id, target.id)
        returnSource.partEnded(at: center, phase: .ended)
        settle()
        XCTAssertEqual(desk.layout.current.group(of: id)?.id, oldPanel.id)
        XCTAssertEqual(desk.layout.current.nodes[oldPanel.id]?.tabs, [OpeningID(number: 2), id])
        XCTAssertIdentical(try native("studio.editor.1").view, editor)
        XCTAssertEqual(editor.textView.selectedRange(), selection)
        XCTAssertIdentical(window.firstResponder, editor.textView)
    }
}
