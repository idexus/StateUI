// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import WinSDK

/// The programs an application registered its links from, kept for the user: a start takes away the registrations
/// its other copies made - never one it did not record - and keeps its own.
/// Design: docs/design/platforms/winui/runtime.md#a-link-opened
enum WinUILinks {
    /// What a start of the program at `own` takes away of `ledger` - every path but its own, a case variant of it
    /// included, each once - and the ledger it keeps: its own alone.
    static func renewed(_ ledger: [String], own: String) -> (stale: [String], kept: [String]) {
        var stale: [String] = []
        for path in ledger where path != own && !stale.contains(path) { stale.append(path) }
        return (stale, [own])
    }

    /// The programs whose registrations a start of this one takes away for the application `identity`, read from
    /// its ledger, which holds this program alone from now; none where it registers no link.
    static func takingOver(for identity: String, schemes: [String]) -> [String] {
        guard !schemes.isEmpty, !identity.isEmpty else { return [] }
        let (stale, kept) = renewed(read(identity), own: program)
        write(kept, identity)
        return stale
    }

    /// This program's path, as the relay registers it.
    static var program: String {
        var path = [UInt16](repeating: 0, count: Int(MAX_PATH))
        let count = GetModuleFileNameW(nil, &path, DWORD(path.count))
        return String(decoding: path.prefix(Int(count)), as: UTF16.self)
    }

    /// Where each application's ledger stands, a value named by its identity.
    private static let ledgers = #"Software\StateUI\Links"#

    /// The user's own keys: `HKEY_CURRENT_USER`, a sign-extended constant.
    private static var currentUser: HKEY? { HKEY(bitPattern: UInt(bitPattern: Int(Int32(bitPattern: 0x8000_0001)))) }

    /// The programs the ledger of `identity` holds.
    static func read(_ identity: String) -> [String] {
        ledgers.withCString(encodedAs: UTF16.self) { key in
            identity.withCString(encodedAs: UTF16.self) { name in
                var size: DWORD = 0
                guard RegGetValueW(currentUser, key, name, DWORD(RRF_RT_REG_MULTI_SZ), nil, nil, &size) == 0, size > 0
                else { return [] }
                var units = [UInt16](repeating: 0, count: Int(size) / 2)
                guard RegGetValueW(currentUser, key, name, DWORD(RRF_RT_REG_MULTI_SZ), nil, &units, &size) == 0
                else { return [] }
                return units.split(separator: 0).map { String(decoding: $0, as: UTF16.self) }
            }
        }
    }

    /// Keeps `paths` as the ledger of `identity`: each ended by a nought, the list by another.
    static func write(_ paths: [String], _ identity: String) {
        let units: [UInt16] = paths.flatMap { Array($0.utf16) + [UInt16(0)] } + [0]
        ledgers.withCString(encodedAs: UTF16.self) { key in
            identity.withCString(encodedAs: UTF16.self) { name in
                _ = RegSetKeyValueW(currentUser, key, name, DWORD(REG_MULTI_SZ), units, DWORD(units.count * 2))
            }
        }
    }
}
