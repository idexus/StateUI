// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A slot of the fixed region arrangement: one region, or a row or column of further slots.
enum SplitSkeletonNode: Equatable {
    case region(SplitRegionID)
    case branch(Orientation, [SplitNodeID])
}
