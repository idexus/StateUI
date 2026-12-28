// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CapacityKit
import PackLightUI
import StateUI
import StateUITesting
import XCTest

final class CompatibilityTests: XCTestCase {
    func testPortableListPreservesUnicodeAndIgnoresLocalIDs() throws {
        let text = "# Łódź\n- [x] 2 × 100 g | Gear | Câble | USB-C\n  > Pocket 2\n- [ ] 1 × 30 g | Personal | Câble\n"
        let file = try XCTUnwrap(PackingFile(bytes: Array(text.utf8)))
        XCTAssertEqual(file.text, text)
    }

    func testDamagedDataCannotBecomeAValidTripByDroppingARecord() {
        let header = "# Weekend\n- [x] 1 × 20 g | Gear | Flask\n"
        for bad in ["- [ ] 0 × 100 g | Gear | Shirt", "- [ ] 1 × 1.5 g | Gear | Shirt",
                    "- [ ] 3 × 10 g | Unknown | Item", "  > Note\n  > Repeated", "Not an item"] {
            XCTAssertNil(PackingFile(bytes: Array((header + bad).utf8)))
        }
        XCTAssertNil(PackingFile(bytes: Array(header.utf8) + [0xff]))
        XCTAssertNil(PackingFile(bytes: Array(repeating: 97, count: 1_048_577)))
    }

    func testPersistedMassIsNotSilentlyRounded() {
        for grams in [0, 4950, Int.min, Int.max] {
            XCTAssertEqual(Int(persistentValue: grams.persistentValue), grams)
        }
        XCTAssertNil(Int(persistentValue: .number(1.75)))
    }

    @MainActor func testAClientCanPassTheWindowInitializerAndMoveFunctionAsValues() async throws {
        let make: (MotionLaw, TestClock?, @escaping @MainActor @Sendable () -> CapacityGauge) async throws -> TestWindow =
            TestWindow.init(motionLaw:clock:_:)
        let window = try await make(.none, nil, { CapacityGauge(Capacity(used: 0, limit: 5000)) })
        try await window.close()

        let ratio = State(wrappedValue: 0.0)
        let gauge = try await TestWindow(motionLaw: .none) {
            Rectangle().opacity(ratio.projectedValue)
        }
        let channel = try XCTUnwrap(ratio.projectedValue.motionChannel)
        let apply: (Double) throws -> MotionRun = channel.move(to:)
        _ = try apply(0.75)
        try await gauge.flush()
        XCTAssertEqual(ratio.wrappedValue, 0.75)
        try await gauge.close()
    }

    func testListErrorsCanBeHandledExhaustively() {
        func describesIdentity(_ issue: StateUIError) -> Bool {
            switch issue {
            case .noItem, .ambiguousItem: true
            case .controlOnNoView, .controlOnSeveralViews, .notAnAct, .notPerformed,
                 .unreadableAnswer, .writesWhileBuilding: false
            }
        }
        XCTAssertTrue(describesIdentity(.ambiguousItem("Tent")))
        XCTAssertFalse(describesIdentity(.controlOnNoView))
    }
}
