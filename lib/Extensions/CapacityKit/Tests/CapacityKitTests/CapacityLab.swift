// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CapacityKit
import StateUI

/// A stand-alone client of the package, independent of the packing list and its units.
struct CapacityLab: Application {
    var body: some Scene {
        WindowGroup { LabPage() }
    }
}

struct LabPage: View {
    @State private var reading = Capacity(used: 4950, limit: 5000)

    var body: some View {
        VStack {
            CapacityGauge(reading).accessibilityIdentifier("gauge")
            Canvas(sampling: $reading) { size, sample in
                let fill = min(sample.value.fraction ?? 0, 1)
                Draw.fillRectangle(x: 0, y: 0, width: fill * size.width, height: 8)
            }
            .height(8)
            .accessibilityIdentifier("level")
            Button("Add 750") { reading.used += 750 }.accessibilityIdentifier("add")
            Button("Double limit") { reading.limit *= 2 }.accessibilityIdentifier("double")
            Button("No limit") { reading.limit = 0 }.accessibilityIdentifier("clear")
            Button("Empty") { reading.used = 0 }.accessibilityIdentifier("empty")
        }
        .motionLaw(.eased(.milliseconds(400), curve: .linear), for: $reading)
    }
}
