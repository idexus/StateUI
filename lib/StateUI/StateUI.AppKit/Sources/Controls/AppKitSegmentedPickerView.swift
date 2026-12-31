// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A picker offering its values as segments or as a bar of tabs: AppKit's segmented control, one segment selected at a time.
/// Design: docs/design/views/controls.md#a-pickers-kind
@MainActor
final class AppKitSegmentedPickerView: NSSegmentedControl, AppKitChoosing {
    var onSelectionChanged: ((Int) -> Void)?
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?
    var picture: ((HostPicture) -> NSImage?)?

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    /// Segments, or a bar of tabs, dressed as a window's row of them.
    init(asTabs: Bool) {
        super.init(frame: .zero)
        trackingMode = .selectOne
        if asTabs {
            dressAsTabs()
            controlSize = .large
        }
        target = self
        action = #selector(userSelected)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitSegmentedPickerView is created in code")
    }

    /// The words each segment is known by: those it shows, else what its picture says for them.
    var itemTitles: [String] {
        (0..<segmentCount).map { place in
            let shown = label(forSegment: place) ?? ""
            return shown.isEmpty ? image(forSegment: place)?.accessibilityDescription ?? "" : shown
        }
    }

    func apply(
        items: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title: String?, font: NSFont, textColor: NSColor,
        tint: NSColor?, alignment: TextAlignment, enabled: Bool, open: Bool, writeOpen: Bool
    ) {
        ProgramWrite.perform {
            let write = written.write(items, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
            if let choices = write.options { show(choices, picture: picture) }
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
        sendAction(action, to: target)
    }
}
#endif
