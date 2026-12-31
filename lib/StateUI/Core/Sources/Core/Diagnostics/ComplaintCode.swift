// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Complaint {
    /// The name of one complaint, the same in every version: what a test, a log's reader and the handbook ask for
    /// where the words may change. A code is compared, never switched over - the library comes to name more.
    ///
    ///     XCTAssertEqual(heard.filter { $0.code == .repeatedIdentity }, [])
    ///
    /// Design: docs/design/core/diagnostics.md#a-complaints-code
    public struct Code: Hashable, Sendable, CustomStringConvertible {
        private let written: String

        init(_ written: String) {
            self.written = written
        }

        /// The code as a log, the handbook and the tool write it: `REPEATED_IDENTITY`.
        public var description: String { written }

        /// A list has no room for its items, or Adaptive is waiting for a required dimension in a debug build.
        public static let emptyViewport = Code("EMPTY_VIEWPORT")
        /// An uncaught handler error in a test window, including work begun by the page itself.
        public static let handlerFailed = Code("HANDLER_FAILED")

        /// A property, event or program is missing from the receiving element's contract or has a different type.
        public static let undeclaredMember = Code("UNDECLARED_MEMBER")

        /// A scene or persistent key already belongs to a different value type. The later state stays local.
        public static let conflictingStateKey = Code("CONFLICTING_STATE_KEY")

        /// The stored value could not be decoded. Reading the declared default leaves the stored value intact.
        public static let unreadableState = Code("UNREADABLE_STATE")

        /// A state write was refused in a read-only context.
        public static let stateWriteRefused = Code("STATE_WRITE_REFUSED")

        /// A new gate was given a shared gate's policy. It keeps the rule but cannot share the running work.
        public static let unsharedGate = Code("UNSHARED_GATE")

        /// A container cannot show an element in the context in which it was declared.
        public static let unsupportedContext = Code("UNSUPPORTED_CONTEXT")

        /// Two siblings were given one identity: the second is told apart by where it stands.
        public static let repeatedIdentity = Code("REPEATED_IDENTITY")

        /// A change came from a run that a later event, its task's cancellation or its element leaving superseded,
        /// and was refused.
        public static let supersededRun = Code("SUPERSEDED_RUN")

        /// A part of a state named an element its collection no longer has: the read, the write or the post is
        /// dropped.
        public static let elementGone = Code("ELEMENT_GONE")
    }
}
