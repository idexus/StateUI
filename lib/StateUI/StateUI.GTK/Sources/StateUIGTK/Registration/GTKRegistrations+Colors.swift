// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKRegistrations {
    /// A ColorPicker: the color, and what the user chooses; whether the dialog offers opacity.
    static func colors(_ registry: Registry<GTKView>) {
        registry.add(ColorPickerContract.self, create: { reports in
            let picker = GTKColorPickerView()
            picker.onSelectionChanged = { color in
                reports.report(ColorPickerContract.color, color, as: ColorPickerContract.colorChanged)
            }
            return picker
        }, members: { picker in
            picker.applies(ColorPickerContract.color, ColorPickerContract.choosesOpacity) { view, values in
                view.apply(
                    color: values[ColorPickerContract.color] ?? ColorChoiceArithmetic.unset,
                    write: values.changed(ColorPickerContract.color),
                    choosesOpacity: values[ColorPickerContract.choosesOpacity] ?? false)
            }
            picker.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            picker.declares(ColorPickerContract.colorChanged)
        })
    }
}
