// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a control turned on and off shares - a check box, a switch, a menu's and a toolbar's toggle: its
/// position, given in its initializer, and `onToggled`, what the user's turn does.
///
///     Toggle("Wi-Fi", isOn: $wifi)
///         .onToggled { on in log("Wi-Fi \(on)") }
public protocol ToggleElement: PropertyContainer {}

extension ToggleElement where Modified == Self {
    /// What the user's turn does, handed the position it turned to; it runs after the state's write.
    public func onToggled(_ handler: @escaping @MainActor (Bool) throws -> Void) -> Modified {
        modified { $0.addHandler(ToggleElementContract.toggled, handler) }
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onToggled(policy: GatePolicy, _ handler: @escaping ValueEventHandler<Bool>) -> Modified {
        modified { $0.addHandler(ToggleElementContract.toggled, policy: policy, handler) }
    }
}

extension ToggleElement where Modified == Self {
    /// Its picture while off, in the place its label's picture stands in while on; without it that one stands both ways. A
    /// menu's entry, a bar's item and a toggle's button show it; a switch or a box among views shows its words alone.
    ///
    ///     Toggle(isOn: $playing) { Label("Playback", icon: .pause) }
    ///         .kind(.button)
    ///         .offIcon(.play)
    public func offIcon(_ value: ImageSource) -> Modified {
        // A file with no name and a picture of no bytes are none.
        let base = node.properties[IconElementContract.icon.token].flatMap(ImageSource.init(memberValue:))
        if base?.isEmpty != false { complain(ToggleElementContract.offIconAlone, code: .unsupportedContext) }
        return setValue(ToggleElementContract.offIcon, value)
    }
}

extension ToggleElementContract {
    /// What is said of a toggle given a picture for off and none for on.
    static let offIconAlone = "A Toggle's .offIcon stands for its Label's picture while it is off, and its Label says none: "
        + "write one, Label(\"Lock\", icon: .lock)"
}
