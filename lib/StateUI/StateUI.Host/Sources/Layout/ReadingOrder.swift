// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The order a page is read in - by the keyboard going from view to view, and by assistive technology - where it is
/// not the order written: an inset stands where the eye meets it, drawn over its content all the same.
/// Design: docs/design/host/layout.md#the-order-an-inset-is-read-in
extension MountedElement {
    /// Whether this inset is read before what it stands along: one at the top or at the start; false for one at the
    /// bottom or the end, and for any other view.
    public var isReadBeforeItsContent: Bool {
        guard type == .safeAreaInset else { return false }
        let edge = value(SafeAreaInsetContract.edge.token).flatMap(SafeAreaEdge.init(memberValue:))
        return edge == .top || edge == .start
    }

    /// `children`, held by this view, in the order they are read: an inset's layer before its content where the
    /// inset is, an arrangement's insets around its pages from the outermost in and out again, all else as held.
    public func inReadingOrder(_ children: [MountedElement]) -> [MountedElement] {
        if type == .safeAreaInset, let layer = insetLayer, isReadBeforeItsContent {
            return children.filter { $0 === layer } + children.filter { $0 !== layer }
        }
        guard isArrangement else { return children }
        // The last written is the outermost.
        let insets = children.filter { $0.type == .safeAreaInset }
        return insets.reversed().filter(\.isReadBeforeItsContent) + children.filter { $0.type != .safeAreaInset }
            + insets.filter { !$0.isReadBeforeItsContent }
    }
}
