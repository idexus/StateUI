// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A picker offering its values as segments: UIKit's segmented control, which tells only the user's selection. A segment draws
/// words or a picture, never both: its words name the picture it shows for them.
/// Design: docs/design/views/controls.md#a-pickers-options
@MainActor
final class UIKitSegmentedPickerView: UISegmentedControl, UIKitChoosing {
    var onSelectionChanged: ((Int) -> Void)?
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    private(set) var title: String?

    var options: [ShownChoice] { written.options }
    var selectedIndex: Int? { selectedSegmentIndex == UISegmentedControl.noSegment ? nil : selectedSegmentIndex }

    init() {
        super.init(frame: .zero)
        addAction(UIAction { [weak self] _ in
            guard let self, let selectedIndex else { return }
            onSelectionChanged?(selectedIndex)
        }, for: .valueChanged)
    }

    /// Named, a group VoiceOver says the name of as it comes to a segment; UIKit's own answer leaves the name unsaid.
    override var accessibilityContainerType: UIAccessibilityContainerType {
        get { accessibilityLabel == nil ? super.accessibilityContainerType : .semanticGroup }
        set { super.accessibilityContainerType = newValue }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitSegmentedPickerView is made in code")
    }

    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title: String?) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let shown = write.options {
            removeAllSegments()
            for (place, option) in shown.enumerated() {
                if let picture = option.image(height: UIKitPickerView.pictureHeight, onABar: true) {
                    insertSegment(with: picture, at: place, animated: false)
                } else {
                    insertSegment(withTitle: option.words, at: place, animated: false)
                }
            }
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
