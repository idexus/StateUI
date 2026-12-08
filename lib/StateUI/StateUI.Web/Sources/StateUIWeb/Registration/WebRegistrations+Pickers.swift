// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WebRegistrations {
    /// A Picker: its choices, the one selected, their words' look, and the selection the user makes.
    static func pickers(_ registry: Registry<WebDOMView>) {
        // Each presentation is another control: the picker is made as the one it is made with.
        registry.add(PickerContract.self, create: { reports -> WebDOMView in
            let picker: any WebChoosing = switch PickerOptions.kind(made: reports.made) {
            case .menu: WebPickerView()
            case .segmented: WebChoiceGroupView(segmented: true)
            case .radio: WebChoiceGroupView(segmented: false)
            }
            picker.onSelectionChanged = { index in
                reports.report(ChoiceElementContract.selectedIndex, index, as: ChoiceElementContract.selectedIndexChanged)
            }
            return picker
        }, members: { (picker: Registration<PickerContract, WebDOMView>) in
            picker.applies(
                ChoiceElementContract.options, ChoiceElementContract.selectedIndex, PlaceholderElementContract.placeholder) { view, values in
                (view as! any WebChoosing).setOptions(
                    values[ChoiceElementContract.options] ?? [], selectedIndex: values[ChoiceElementContract.selectedIndex] ?? -1,
                    writeSelection: values.changed(ChoiceElementContract.selectedIndex), title: values[PlaceholderElementContract.placeholder])
            }
            picker.applies(TextMembers.lookMembers) { view, values in
                (view as! any WebChoosing).setLook(TextMembers.look(of: values))
            }
            picker.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            picker.declares(ChoiceElementContract.selectedIndexChanged)
        })
    }
}
