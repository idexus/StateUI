// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// What a run of a host's suite does with the API records of the host's modules.
/// Design: docs/design/tooling/repository.md#the-api-records
public enum APIRecords: Sendable {
    /// Held to what the modules declare.
    case held

    /// Written from what the modules declare.
    case recorded

    /// Not read: a conformance round, whose families prove no module's API.
    case leftOut
}

extension ProcessEnvironment {
    /// An API phase's environment: no recording variable a run was handed, the record written where asked.
    /// Design: docs/design/tooling/repository.md#the-api-records
    func forAPIRecord(_ records: APIRecords) -> ProcessEnvironment {
        let held = removing("STATEUI_UPDATE_EXPORTS", "STATEUI_STALE_ONLY")
        return records == .recorded ? held.setting("STATEUI_UPDATE_EXPORTS", to: "1") : held
    }
}
