// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

@MainActor
final class UIKitLocalDropOwnerTests: XCTestCase {
    func testDraggingACompositeRowLiftsTheWholeRowIncludingItsButtons() throws {
        let area = LocalDrag<Int>()
        let host = UIKitRuntime.running(reducesMotion: true) {
            ZStack {
                ZStack {
                    HStack {
                        Button("Check") {}.width(64).id("check")
                        Button("Edit") {}.width(120).id("edit")
                        Text("2").id("count")
                    }
                }
                .width(300).height(64).dragValue(1, in: area).id("row")
            }
            .onLocalDropUpdated(in: area) { _ in }
        }
        defer { host.finish() }
        host.layOut()
        func element(_ name: String) throws -> UIKitElement {
            try XCTUnwrap(host.runtime.tree.root?.first(id: .named(name))?.native as? UIKitElement)
        }
        let row = try element("row")
        let preview = try XCTUnwrap(row.dragAndDrop?.liftedPreview())
        XCTAssertTrue(preview.view === row.view)
        XCTAssertEqual(preview.view.bounds.size, CGSize(width: 300, height: 64))
        for name in ["check", "edit", "count"] {
            let content = try XCTUnwrap(try element(name).view)
            XCTAssertTrue(content.isDescendant(of: preview.view))
            XCTAssertGreaterThan(content.bounds.width, 0)
        }
    }

    func testAnInnerDragIsForbiddenOnTheOuterSurface() throws {
        let outer = LocalDrag<Int>(), inner = LocalDrag<Int>()
        let host = UIKitRuntime.running(reducesMotion: true) {
            ZStack {
                ZStack {
                    Rectangle().width(30).height(30).dragValue(1, in: inner).id("source")
                }
                .width(100).height(80).onLocalDropUpdated(in: inner) { _ in }.id("inner")
            }
            .width(200).height(160).onLocalDropUpdated(in: outer) { _ in }.id("outer")
        }
        defer { host.finish() }
        host.layOut()
        let root = try XCTUnwrap(host.runtime.tree.root)
        let source = try XCTUnwrap(root.first(id: .named("source")))
        let view = try XCTUnwrap((source.native as? UIKitElement)?.view)
        let inside = try XCTUnwrap((root.first(id: .named("inner"))?.native as? UIKitElement)?.view as? UIKitZStackView)
        let outside = try XCTUnwrap((root.first(id: .named("outer"))?.native as? UIKitElement)?.view as? UIKitZStackView)
        XCTAssertEqual(source.localDropTarget?.id, .named("inner"))
        XCTAssertEqual(inside.localDropTarget.operation(carrying: view), .move)
        XCTAssertEqual(outside.localDropTarget.operation(carrying: view), .forbidden)
    }

    private final class PartSession: NSObject, UIDragSession, UIDropSession {
        var items: [UIDragItem] = []
        var localContext: Any?
        var localDragSession: (any UIDragSession)? { self }
        var progressIndicatorStyle: UIDropSessionProgressIndicatorStyle = .none
        nonisolated let progress = Progress(totalUnitCount: 1)
        let allowsMoveOperation = true
        var holdsFiles = false
        let isRestrictedToDraggingApplication = true

        func location(in view: UIView) -> CGPoint { .zero }

        func hasItemsConforming(
            toTypeIdentifiers identifiers: [String]
        ) -> Bool { holdsFiles }

        func canLoadObjects(
            ofClass type: any NSItemProviderReading.Type
        ) -> Bool { false }

        func loadObjects(
            ofClass type: any NSItemProviderReading.Type,
            completion: @escaping ([any NSItemProviderReading]) -> Void
        ) -> Progress {
            completion([])
            return progress
        }
    }

    /// A VALUE DRAGGED IN THE APPLICATION IS NO FILE of one that takes words and files.
    func testAMixedImportAreaDoesNotTakeAPrivateValue() {
        let source = UIView()
        let well = UIView()
        let drag = UIKitDragAndDrop(view: source) { _ in }
        let drop = UIKitDragAndDrop(view: well) { _ in }
        drag.offer(.none, carriesPart: true)
        drop.offer(DragAndDropOffer(
            words: nil, takesWords: true, fileTypes: []))

        let session = PartSession()
        session.items = drag.dragInteraction(
            UIDragInteraction(delegate: drag),
            itemsForBeginning: session)

        XCTAssertEqual(session.items.count, 1)
        XCTAssertEqual(session.items.first?.localObject as? String,
                       UIKitDragAndDrop.partKind)
        XCTAssertFalse(drop.dropInteraction(
            UIDropInteraction(delegate: drop), canHandle: session),
            "a private value was accepted as a file")
        withExtendedLifetime((source, well)) {}
    }

    /// A file's holder that says when it was asked for it.
    private final class AskedProvider: NSItemProvider, @unchecked Sendable {
        private(set) var asked = 0

