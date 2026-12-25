// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

@MainActor
final class UIKitLocalDropOwnerTests: XCTestCase {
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
        let isRestrictedToDraggingApplication = true

        func location(in view: UIView) -> CGPoint { .zero }

        func hasItemsConforming(
            toTypeIdentifiers identifiers: [String]
        ) -> Bool { false }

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
