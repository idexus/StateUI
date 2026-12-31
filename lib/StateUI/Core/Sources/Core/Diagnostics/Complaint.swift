// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One thing the library says when an application hands it something it cannot use: its words, and the code
/// naming which complaint it is.
///
///     Complaints.route { complaint in
///         if complaint.code == .repeatedIdentity { identitiesRepeated += 1 }
///         logger.notice("\(complaint)")
///     }
///
/// The words are for a reader and may be mended between versions; the code stays.
public struct Complaint: Sendable, Equatable, CustomStringConvertible {
    /// Which complaint this is; nil where the library has given it no code yet.
    public let code: Code?

    /// What it says.
    public let message: String

    /// The code in brackets before the words - `[REPEATED_IDENTITY] two siblings share …` - and the words alone
    /// where the complaint has no code.
    public var description: String {
        code.map { "[\($0)] \(message)" } ?? message
    }
}
