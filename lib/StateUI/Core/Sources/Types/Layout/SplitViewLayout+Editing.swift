// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitViewLayout {
    /// The adjustment for one panel on this axis. Assign it to a new key to transfer a panel's size or set it
    /// to nil to restore the declared length. Each axis is independent.
    public subscript(panel key: SplitPanelKey, along orientation: Orientation) -> SplitPanelAdjustment? {
        get { axes.first { $0.orientation == orientation }?.panels.first { $0.key == key }?.adjustment }
        set {
            edit(orientation) { axis in
                if let index = axis.panels.firstIndex(where: { $0.key == key }) {
                    if let newValue { axis.panels[index] = SplitViewPanelSize(key: key, adjustment: newValue) }
                    else { axis.panels.remove(at: index) }
                } else if let newValue {
                    axis.panels.append(SplitViewPanelSize(key: key, adjustment: newValue))
                }
            }
        }
    }

    /// The share of the available space left after the last panel along this axis. Set a finite nonnegative
    /// value to apply that share to the split's panels. The next completed resize replaces it.
    public subscript(slackAlong orientation: Orientation) -> Double {
        get { axes.first { $0.orientation == orientation }?.slack ?? 0 }
        set {
            precondition(newValue.isFinite && newValue >= 0, "A split's trailing share must be finite and nonnegative.")
            edit(orientation) { axis in
                axis.slack = newValue
                axis.slackPanels = newValue == 0 ? nil : []
            }
        }
    }

    private mutating func edit(_ orientation: Orientation, _ change: (inout SplitViewAxisSizes) -> Void) {
        let index = axes.firstIndex { $0.orientation == orientation }
        var axis = index.map { axes[$0] } ?? SplitViewAxisSizes(orientation: orientation)
        change(&axis)
        if axis.panels.isEmpty && axis.slack == 0 {
            if let index { axes.remove(at: index) }
        } else if let index {
            axes[index] = axis
        } else {
            axes.append(axis)
            axes.sort { $0.orientation.rawValue < $1.orientation.rawValue }
        }
    }
}
