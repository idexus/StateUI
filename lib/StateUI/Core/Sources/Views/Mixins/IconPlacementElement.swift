// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An element standing its picture beside its words - a button, a toggle, a link. Its `Label` says which side of them, how
/// far and in what square; a style says it for every element of a kind:
///
///     Style<Button>()
///         .iconSize(20)
///         .iconSpacing(6)
///         .iconSide(.top)
public protocol IconPlacementElement: PropertyContainer {}
