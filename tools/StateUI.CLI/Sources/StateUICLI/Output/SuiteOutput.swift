// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUITooling
import StateUIToolingProtocol

extension SuiteResult {
    var phaseLines: [String] { phases.map { "\($0.status.label)  \($0.name)" } }
}
