// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A picker offering its values as segments: AppKit's segmented control, one segment selected at a time.
/// Design: docs/design/views/controls.md#a-pickers-kind
@MainActor
final class AppKitSegmentedPickerView: NSSegmentedControl, AppKitChoosing {
    var onSelectionChanged: ((Int) -> Void)?
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    convenience init() {
        self.init(labels: [], trackingMode: .selectOne, target: nil, action: nil)
        target = self
        action = #selector(userSelected)
    }

    var itemTitles: [String] { (0..<segmentCount).map { label(forSegment: $0) ?? "" } }

    func apply(
        items: [String], selectedIndex: Int, writeSelection: Bool, title: String?, font: NSFont, textColor: NSColor,
        tint: NSColor?, alignment: TextAlignment, enabled: Bool, open: Bool, writeOpen: Bool
    ) {
        ProgramWrite.perform {
            let write = written.write(items, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
            if let choices = write.options {
                segmentCount = choices.count
                for (place, caption) in choices.enumerated() { setLabel(caption, forSegment: place) }
            }
            if write.writesSelection { selectedSegment = write.selectedIndex ?? -1 }
            self.font = font
            selectedSegmentBezelColor = tint
            isEnabled = enabled
        }
    }

    @objc private func userSelected() {
        onSelectionChanged?(selectedSegment)
    }

    func chooseForTesting(index: Int) {
        selectedSegment = index
        userSelected()
    }
}
#endif
