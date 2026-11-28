// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension HostActCall {
    /// The act's name - what a host and the diagnostics read.
    var name: String { act.name }

    /// An act the library sends with nobody waiting, its arguments as its member
    /// declares.
    init<Owner: Contract, each Argument: HostRepresentable, Answer>(
        _ act: ElementAct<Owner, (repeat each Argument), Answer>,
        _ arguments: repeat each Argument
    ) {
        self.init(act: act.token, arguments: MemberValues.encode(repeat each arguments), completion: nil)
    }
}
