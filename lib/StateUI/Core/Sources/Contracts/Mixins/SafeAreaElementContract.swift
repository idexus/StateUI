// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An element that may run under what stands over its page, as a page's own content: a layout, a scroller, a list.
public enum SafeAreaElementContract: Tier {
    /// The tier's name.
    public static let name = "SafeAreaElement"

    /// The edges the element runs under what stands over its page on.
    public static let ignoresSafeArea = ElementProperty<Self, SafeAreaEdges>("ignoresSafeArea", layer: .adaptive)

    /// The tier's own members.
    public static let members: [any ContractMember] = [ignoresSafeArea]
}
