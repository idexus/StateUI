// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a test asked of its window that the window could not do: find a view no view is, or one of two, or act on a
/// view in a way it takes no act.
public struct TestFailure: Error, CustomStringConvertible {
    /// A stable reason for a failed step, independent of its wording.
    public struct Code: Hashable, Sendable {
        private let name: String
        /// No element matched.
        public static let notFound = Code(name: "notFound")
        /// Several elements matched.
        public static let ambiguous = Code(name: "ambiguous")
        /// The window has closed.
        public static let windowClosed = Code(name: "windowClosed")
        /// The target is unavailable for this input.
        public static let inactive = Code(name: "inactive")
        /// The target or driver cannot perform this action.
        public static let unsupportedAction = Code(name: "unsupportedAction")
        /// A typed expectation failed.
        public static let mismatch = Code(name: "mismatch")
        /// A coded refusal reached close without an explicit expectation.
        public static let unexpectedComplaint = Code(name: "unexpectedComplaint")
        /// A handler threw an uncaught error.
        public static let handlerFailed = Code(name: "handlerFailed")
    }

    /// The reason when the failure has a code.
    public let code: Code?

    init(code: Code? = nil, description: String) {
        self.code = code
        self.description = description
    }

    /// What went wrong, naming the view.
    public let description: String
}
