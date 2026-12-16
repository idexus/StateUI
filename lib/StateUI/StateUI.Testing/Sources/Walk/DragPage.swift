// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct DragPage: View {
    @State private var area = LocalDrag<Int>()
    @State private var delivered = ""

    var body: some View {
        VStack {
            ZStack {
                Rectangle().width(40).height(40)
                    .area(.absolute(Rect(x: 10, y: 10, width: 40, height: 40)))
                    .accessibilityIdentifier("drag.source")
                    .dragValue(17, in: area)
            }
            .width(160).height(90)
            .onLocalDropUpdated(in: area) { drop in
                if drop.phase == .ended { delivered += "\(drop.value) once" }
            }
            Text(delivered).accessibilityIdentifier("drag.result")
        }
    }
}
