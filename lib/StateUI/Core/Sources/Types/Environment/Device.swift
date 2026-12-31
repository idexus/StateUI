// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The device the application runs on: what it is, its display, its battery, its network and what the user asked of
/// it to use it. A view reads the one fact it shows, and builds again when that fact changes.
///
///     @Environment(\.device) private var device
///
///     Text(device.info.formFactor == .phone ? "Phone" : "Larger screen")
@MainActor
public final class Device {
    /// What the device is: its form factor, platform, model and name.
    public let info: DeviceInfo

    /// Its display: its size, density, orientation and refresh rate.
    public let display: DeviceDisplay

    /// Its battery: the charge, whether it charges, from what, and the energy saver.
    public let battery: Battery

    /// Its network: whether there is access, and over what.
    public let connectivity: Connectivity

    /// What the user asked of the system to use it: less motion, more contrast, a screen reader, larger words.
    public let accessibility: AccessibilitySettings

    /// A device as a test or a preview fakes it, for one branch with `.environment(...)`; what is not said starts as
    /// a headless host's does.
    ///
    ///     Device(connectivity: Connectivity(networkAccess: .none))
    public init(
        info: DeviceInfo = DeviceInfo(), display: DeviceDisplay = DeviceDisplay(), battery: Battery = Battery(),
        connectivity: Connectivity = Connectivity(), accessibility: AccessibilitySettings = AccessibilitySettings()
    ) {
        self.info = info
        self.display = display
        self.battery = battery
        self.connectivity = connectivity
        self.accessibility = accessibility
    }
}

extension Device {
    /// Whether the platform the application runs on honors `member` - its host realizes it. Where it does not,
    /// writing the member changes nothing, so a view may leave out what asks for it; the platform contract says why.
    ///
    ///     if device.honors(MapContract.showsTraffic) {
    ///         Toggle("Traffic", isOn: $traffic)
    ///     }
    public func honors<Owner: Contract, Value>(
        _ member: ElementProperty<Owner, Value>
    ) -> Bool {
        WornMembers.declares(member) && HostRealizations.honors(member.token.key, of: member.owner)
    }

    /// Whether the platform the application runs on raises `event` - its host realizes it.
    public func honors<Owner: Contract, Payload>(_ event: ElementEvent<Owner, Payload>) -> Bool {
        WornMembers.declares(event) && HostRealizations.honors(event.token.key, of: event.owner)
    }

    /// Whether the platform the application runs on honors a tier's `member` on `element` - its host realizes it
    /// there; another element wearing the tier may differ.
    ///
    ///     if device.honors(PopupElementContract.isOpen, on: PickerContract.self) {
    ///         Button("Open the list") { showing = true }
    ///     }
    public func honors<Owner: Tier, Value, Element: ElementContract>(
        _ member: ElementProperty<Owner, Value>, on element: Element.Type
    ) -> Bool {
        WornMembers.declares(member, on: element) && HostRealizations.honors(member.name, of: Owner.name, on: Element.name)
    }

    /// Whether a closed vocabulary's specific case is supported on this element.
    /// Partial support without explicit case evidence answers false.
    public func honors<Owner: Tier, Value: RawRepresentable, Element: ElementContract>(
        _ member: ElementProperty<Owner, Value>, on element: Element.Type, value: Value
    ) -> Bool where Value.RawValue == Int32 {
        guard WornMembers.declares(member, on: element) else { return false }
        return HostRealizations.register?.honors(value.rawValue, of: member.name, on: Element.name, from: Owner.name) ?? false
    }

    /// Whether the platform the application runs on raises a tier's `event` on `element`.
    public func honors<Owner: Tier, Payload, Element: ElementContract>(
        _ event: ElementEvent<Owner, Payload>, on element: Element.Type
    ) -> Bool {
        WornMembers.declares(event, on: element) && HostRealizations.honors(event.name, of: Owner.name, on: Element.name)
    }

    /// Whether the platform the application runs on performs `act` - its host realizes it.
    ///
    ///     if device.honors(MapContract.moveToRegion) { Button("Old Town") { … } }
    public func honors<Owner: Contract, Arguments, Answer>(_ act: ElementAct<Owner, Arguments, Answer>) -> Bool {
        WornMembers.declares(act) && HostRealizations.honors(act.token.key, of: act.owner)
    }
}

