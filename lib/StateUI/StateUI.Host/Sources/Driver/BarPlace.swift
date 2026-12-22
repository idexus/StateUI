// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Where the bar showing an item stands: over its page, at its page's foot, or a `Toolbar` in content.
@_spi(Host) public enum BarPlace: Equatable, Sendable { case top, foot, content }
