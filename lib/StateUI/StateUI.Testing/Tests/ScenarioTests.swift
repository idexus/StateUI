// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
@_spi(Host) @testable import StateUITesting
import XCTest

@MainActor final class ScenarioTests: XCTestCase {
    func testTheDragDeliversExactlyOnce() async throws {
        let config = TestConfiguration(layout: TestLayout(size: Size(width: 320, height: 240)))
        let steps = try await TestWindowWalk.drag.run(configuration: config)
        XCTAssertEqual(steps.map(\.number), [1, 2, 3, 4])
    }

    func testEveryStepRunsOnFreshState() async throws {
        for _ in 0..<2 {
            let results = try await TestWindowWalk.form.run()
            XCTAssertEqual(results.map(\.number), [1, 2, 3])
            XCTAssertEqual(results.map(\.source), [.model, .model, .model])
        }
    }

    func testTheFirstMismatchNamesTheStep() async throws {
        let scenario = TestScenario(id: "mismatch", intent: "Identify the first mismatch", page: { FormPage() }, steps: [
            .perform(.type("Ada"), on: "form.name"),
            .expect("form.greeting", TextElementContract.text, "wrong"),
            .perform(.activate, on: "missing")
        ])
        do { try await scenario.run(); XCTFail() }
        catch {
            for part in ["mismatch step 2", "form.greeting", "wrong", "Ada"] {
                XCTAssertTrue(String(describing: error).contains(part))
            }
        }
    }
}
