// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AndroidRegistrations {
    /// A Picker: its options, the selection and the title shown without one, its list opened and closed, and
    /// the words' look.
    static func pickers(_ registry: Registry<AndroidView>) {
        // Each presentation is another control: the picker is made as the one it is made with.
        registry.add(PickerContract.self, create: { reports in
            let picker = AndroidPickerView(kind: PickerOptions.kind(made: reports.made))
            picker.onSelectionChanged = { index in
                reports.report(ChoiceElementContract.selectedIndex, index, as: ChoiceElementContract.selectedIndexChanged)
            }
            picker.onOpened = { reports.raise(PopupElementContract.opened) }
            picker.onClosed = { reports.raise(PopupElementContract.closed) }
            return picker
        }, members: { picker in
            picker.applies(ChoiceElementContract.options, ChoiceElementContract.selectedIndex, PlaceholderElementContract.placeholder) {
                view, values in
                view.setOptions(
                    values[ChoiceElementContract.options] ?? [], selectedIndex: values[ChoiceElementContract.selectedIndex] ?? -1,
                    writeSelection: values.changed(ChoiceElementContract.selectedIndex), title: values[PlaceholderElementContract.placeholder] ?? "")
            }
            picker.property(PopupElementContract.isOpen) { view, open in
                if open == true { view.openList() }
            }
            picker.applies(
                TextMembers.lookMembers, TextAlignmentElementContract.horizontalTextAlignment) { view, values in
                view.setLook(
                    TextMembers.look(of: values),
                    alignment: values[TextAlignmentElementContract.horizontalTextAlignment] ?? .start)
            }
            picker.property(TintElementContract.tint) { view, tint in view.setTint(tint?.memberValue) }
            picker.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            picker.declares(ChoiceElementContract.selectedIndexChanged)
            picker.declares(PopupElementContract.opened)
            picker.declares(PopupElementContract.closed)
        })
    }
}
