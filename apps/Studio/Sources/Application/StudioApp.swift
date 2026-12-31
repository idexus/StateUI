// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// A document workspace with an independent layout in each window.
public struct StudioApp: Application {
    /// Creates Studio for the current host.
    public init() {}

    /// The initial desk and the desks opened by document or group address.
    public var body: some Scene {
        WindowGroup { StudioDesk() }
        WindowGroup(.studioNotes) { address in StudioDesk(address: address.wrappedValue) }
    }
}
