// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A picker offering its values as segments: UIKit's segmented control, which tells only the user's selection.
/// Design: docs/design/views/controls.md#a-pickers-kind
@MainActor
final class UIKitSegmentedPickerView: UISegmentedControl, UIKitChoosing {
    var onSelectionChanged: ((Int) -> Void)?
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    private(set) var title: String?

    var options: [String] { written.options }
    var selectedIndex: Int? { selectedSegmentIndex == UISegmentedControl.noSegment ? nil : selectedSegmentIndex }

    init() {
        super.init(frame: .zero)
        addAction(UIAction { [weak self] _ in
            guard let self, let selectedIndex else { return }
            onSelectionChanged?(selectedIndex)
        }, for: .valueChanged)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitSegmentedPickerView is made in code")
    }

    func setOptions(_ options: [String], selectedIndex: Int, writeSelection: Bool, title: String?) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let shown = write.options {
            removeAllSegments()
            for (place, caption) in shown.enumerated() { insertSegment(withTitle: caption, at: place, animated: false) }
        }
        if write.writesSelection { selectedSegmentIndex = write.selectedIndex ?? UISegmentedControl.noSegment }
        self.title = title
    }

    func userSelected(_ place: Int) {
        guard written.options.indices.contains(place) else { return }
        selectedSegmentIndex = place
        onSelectionChanged?(place)
    }

    func setLook(_ look: TextLook, alignment: TextAlignment) {
        setTitleTextAttributes(look.attributes(color: .label, in: traitCollection), for: .normal)
    }

    func setTint(_ tint: UIColor?) {
        selectedSegmentTintColor = tint
    }
}
#endif
