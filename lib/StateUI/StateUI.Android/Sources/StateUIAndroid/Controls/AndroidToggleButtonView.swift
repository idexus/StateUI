// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A toggle as a button that stays pressed while it is on - its form on a toolbar: an `android.widget.ToggleButton`,
/// its words its own both ways, where Android's would say its own "on" and "off".
/// Design: docs/design/platforms/android/controls.md#a-toggle-buttons-words
@MainActor
final class AndroidToggleButtonView: AndroidToggleView {
    init() {
        super.init(form: .button) { _ in Java.new(JavaAPI.toggleButton, JavaAPI.newToggleButton, .object(AndroidRuntime.context)) }
    }

    /// Its words as they show, the button's on and off alike - a toggle button shows its own otherwise.
    override func show(_ text: String) {
        let string = Java.string(text)
        Java.call(reference, JavaAPI.setTextOn, .object(string))
        Java.call(reference, JavaAPI.setTextOff, .object(string))
        Java.release(local: string)
        super.show(text)
    }
}
