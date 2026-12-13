// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK

/// What GTK's measure of one widget along one axis answers, in whole logical pixels: its least and natural sizes,
/// and the baseline of each, -1 for none.
struct GTKMeasured {
    var least: Int32 = 0
    var natural: Int32 = 0
    var leastBaseline: Int32 = -1
    var naturalBaseline: Int32 = -1

    /// Measures `widget` along one axis - across, or down for the width `forSize`.
    static func of(_ widget: GTKWidget, across: Bool, forSize: Int32) -> GTKMeasured {
        var measured = GTKMeasured()
        gtk_widget_measure(
            widget, across ? GTK_ORIENTATION_HORIZONTAL : GTK_ORIENTATION_VERTICAL, forSize,
            &measured.least, &measured.natural, &measured.leastBaseline, &measured.naturalBaseline)
        return measured
    }
}
