// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A view content scrolls by - a ScrollView's, an ItemsView's - kept clear of a panel's header over it.
/// Design: docs/design/host/layout.md#the-safe-area
@MainActor
protocol WebPageScroller: InsetScroller {
    var standingChanged: (() -> Void)? { get set }
}

extension WebDOMView {
    /// The padding keeping `clearance` clear, beside `authored`; nil keeping nothing clear.
    func padding(keeping clearance: Clearance, beside authored: Insets? = nil) -> (padding: Insets?, scroll: Insets?) {
        guard clearance != .none else { return (authored, nil) }
        let direction: LayoutDirection = isRightToLeft ? .rightToLeft : .leftToRight
        return (
            SafeAreaArithmetic.padding(authored ?? Insets(0), keeping: clearance, direction: direction),
            SafeAreaArithmetic.padding(Insets(0), keeping: clearance, direction: direction))
    }
}

extension WebPageScroller where Self: WebDOMView {
    var standing: (offset: Point, reach: Point) { (WebElement.standing(self), WebElement.reach(self)) }
}

extension WebScrollView: WebPageScroller {}
extension WebItemsView: WebPageScroller {}
