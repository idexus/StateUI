// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension HostBatteryInfo {
    /// A desktop's power: no battery - the machine on mains, no charge to tell - or one charged to `level`, 0 to 1:
    /// charging, else discharging off mains, else full where it says so and waiting on mains where not.
    public init(present: Bool, level: Double, charging: Bool, onMains: Bool, full: Bool, saving: Bool) {
        let saver: EnergySaver = saving ? .on : .off
        guard present else {
            self.init(chargeLevel: nil, state: .notPresent, powerSource: .ac, energySaver: saver)
            return
        }
        let state: BatteryState = charging ? .charging : !onMains ? .discharging : full ? .full : .notCharging
        self.init(
            chargeLevel: level.isFinite ? min(max(level, 0), 1) : 0, state: state,
            powerSource: onMains ? .ac : .battery, energySaver: saver)
    }
}
