// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

@MainActor
final class WinUISplitDividerView: WinUILayoutView {
    weak var owner: MountedElement?
    weak var runtime: HostRuntime?
    private let line = WinUISeparatorView.separator()
    private var info: SplitDividerInfo?

    override var capturesOnPress: Bool { info?.isAdjustable == true }

    override init() {
        super.init()
        setShown(false)
        holdChildren()
    }

    override func heldViews() -> [WinUIView] {
        items.isEmpty ? [line] : super.heldViews()
    }

    func update() {
        let current = owner?.splitDividerInfo
        guard current != info else { return }
        info = current
        stateui_winui_panel_set_divider(handle, current != nil, current?.orientation == .vertical, current?.isAdjustable == true,
                                       current?.minimum ?? 0, current?.maximum ?? 0, current?.value ?? 0)
    }

    func adjust(to value: Double) {
        guard info?.isAdjustable == true, let owner, let runtime else { return }
        owner.setSplitDividerValue(value, in: runtime)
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
