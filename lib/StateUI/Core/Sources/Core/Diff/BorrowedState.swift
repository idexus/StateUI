// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Marks a wrapper whose state is owned elsewhere - `Binding`, to a state or to a
/// part of one. The walk stops at one, so borrowed storage is never adopted as
/// the borrower's own.
@MainActor
protocol BorrowedState {
    /// What the wrapper borrows from: the storage behind a whole `@State` and which
    /// part of it.
    var lends: (lender: AnyObject, lent: AnyHashable?) { get }
}
