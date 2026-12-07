// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// A job Parallels lost before running it: `prlctl exec` then answers `PrlJob_GetResult` or `PrlJob_GetRetCode` and
/// the program never ran - so it is asked again, a few times.
/// Design: docs/design/tooling/guests.md#a-job-parallels-lost
enum LostJob {
    /// How many times a program is asked in all.
    static let asks = 5

    /// Whether `said` - what `prlctl exec` wrote - tells of a job lost.
    static func told(by said: String) -> Bool {
        said.contains("PrlJob_GetResult") || said.contains("PrlJob_GetRetCode")
    }
}
