// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A toggle as a check box: an `android.widget.CheckBox`, its words beside its box.
@MainActor
final class AndroidCheckBoxView: AndroidToggleView {
    private var madeTint: JavaObject??

    init(holdsContent: Bool = false) {
        super.init(form: .checkbox, holdsContent: holdsContent) { _ in Java.new(JavaAPI.checkBox, JavaAPI.newCheckBox, .object(AndroidRuntime.context)) }
    }

    /// The box's color; nil puts back the platform's.
    func setTint(_ color: MemberValue?) {
        if madeTint == nil {
            madeTint = .some(Java.callObject(reference, JavaAPI.getButtonTintList).map(JavaObject.init))
        }
        guard let argb = color.flatMap(Self.argb) else {
            return Java.call(reference, JavaAPI.setButtonTintList, .object(madeTint??.reference))
        }
        let tint = Java.callStaticObject(JavaAPI.colorStateList, JavaAPI.colorStateListOf, .int(argb))
        Java.call(reference, JavaAPI.setButtonTintList, .object(tint))
        Java.release(local: tint)
    }
}
