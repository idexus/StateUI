// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// Another machine a name stands for: a guest of this Mac - with its pairing, where it is paired - or a machine paired.
enum OtherMachine: Sendable {
    case guest(ParallelsGuests.Guest, paired: RemoteMachine?)
    case paired(RemoteMachine)
}

/// The machines that work for this one, listed once: which of them a name stands for, told with nothing started or
/// laid - what refuses a name before a round starts is what reaches the machine in it.
/// Design: docs/design/tooling/service.md#work-on-another-machine
struct OtherMachines: Sendable {
    /// This Mac's guests; nil where Parallels' prlctl is not here.
    let guests: [ParallelsGuests.Guest]?
    /// The machines paired with the project.
    let remotes: [RemoteMachine]

    /// The machine `device` names - for `host`'s work, or any work of the checkout where none is given: a guest of
    /// `host`'s system, by name or id, else a machine paired running `host` as its own program - on its devices where
    /// `onItsDevice`.
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION` where none is named, the name is no guest's nor a machine's
    ///   paired, or the guest runs another system; `MISSING_TOOLCHAIN` where a guest is meant and prlctl is not here.
    func named(_ device: String?, for host: HostFamily?, onItsDevice: Bool = false) throws -> OtherMachine {
        guard let device else {
            throw ToolingError(.invalidConfiguration, "No machine is named for \(host?.folder ?? "the") work: `stateui devices` lists them.")
        }
        let paired = remotes.first { machine in
            machine.name == device && (host.map { onItsDevice ? machine.deviceHosts.contains($0) : machine.machineHosts.contains($0) } ?? true)
        }
        if !onItsDevice, host.map({ HostPlaces.place(of: $0) == .guest }) ?? true, guests != nil || paired == nil {
            guard let guests else {
                throw ToolingError(.missingToolchain, "Parallels Desktop's prlctl is not here: its Pro or Business edition has it.")
            }
            if let guest = guests.first(where: { $0.name == device || $0.id == device }) {
                if let host, guest.system != ParallelsGuests.system(for: host) {
                    throw ToolingError(.invalidConfiguration, "\(guest.name) runs \(guest.os): a \(host.folder) head is built in another system.")
                }
                return .guest(guest, paired: paired)
            }
            if paired == nil {
                throw ToolingError(.invalidConfiguration, "No guest named \(device) stands here: `stateui devices` lists them.")
            }
        }
        guard let paired else {
            let listed = host.map { "`stateui devices --host \($0.rawValue)`" } ?? "`stateui remote list`"
            throw ToolingError(.invalidConfiguration, "No guest or machine paired named \(device) works \(host.map { "\($0.folder) heads" } ?? "this checkout") here: \(listed) lists them.")
        }
        return .paired(paired)
    }
}
