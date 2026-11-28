// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WebElement {
    /// The pointer over the bar's item coming or going, told as a view's is - a finger hovering over nothing - or a
    /// press on it beginning or ending.
    func hearOnBar(_ event: EventKey) {
        guard let host, element.handler(event) != nil else { return }
        if event == .pressed || event == .released { return send(event, []) }
        _ = element.hear(.pointer(event, Point(x: 0, y: 0), byFinger: WebRelay.eventPointer.kind == .touch), in: host.runtime)
    }
}
