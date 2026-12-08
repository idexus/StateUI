// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import CStateUIGTK

/// A control that stands on or off - a switch, a check box - and the turn the user makes, told through one road.
/// Design: docs/design/platforms/gtk/controls.md#on-or-off
@MainActor
class GTKToggleView: GTKView {
    /// What the control does when it turns, handed whether it stands on.
    var onToggled: ((Bool) -> Void)?

    /// The widget that turns: the view's own, or the switch in a switch's row.
    let control: GTKWidget

    /// The form it is made as.
    let form: ToggleForm

    /// Makes the view of `widget` in `form`, whose `control` notifies `property` as it turns.
    init(_ widget: GTKWidget, form: ToggleForm, control: GTKWidget, turning property: String) {
        self.control = control
        self.form = form
        super.init { _ in widget }
        connectNotify(UnsafeMutableRawPointer(control), property, number: number) { _, _, data in
            MainActor.assumeIsolated {
                guard let view = GTKView.find(viewNumber(data)) as? GTKToggleView else { return }
                view.onToggled?(view.isOn)
            }
        }
    }

    override var presentedControl: GTKWidget { control }

    /// Whether the control stands on.
    var isOn: Bool { false }

    /// Turns the control on or off.
    func setOn(_ on: Bool) {}

    /// Turns it as the user's click does: the control flips and reports the turn.
    func turnAsTheUser() {
        guard gtk_widget_is_sensitive(control) != 0 else { return }
        _ = gtk_widget_activate(control)
    }

    /// The words beside it, in their look: each form stands them its own way - in sight where `wordsShown`.
    func setCaption(_ text: String, look: TextLook) {}

    /// The words last given.
    var words = ""

    /// Whether its words stand in sight; out of sight they name it still (`MountedElement.accessibilityDescription`).
    private(set) var wordsShown = true

    /// Stands its words in sight or out of it.
    func setWordsShown(_ shown: Bool) {
        guard shown != wordsShown else { return }
        wordsShown = shown
        showWords()
    }

    /// Shows its words again as `wordsShown` says: each form its own way.
    func showWords() {}

    override func detach() {
        super.detach()
        onToggled = nil
    }
}
