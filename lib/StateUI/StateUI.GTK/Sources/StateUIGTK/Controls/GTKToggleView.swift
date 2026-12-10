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

    /// The layout its content stands in, where its words stand; nil for a toggle made for its words.
    /// Design: docs/design/host/layout.md#a-toggles-content
    let contentLayout: GTKSingleChildView?

    /// Makes the view of `widget` in `form`, whose `control` notifies `property` as it turns; `holdsContent` makes it
    /// for the views it stands in place of its words.
    init(_ widget: GTKWidget, form: ToggleForm, control: GTKWidget, turning property: String, holdsContent: Bool = false) {
        self.control = control
        self.form = form
        contentLayout = holdsContent ? GTKSingleChildView() : nil
        if let contentLayout { gtk_widget_add_css_class(contentLayout.widget, GTKStyleSheet.buttonContent) }
        super.init { _ in widget }
        connectNotify(UnsafeMutableRawPointer(control), property, number: number) { _, _, data in
            MainActor.assumeIsolated {
                guard let view = GTKView.find(viewNumber(data)) as? GTKToggleView else { return }
                view.showWords()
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

    /// What it shows of its words - and, a button, of its pictures - on and off; words out of sight name it still
    /// (`MountedElement.accessibilityDescription`).
    private(set) var face = ToggleFace<HostPicture>(said: nil, form: .button, hasText: true)

    /// Whether its words stand in sight, standing as it stands.
    var wordsShown: Bool {
        var face = face
        face.hasText = !words.isEmpty
        return face.shown(isOn: isOn).text
    }

    /// Shows its words - and pictures - as `face` says.
    func setFace(_ face: ToggleFace<HostPicture>) {
        self.face = face
        showWords()
    }

    /// Shows its words again as its face says, standing as it stands: each form its own way.
    func showWords() {}

    override func detach() {
        super.detach()
        onToggled = nil
    }
}
