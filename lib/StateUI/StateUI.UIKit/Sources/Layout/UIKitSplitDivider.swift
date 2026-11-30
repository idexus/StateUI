// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
final class UIKitSplitDivider: UIKitZStackView {
    weak var element: MountedElement?
    weak var runtime: HostRuntime?
    private let rule = CALayer()
    private var geometry: SplitDividerInfo?

    override init() {
        super.init()
        layer.addSublayer(rule)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func refresh() {
        geometry = element?.splitDividerInfo
        isHidden = geometry == nil
        isAccessibilityElement = geometry?.isAdjustable == true
        accessibilityTraits = .adjustable
        if let geometry { accessibilityValue = geometry.value.formatted(.number.precision(.fractionLength(0))) }
        rule.backgroundColor = UIColor.separator.resolvedColor(with: traitCollection).cgColor
        rule.isHidden = element?.arrangedChildren.isEmpty != true
        setNeedsLayout()
    }

    override var canBecomeFirstResponder: Bool { geometry?.isAdjustable == true }
    override var canBecomeFocused: Bool { canBecomeFirstResponder }

    override func arrange(in bounds: Rect) {
        super.arrange(in: bounds)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        rule.frame = geometry?.line(thickness: 1 / max(1, traitCollection.displayScale)).splitCG ?? .zero
        CATransaction.commit()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard canBecomeFirstResponder, super.hitTest(point, with: event) != nil else { return nil }
        return self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        becomeFirstResponder()
        super.touchesBegan(touches, with: event)
    }

    override func accessibilityIncrement() { adjust(8) }
    override func accessibilityDecrement() { adjust(-8) }

    private func adjust(_ delta: Double) {
        guard let geometry, let runtime else { return }
        element?.setSplitDividerValue(geometry.value + delta, in: runtime)
    }
}
#endif
