// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension UIKitRegistrations {
    /// A Picker - its options and the one selected, which the user selects too - a DatePicker and a TimePicker: the day
    /// or the time picked, in the range the tree gives - and a ColorPicker: the color chosen.
    static func pickers(_ registry: Registry<UIView>) {
        // Each presentation is another control: the picker is made as the one it is made with.
        registry.add(PickerContract.self, create: { reports -> UIView in
            let picker: any UIKitChoosing = switch PickerOptions.kind(made: reports.made) {
            case .menu: UIKitPickerView()
            case .segmented: UIKitSegmentedPickerView()
            case .radio: UIKitRadioPickerView()
            case .tabBar: UIKitTabBarPickerView()
            }
            picker.onSelectionChanged = { place in
                reports.report(ChoiceElementContract.selectedIndex, place, as: ChoiceElementContract.selectedIndexChanged)
            }
            picker.onOpened = { reports.raise(PopupElementContract.opened) }
            picker.onClosed = { reports.raise(PopupElementContract.closed) }
            return picker
        }, members: { (picker: Registration<PickerContract, UIView>) in
            picker.applies(PickerOptions.members, PlaceholderElementContract.placeholder) { view, values in
                (view as! any UIKitChoosing).setOptions(
                    PickerOptions.offered(by: values, oneOfTwo: view is UIKitSegmentedPickerView),
                    selectedIndex: values[ChoiceElementContract.selectedIndex] ?? -1,
                    writeSelection: values.changed(ChoiceElementContract.selectedIndex), title: values[PlaceholderElementContract.placeholder])
            }
            picker.applies(
                TextMembers.lookMembers, TextAlignmentElementContract.horizontalTextAlignment) { view, values in
                (view as! any UIKitChoosing).setLook(
                    TextMembers.look(of: values),
                    alignment: values[TextAlignmentElementContract.horizontalTextAlignment] ?? .start)
            }
            picker.property(TintElementContract.tint) { view, tint in
                (view as! any UIKitChoosing).setTint(tint.flatMap { UIColor(stateUI: $0.memberValue) })
            }
            picker.property(EnabledElementContract.isEnabled) { view, enabled in
                (view as! any UIKitChoosing).isEnabled = enabled ?? true
            }
            picker.declares(ChoiceElementContract.selectedIndexChanged)
            picker.declares(PopupElementContract.opened)
            picker.declares(PopupElementContract.closed)
        })

        registry.add(DatePickerContract.self, create: { reports in
            let picker = UIKitDatePickerView()
            picker.onSelectionChanged = { day in reports.report(DatePickerContract.date, day, as: DatePickerContract.dateChanged) }
            return picker
        }, members: { picker in
            picker.applies(
                DatePickerContract.date, DatePickerContract.minimum,
                DatePickerContract.maximum) { view, values in
                view.setRange(earliest: values[DatePickerContract.minimum], latest: values[DatePickerContract.maximum])
                if values.changed(DatePickerContract.date) { view.setDay(values[DatePickerContract.date]) }
            }
            picker.property(EnabledElementContract.isEnabled) { view, enabled in view.isEnabled = enabled ?? true }
            picker.declares(DatePickerContract.dateChanged)
        })

        registry.add(TimePickerContract.self, create: { reports in
            let picker = UIKitTimePickerView()
            picker.onSelectionChanged = { time in reports.report(TimePickerContract.time, time, as: TimePickerContract.timeChanged) }
            return picker
        }, members: { picker in
            picker.property(TimePickerContract.time) { view, time in view.setTime(time) }
            picker.property(EnabledElementContract.isEnabled) { view, enabled in view.isEnabled = enabled ?? true }
            picker.declares(TimePickerContract.timeChanged)
        })

        registry.add(ColorPickerContract.self, create: { reports in
            let picker = UIKitColorPickerView()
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
            picker.property(EnabledElementContract.isEnabled) { view, enabled in view.isEnabled = enabled ?? true }
            picker.declares(ColorPickerContract.colorChanged)
        })
    }
}
#endif
