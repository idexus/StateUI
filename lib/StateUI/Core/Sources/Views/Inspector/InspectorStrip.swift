// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An inspector folded to one line: the last render that reached its scene,
/// said the way the list says it, and the button that opens it out again.
struct InspectorStrip: View {
    /// The scene it looks at, by its number.
    let scene: String

    var body: some View {
        let model = InspectorModel.shared

        // Built again as renders land, the way the whole inspector is.
        _ = model.revision

        let element = ElementID.scene(scene)
        let all = InspectorModel.shared.shownPasses
        let last = all.last { pass in pass.entries.contains { $0.scene == element } }

        return Grid {
            Grid {
                if let last {
                    Row(pass: last, scene: element, index: OpenScenes.shared.index(of: scene), selected: false)
                } else {
                    Text(InspectorView.waiting(all.count))
                        .font(.size(12))
                        .textColor(Look.subtle)
                        .lineBreak(.tailTruncation)
                        .margin(horizontal: 8, vertical: 4)
                }
            }
            .alignment(vertical: .center)
            .gridColumn(0)

            HStack {
                Look.icon(Look.expanding, "Expand") { model.expand(scene) }
                Look.icon(Look.closing, "Close") {
                    if let openScene = OpenScenes.shared.openScene(id: scene) {
                        Inspector.hide(in: openScene)
                    }
                }
            }
            .alignment(vertical: .center)
            .gridColumn(1)
        }
        .columns(.fill, .automatic)
        .padding(horizontal: 2, vertical: 4)
    }
}
