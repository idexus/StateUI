// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// Which host of several takes each device named for their run.
/// Design: docs/design/tooling/repository.md#a-conformance-run
enum HostDevices {
    /// The device each of `hosts` takes of those `named`: a device goes to the one host that takes it - as `takes`
    /// says, the host's own choice among its destinations - and a host takes one. A host named alone takes the
    /// device named, and refuses in its own words one that is not its.
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION` for a device no host named takes, one two take, and two
    ///   devices of one host.
    static func assigned(_ named: [String], to hosts: [HostFamily], takes: (HostFamily, String) -> Bool) throws -> [HostFamily: String] {
        var assigned: [HostFamily: String] = [:]
        for device in named {
            let takers = hosts.count == 1 ? hosts : hosts.filter { takes($0, device) }
            guard let host = takers.first else {
                let asked = hosts.map(\.rawValue).joined(separator: ", ")
                throw ToolingError(.invalidConfiguration, "No host of \(asked) takes \(device) - `stateui devices --host <host>` lists each host's.")
            }
            guard takers.count == 1 else {
                let both = takers.map(\.rawValue).joined(separator: " and ")
                throw ToolingError(.invalidConfiguration, "\(device) is a device of \(both): name it by its id.")
            }
            if let taken = assigned[host] {
                throw ToolingError(.invalidConfiguration, "\(host.folder)'s families run on one device: \(taken) and \(device) are both its.")
            }
            assigned[host] = device
        }
        return assigned
    }
}
