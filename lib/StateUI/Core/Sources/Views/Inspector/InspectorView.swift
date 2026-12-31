// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An inspector itself: what it can do, its scene's renders and the one
/// selected, or what the library complained of.
struct InspectorView: View {
    /// The scene it looks at, by its number.
    let scene: String

    /// Where it shows.
    let place: DebugInspector.Place

    /// Whether there is room for the renders and the selected one side by side.
    let wide: Bool

    var body: some View {
        let model = InspectorModel.shared

        // Reading the revision rebuilds this view when a pass lands.
        _ = model.revision

        // Shown means recording, however it came to be shown - the ⓘ, or a
        // scene opening its inspector's window by itself.
        model.record()

        let element = ElementID.scene(scene)
        let index = OpenScenes.shared.index(of: scene)
        let all = Array(InspectorModel.shared.shownPasses.reversed())
        let passes = InspectorView.history(of: element, in: all)
        let selected = model.selected.flatMap { number in passes.first { $0.number == number } }

        // Each part in a cell of its own, which is what a part answered as a
        // plain view is placed by.
        return Grid {
            Grid { head(model) }
                .gridRow(0)

            Text(summary(passes, all: all.count, at: index))
                .font(.size(11))
                .textColor(Look.subtle)
                .lineBreak(.tailTruncation)
                .gridRow(1)

            if model.showingComplaints {
                Grid { complaints() }
                    .gridRow(2)
            } else if wide {
                Grid {
                    Grid { list(passes, scene: element, at: index) }
                        .gridColumn(0)

                    Grid { detail(selected, scene: element, at: index) }
                        .gridColumn(1)
                }
                .columns(.proportional(1), .proportional(1.5))
                .columnSpacing(10)
                .gridRow(2)
            } else if let selected {
                Grid { detail(selected, scene: element, at: index) }
                    .gridRow(2)
            } else {
                Grid { list(passes, scene: element, at: index) }
                    .gridRow(2)
            }
        }
        .rows(.automatic, .automatic, .fill)
        .rowSpacing(6)
        .padding(horizontal: 10, vertical: 8)
    }

    /// A scene's history: the renders that reached it, in the order given.
    ///
    /// - Parameters:
    ///   - scene: the scene's element.
    ///   - passes: the renders.
    static func history(of scene: ElementID, in passes: [InspectedPass]) -> [InspectedPass] {
        passes.filter { pass in pass.entries.contains { $0.scene == scene } }
    }

    /// What an inspector says while no render has reached its scene.
    ///
    /// - Parameter all: how many renders there are, in every scene.
    static func waiting(_ all: Int) -> String {
        if !Inspection.recording {
            return "Paused - nothing is being recorded."
        }

        return all == 0
            ? "Waiting for a render. Use the application; every render lands here."
            : "Nothing has reached this scene yet - \(all) renders elsewhere."
    }

    /// What it can do - hold the record, forget it, list what the library
    /// complained of, move, go.
    ///
    /// A horizontally scrolling action row that remains reachable in a narrow
    /// inspector.
    @ViewBuilder
    private func head(_ model: InspectorModel) -> some View {
        let openScene = OpenScenes.shared.openScene(id: scene)
        let windowed = openScene.map(Inspector.windowed) ?? false
        let close: () -> Void = {
            if let openScene {
                Inspector.hide(in: openScene)
            }
        }

        let actions = ScrollView {
            HStack {
                Text("Inspector")
                    .font(.size(15).weight(.bold))
                    .textColor(Look.ink)
                    .margin(start: 0, top: 0, end: 10, bottom: 4)

                Look.action(model.paused ? "Record" : "Pause") { model.pause() }
                Look.action("Clear") { model.clear() }
                Look.action(model.showingComplaints ? "Renders" : "Complaints · \(SaidOnce.shared.everySaid.count)") {
                    model.showingComplaints.toggle()
                }

                if place == .window {
                    Look.action("Dock in the window") {
                        if let openScene {
                            Inspector.show(in: openScene, Inspector.offersSide ? .side : .bottom)
                        }
                    }
                } else {
                    if Inspector.offersSide {
                        Look.action(place == .side ? "Dock at the bottom" : "Dock at the side") {
                            if let openScene {
                                Inspector.show(in: openScene, place == .side ? .bottom : .side)
                            }
                        }
                    }

                    if windowed {
                        Look.action("Open in a window") {
                            if let openScene {
                                Inspector.show(in: openScene, .window)
                            }
                        }
                    }
                }

                if place != .bottom {
                    Look.action("Close", close)
                }
            }
            .spacing(6)
        }
        .orientations(.horizontal)
        .scrollIndicator(horizontal: .never)

        // ALONG THE BOTTOM THE LAST TWO ARE PICTURES AT THE END OF THE ROW -
        // the same two the folded line ends with, this one folding it where
        // that one opens it out.
        if place == .bottom {
            Grid {
                actions.gridColumn(0)

                HStack {
                    Look.icon(Look.folding, "Collapse") { model.fold(scene) }
                    Look.icon(Look.closing, "Close", close)
                }
                .alignment(vertical: .top)
                .gridColumn(1)
            }
            .columns(.fill, .automatic)
        } else {
            actions
        }
    }

