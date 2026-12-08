// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKRegistrations {
    /// A Picker: its choices and the one selected, which the user selects too, and the look of the selected one's
    /// words.
    static func pickers(_ registry: Registry<GTKView>) {
        // Each presentation is another control: the picker is made as the one it is made with.
        registry.add(PickerContract.self, create: { reports -> GTKView in
            let picker: any GTKChoosing = switch PickerOptions.kind(made: reports.made) {
            case .menu: GTKPickerView()
            case .segmented: GTKChoiceGroupView(segmented: true)
            case .radio: GTKChoiceGroupView(segmented: false)
            }
            picker.onSelectionChanged = { index in
                reports.report(ChoiceElementContract.selectedIndex, index, as: ChoiceElementContract.selectedIndexChanged)
            }
            return picker
        }, members: { (picker: Registration<PickerContract, GTKView>) in
            picker.applies(ChoiceElementContract.options, ChoiceElementContract.selectedIndex) { view, values in
                (view as! any GTKChoosing).setOptions(
                    values[ChoiceElementContract.options] ?? [], selectedIndex: values[ChoiceElementContract.selectedIndex] ?? -1,
                    writeSelection: values.changed(ChoiceElementContract.selectedIndex))
            }
            picker.applies(TextMembers.lookMembers) { view, values in
                // A drop-down's words are its button's; a group's buttons take the box's, which GTK's CSS hands on.
                let part = view is GTKPickerView ? " > button" : ""
                (view as! any GTKChoosing).setWordsClass(
                    GTKStyleSheet.words(TextMembers.look(of: values), placeholder: nil, in: part))
            }
            picker.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            picker.declares(ChoiceElementContract.selectedIndexChanged)
        })
    }
}
