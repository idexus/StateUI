// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@_spi(Host) extension HostShare {
    /// Converts the error from a sharing service or an activity into its reported outcome.
    public static func failure(_ error: any Error) -> Result<ShareResult, ActFailure> {
        if let cocoa = error as? CocoaError, cocoa.code == .userCancelled { return .success(.cancelled) }
        return .failure(ActFailure(error.localizedDescription))
    }

    /// What Apple's share sheets take: the words, then the address as a URL - each only where it is given.
    public var items: [Any] {
        var items: [Any] = []
        if let text { items.append(text) }
        if let url = address.flatMap(URL.init(string:)) { items.append(url) }
        return items
    }
}
