// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A picker as the browser shows it - a `<select>`, segments, radio buttons or a bar of tabs: told the user's selection by its place.
/// Design: docs/design/views/controls.md#a-pickers-kind
@MainActor
protocol WebChoosing: WebWordsView {
    var onSelectionChanged: (Int) -> Void { get set }
    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title words: String?)
}

extension WebPickerView: WebChoosing {}
