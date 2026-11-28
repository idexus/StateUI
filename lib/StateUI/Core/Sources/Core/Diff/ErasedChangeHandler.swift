// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What `.onChanged` runs, the value's type erased - what a node stores: the old value and the new one.
typealias ErasedChangeHandler = @MainActor (Any, Any) async throws -> Void
