// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension HostConnectivityInfo {
    /// The network by `NetworkAccess`'s number and a set of bits for the connections in use: 1 Bluetooth, 2
    /// cellular, 4 Ethernet, 8 Wi-Fi.
    public init(access: Int32, connections bits: Int32) {
        let kinds: [(bit: Int32, transport: NetworkTransport)] = [
            (1, .bluetooth), (2, .cellular), (4, .ethernet), (8, .wifi),
        ]
        self.init(
            networkAccess: NetworkAccess(rawValue: access) ?? .unknown,
            transports: kinds.filter { bits & $0.bit != 0 }.map(\.transport))
    }
}
