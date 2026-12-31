// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// A required action or check in a test scenario.
@MainActor public struct TestStep {
    /// Where this step actually ran.
    public enum Source: String, Sendable {
        /// A model window without a native toolkit.
        case model
        /// An action delivered through a host's driver.
        case driver
    }

    /// Evidence of a completed step.
    public struct Result: Sendable {
        /// Position in the scenario, starting at one.
        public let number: Int
        /// Accessibility identifier of the target.
        public let target: String
        /// Input mechanism.
        public let source: Source
    }

    let target: String
    let model: @MainActor (TestWindow) async throws -> Void
    let native: @MainActor (TestWindow) throws -> Void

    /// Performs an action on the identified element.
    public static func perform(_ action: UserAction, on identifier: String) -> Self {
        Self(target: identifier, model: { try await $0.element(identifier).perform(action) },
             native: { try $0.element(identifier).performNow(action) })
    }

    /// Compares a property after earlier actions have settled.
    public static func expect<Owner: WornContract, Value: HostRepresentable & Equatable>(
        _ identifier: String, _ member: ElementProperty<Owner, Value>, _ expected: Value?
    ) -> Self {
        let check: @MainActor (TestWindow) throws -> Void = { try $0.element(identifier).expect(member, expected) }
        return Self(target: identifier, model: check, native: check)
    }
}