    /// One line about the scene's renders.
    private func summary(_ passes: [InspectedPass], all: Int, at index: Int?) -> String {
        guard let last = passes.first else { return InspectorView.waiting(all) }

        let paused = Inspection.recording ? "" : "paused · "
        let renders = passes.count == 1 ? "1 render" : "\(passes.count) renders"
        let others = all > passes.count ? " (\(all) in all)" : ""
        let swift = Look.micros(last.describe)
        let host = last.applied.map { Look.micros($0.apply) } ?? "…"

        return "\(paused)\(renders) here\(others) · the last: Swift \(swift) + host \(host)"
    }

    /// The scene's renders, newest first.
    private func list(_ passes: [InspectedPass], scene: ElementID, at index: Int?) -> some View {
        let model = InspectorModel.shared

        return ScrollView {
            VStack {
                ForEach(passes, identify: { LibraryIdentity($0.number) }) { pass in
                    Row(
                        pass: pass,
                        scene: scene,
                        index: index,
                        selected: model.selected == pass.number)
                    .onTapped { model.selected = pass.number }
                }
            }
        }
    }

    /// What the library complained of, newest first: a value it could not use, a write it refused.
    private func complaints() -> some View {
        let said = SaidOnce.shared.everySaid

        return ScrollView {
            VStack {
                if said.isEmpty {
                    Look.line("Nothing said: everything the application handed the library was something it could use.")
                }

                ForEach(Array(said.enumerated().reversed()), identify: { LibraryIdentity($0.offset) }) { item in
                    Text(item.element)
                        .font(.size(12))
                        .textColor(Look.ink)
                        .padding(horizontal: 8, vertical: 4)
                }
            }
            .spacing(2)
        }
    }

    /// The render selected: its numbers, then its tree in this scene.
    @ViewBuilder
    private func detail(_ selected: InspectedPass?, scene: ElementID, at index: Int?) -> some View {
        if let pass = selected {
            let entries = pass.entries.filter { $0.scene == scene }
            let whole = entries.first { $0.depth == 0 }

            Grid {
                VStack {
                    HStack {
                        if !wide {
                            Look.action("‹ Renders") { InspectorModel.shared.selected = nil }
                        }

                        Text("Render #\(pass.number) · \(Look.road(pass.road))")
                            .font(.size(13).weight(.bold))
                            .textColor(Look.ink)
                            .alignment(vertical: .center)
                    }
                    .spacing(8)

                    Look.line(pass.causes.isEmpty
                        ? "caused by nothing named"
                        : "for " + pass.causes.joined(separator: ", "))
                    Look.line("at \(Look.seconds(pass.at)) · generation \(pass.generation)")
                    Look.line(
                        "Swift  describe \(Look.micros(pass.describe))"
                            + (pass.own > 0 ? " · the inspector's own \(Look.micros(pass.own)), left out" : ""))
                    Look.line(host(pass.applied))
                    Look.line(
                        "this scene  Swift \(whole.map { Look.micros($0.micros) } ?? "nothing built")"
                            + (Look.scene(pass.applied, at: index).map { " · host \(Look.micros($0))" } ?? ""))

                    if pass.truncated {
                        Look.line("only the first \(Inspection.most) views are listed")
                    }
                }
                .spacing(2)
                .gridRow(0)

                ScrollView {
                    VStack {
                        ForEach(Array(entries.enumerated()), identify: { LibraryIdentity($0.offset) }) { item in
                            Branch(entry: item.element)
                        }
                    }
                }
                .gridRow(1)
            }
            .rows(.automatic, .fill)
            .rowSpacing(8)
        } else {
            Text("Select a render to see what it built.")
                .font(.size(12))
                .textColor(Look.subtle)
                .alignment(vertical: .top)
        }
    }

    /// The host's half, in one line.
    private func host(_ applied: InspectedApply?) -> String {
        guard let applied else { return "Host  not reported yet" }

        return "Host  apply \(Look.micros(applied.apply)) · \(applied.nodes) nodes · \(applied.made) made · \(applied.kept) kept"
    }
}

/// One composed view of the selected render's tree.
private struct Branch: View {
    let entry: InspectedEntry

    var body: some View {
        let (mark, said, color): (String, String, Color) = {
            switch entry.outcome {
            case let .built(reason):
                return ("●", "\(reason) · \(Look.micros(entry.micros)) (\(Look.micros(entry.own)) own)",
                    Look.built)
            case .carried:
                return ("○", "carried", Look.carried)
            case .walked:
                return ("·", "walked · \(Look.micros(entry.micros))", Look.subtle)
            }
        }()

        return Text("\(mark) \(entry.view) — \(said)")
            .font(.size(12))
            .textColor(color)
            .lineBreak(.tailTruncation)
            .padding(horizontal: Double(entry.depth) * 12 + 6, vertical: 2)
            .alignment(horizontal: .start)
    }
}
