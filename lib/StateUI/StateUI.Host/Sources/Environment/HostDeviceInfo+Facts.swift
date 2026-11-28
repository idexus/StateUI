// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension HostDeviceInfo {
    /// The device as five words - its model, its maker, its name, its system's version, and "1" for a virtual
    /// machine - on `platform`, in `formFactor`; nil for any other count of words.
    public init?(words: [String], formFactor: FormFactor, platform: String) {
        guard words.count == 5 else { return nil }
        self.init(
            formFactor: formFactor, platform: platform, model: words[0], manufacturer: words[1], name: words[2],
            platformVersion: words[3], isVirtual: words[4] == "1")
    }
}
