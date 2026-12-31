// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A state that can say what the author calls it - worn by the storage, the one
/// object that is the state across renders.
@MainActor
protocol AuthorNamed: AnyObject {
    /// What the author calls it, once a reflection walk has said.
    var authorName: String? { get }
}
