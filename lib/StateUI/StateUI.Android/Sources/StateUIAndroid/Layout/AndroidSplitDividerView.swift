// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

@MainActor
final class AndroidSplitDividerView: AndroidLayoutView {
    weak var owner: MountedElement?
    weak var runtime: HostRuntime?
    private let line = AndroidSeparatorView()
    private var info: SplitDividerInfo?

    override init() {
        super.init(making: { number in
            Java.new(JavaAPI.splitDivider, JavaAPI.newSplitDivider, .object(AndroidRuntime.context), .long(number))
        })
        setShown(false)
        holdChildren()
    }

    override func heldViews() -> [AndroidView] {
        items.isEmpty ? [line] : super.heldViews()
    }

    func update() {
        let current = owner?.splitDividerInfo
        guard current != info else { return }
        info = current
        Java.call(reference, JavaAPI.setDividerRange, .bool(current != nil), .bool(current?.orientation == .vertical),
                  .bool(current?.isAdjustable == true), jvalue(d: current?.minimum ?? 0), jvalue(d: current?.maximum ?? 0),
                  jvalue(d: current?.value ?? 0))
    }

    func adjust(to value: Double) -> Bool {
        guard info?.isAdjustable == true, let owner, let runtime else { return false }
        owner.setSplitDividerValue(value, in: runtime)
        return true
    }

    override func arrange(in bounds: Rect) {
        guard let info else { return }
        if items.isEmpty {
            line.layout(info.line(thickness: 1))
            return
        }
        let frames = ZStackArithmetic.places(of: items, in: info.decoration, padding: Insets(0), direction: direction)
        for (item, frame) in zip(items, frames) {
            if let frame { item.view.layout(frame) }
        }
    }
}
