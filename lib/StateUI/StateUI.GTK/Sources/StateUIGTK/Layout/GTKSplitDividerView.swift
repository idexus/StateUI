// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

@MainActor
final class GTKSplitDividerView: GTKLayoutView {
    weak var owner: MountedElement?
    weak var runtime: HostRuntime?
    private let line = GTKSeparatorView()
    private var info: SplitDividerInfo?

    override init() {
        super.init(type: GTKSplitDividerType.type)
        applyDividerAccessibility(nil)
        holdChildren()
    }

    override func heldViews() -> [GTKView] {
        items.isEmpty ? [line] : super.heldViews()
    }

    func update() {
        let current = owner?.splitDividerInfo
        guard current != info else { return }
        info = current
        applyDividerAccessibility(current)
    }

    func adjust(to value: Double) -> Bool {
        guard info?.isAdjustable == true, let owner, let runtime else { return false }
        owner.setSplitDividerValue(value, in: runtime)
        return true
    }

    private func applyDividerAccessibility(_ info: SplitDividerInfo?) {
        gtk_widget_set_visible(widget, info == nil ? 0 : 1)
        gtk_widget_set_focusable(widget, info?.isAdjustable == true ? 1 : 0)
        guard let info else { return }
        gtk_widget_set_cursor_from_name(widget, info.isAdjustable ? (info.orientation == .vertical ? "col-resize" : "row-resize") : nil)
        for (property, scalar) in [(GTK_ACCESSIBLE_PROPERTY_VALUE_MIN, info.minimum),
                                   (GTK_ACCESSIBLE_PROPERTY_VALUE_MAX, info.maximum),
                                   (GTK_ACCESSIBLE_PROPERTY_VALUE_NOW, info.value)] {
            var value = GValue()
            g_value_init(&value, g_type_from_name("gdouble"))
            g_value_set_double(&value, scalar)
            var properties = [property]
            gtk_accessible_update_property_value(widget.opaque, 1, &properties, &value)
            g_value_unset(&value)
        }
        var orientation = GValue()
        g_value_init(&orientation, g_type_from_name("gint"))
        g_value_set_int(&orientation, Int32((info.orientation == .vertical ? GTK_ORIENTATION_VERTICAL : GTK_ORIENTATION_HORIZONTAL).rawValue))
        var properties = [GTK_ACCESSIBLE_PROPERTY_ORIENTATION]
        gtk_accessible_update_property_value(widget.opaque, 1, &properties, &orientation)
        g_value_unset(&orientation)
    }

    override func arrange(in bounds: Rect) {
        guard let info else { return }
        if items.isEmpty {
            line.orient(in: info.orientation == .vertical ? .horizontal : .vertical)
            line.layout(info.line(thickness: 1))
            return
        }
        let frames = ZStackArithmetic.places(of: items, in: info.decoration, padding: Insets(0), direction: direction)
        for (item, frame) in zip(items, frames) {
            if let frame { item.view.layout(frame) }
        }
    }
}
