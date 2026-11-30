// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a workspace shows for one opening: the title on its tab and the content it presents.
///
///     SplitTab(tab.item.title) {
///         TextEditor(document.$text)
///     }
///
/// A workspace makes the content the first time the tab is selected and keeps it while the tab stays open.
public struct SplitTab<Content: Views> {
    let title: String
    let content: () -> Content

    /// A tab with a title and the content its workspace presents when it is selected.
    public init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }
}