        override func loadFileRepresentation(
            forTypeIdentifier type: String, completionHandler: @escaping @Sendable (URL?, (any Error)?) -> Void
        ) -> Progress {
            asked += 1
            return super.loadFileRepresentation(forTypeIdentifier: type, completionHandler: completionHandler)
        }
    }

    /// EVERY FILE OF A DROP IS ASKED FOR BEFORE `performDrop` ENDS: UIKit hands a drop's data to nobody asking later. Each
    /// arrives, in the order dropped.
    /// Design: docs/design/platforms/uikit/input.md#a-drag-between-views
    func testADropsFilesAreAskedForWhileItIsPerformed() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("dropped-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = PartSession()
        let providers = try ["one.txt", "two.txt"].map { name in
            let file = folder.appendingPathComponent(name)
            try Data(name.utf8).write(to: file)
            let provider = try XCTUnwrap(AskedProvider(contentsOf: file))
            provider.suggestedName = name
            return provider
        }
        session.items = providers.map { UIDragItem(itemProvider: $0) }
        session.holdsFiles = true
        let well = UIView(), arrived = expectation(description: "the files arrive")
        var names: [String] = []
        let drop = UIKitDragAndDrop(view: well) { heard in
            guard case .filesDropped(let files) = heard else { return }
            names = files.map(\.name)
            arrived.fulfill()
        }
        drop.offer(DragAndDropOffer(words: nil, takesWords: false, fileTypes: [FileType("Text", extensions: ["txt"])]))

        drop.dropInteraction(UIDropInteraction(delegate: drop), performDrop: session)
        XCTAssertEqual(providers.map(\.asked), [1, 1], "asked for within the drop")

        wait(for: [arrived], timeout: 10)
        XCTAssertEqual(names, ["one.txt", "two.txt"])
    }

    /// A VALUE IS DROPPED WHERE THE FINGER IS, on a page under a navigation bar and on a sheet shown from a view drawn aside: the
    /// window's point and the surface's corner are in one space.
    func testAValueIsDroppedWhereTheFingerIs() throws {
        for inASheet in [false, true] {
            let area = LocalDrag<Int>()
            let path = State(wrappedValue: [Int]())
            var heard: [Point] = []
            func board() -> some View {
                NavigationStack(path.projectedValue) {
                    VStack {
                        ZStack { Rectangle().width(60).height(60).translationX(20).dragValue(1, in: area).id("card") }
                            .width(200).height(100).layoutDirection(.leftToRight)
                            .onLocalDropUpdated(in: area) { heard.append($0.at) }.id("board")
                    }
                    .pageTitle("Board")
                } destination: { _ in Text("Pushed") }
            }
            let host = UIKitRuntime.running(reducesMotion: true) {
                if inASheet {
                    VStack {
                        Text("Card").translationX(50)
                            .sheet(isPresented: State(wrappedValue: true).projectedValue) { board() }
                    }
                } else {
                    board()
                }
            }
            defer { host.finish() }
            host.layOut()
            let native = { (id: String) in host.runtime.tree.root?.first(id: .named(id))?.native as? UIKitElement }
            host.settle { native("board")?.frameNumbers() != nil && native("card")?.dragAndDrop != nil }
            let view = try XCTUnwrap(native("board")?.view), drag = try XCTUnwrap(native("card")?.dragAndDrop)
            XCTAssertGreaterThan(view.convert(CGPoint.zero, to: nil).y, 40, "the board stands under no bar")
            drag.partBegan(at: view.convert(CGPoint(x: 10, y: 12), to: nil))
            drag.partMoved(to: view.convert(CGPoint(x: 150, y: 80), to: nil))
            drag.partEnded(taken: true)
            XCTAssertEqual(heard.map(\.x), [10, 150, 150], "in a sheet: \(inASheet)")
            XCTAssertEqual(heard.map(\.y), [12, 80, 80], "in a sheet: \(inASheet)")
        }
    }

    /// A CARD THAT BEGINS TO CARRY A VALUE GIVES UP ITS PAN, and has it again as it carries none.
    func testEnablingALocalDragTakesOffTheOrdinaryPan() throws {
        let area = LocalDrag<Int>()
        let enabled = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: true) {
            ZStack {
                Rectangle().width(60).height(60)
                    .onPanUpdated { _ in }
                    .dragValue(1, in: area)
                    .isDraggable(enabled.wrappedValue)
                    .id("card")
            }
            .onLocalDropUpdated(in: area) { _ in }
        }
        defer { host.finish() }
        host.layOut()

        let element = try XCTUnwrap(
            host.runtime.tree.root?.first(id: .named("card")))
        let native = try XCTUnwrap(element.native as? UIKitElement)
        XCTAssertTrue(native.listening?.hearing.contains(.drags) == true)

        enabled.wrappedValue = true
        host.runtime.pump.turn()

        XCTAssertTrue(native.dragAndDrop?.carriesPart == true)
        XCTAssertFalse(native.listening?.hearing.contains(.drags) == true,
                       "the private source kept its ordinary pan")

        enabled.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertTrue(native.listening?.hearing.contains(.drags) == true)
    }
}
