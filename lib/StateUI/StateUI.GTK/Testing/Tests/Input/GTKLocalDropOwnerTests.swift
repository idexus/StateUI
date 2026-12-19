// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

final class GTKLocalDropOwnerTests: XCTestCase {
    func testOuterSurfaceCannotOfferToMoveAnInnerDrag() throws {
        try onUIThread {
            let outer = LocalDrag<Int>(), inner = LocalDrag<Int>()
            let host = GTKRuntime.running(reducesMotion: true) {
                ZStack {
                    ZStack {
                        Button("Move") {}.dragValue(1, in: inner).id("source")
                    }
                    .width(100).height(80).onLocalDropUpdated(in: inner) { _ in }.id("inner")
                }
                .width(240).height(160).onLocalDropUpdated(in: outer) { _ in }.id("outer")
            }
            defer { host.finish() }
            host.layOut()
            let source = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("source")))
            let drag = try XCTUnwrap((source.native as? GTKElement)?.view?.dragAndDrop)
            XCTAssertEqual(source.localDropTarget?.id, .named("inner"))
            XCTAssertTrue(drag.preparePart(nil, at: .zero))
            drag.partBegan()
            defer { drag.partEnded(taken: false) }

            @MainActor func motion(_ name: String, x: Double) throws -> guint {
                let view = try XCTUnwrap(host.view(id: .named(name)))
                let controller = try XCTUnwrap(view.localDropController)
                let type = UnsafeMutablePointer<GTypeInstance>(controller).pointee.g_class.pointee.g_type
                let signal = g_signal_lookup("drag-motion", type)
                var query = GSignalQuery()
                g_signal_query(signal, &query)
                guard query.n_params == 3 else { XCTFail("Missing drag-motion signal"); return 0 }
                var args = [GValue](repeating: GValue(), count: 4)
                g_value_init(&args[0], type)
                g_value_set_object(&args[0], UnsafeMutableRawPointer(controller))
                for i in 0..<3 { g_value_init(&args[i + 1], query.param_types[i] & ~GType(1)) }
                g_value_set_double(&args[2], x)
                g_value_set_double(&args[3], 20)
                var result = GValue()
                g_value_init(&result, query.return_type)
                defer { g_value_unset(&result) }
                args.withUnsafeMutableBufferPointer { values in
                    g_signal_emitv(values.baseAddress, signal, 0, &result)
                    for i in values.indices { g_value_unset(&values[i]) }
                }
                return g_value_get_flags(&result)
            }
            XCTAssertEqual(try motion("inner", x: 20), GDK_ACTION_MOVE.rawValue)
            XCTAssertEqual(try motion("outer", x: 220), 0, "The outer surface does not own this part")
        }
    }
}
