// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The inspector's record: what each render cost and what it built, kept only while
// an inspector records.
// Design: docs/design/core/diagnostics.md#the-inspector

/// One render, as the inspector shows it.
struct InspectedPass {
    /// Which of the three roads a render took.
    enum Road: Equatable {
        /// Only the views that read what changed were built - the clean walk.
        case walk

        /// The scenes were built again and reconciled against the last tree.
        case build

        /// Everything was described, for a host that lost track of the tree.
        case complete
    }

    /// Counts from 1 over the passes kept, so a pass the inspector caused leaves no
    /// gap.
    var number = 0

    /// The generation the message carried - what the host's report names.
    var generation: Int32 = 0

    /// When it happened, in milliseconds since recording began.
    let at: Double

    /// Which road it took.
    let road: Road

    /// What was written since the render before, in the author's own names.
    let causes: [String]

    /// Every composed view it reached, in walk order.
    var entries: [InspectedEntry] = []

    /// Whether entries past `Inspection.most` were left out.
    var truncated = false

    /// Microseconds the differ took, the inspector's own views left out.
    var describe: Double = 0

    /// Microseconds the inspector's own views took inside the differ.
    var own: Double = 0

    /// The host's half, once it has reported.
    var applied: InspectedApply?
}

/// One composed view a render reached.
struct InspectedEntry {
    /// What the render did with it.
    enum Outcome: Equatable {
        /// Built, and the reason it could not be carried.
        case built(String)

        /// Carried whole: not built, not compared, not sent.
        case carried

        /// Neither - walked past on the way to a view below it that was built.
        case walked
    }

    /// How many entries stand above it.
    let depth: Int

    /// The view's type, without its module.
    let view: String

    /// The scene it is in - the element of the depth-0 entry above it, which an
    /// inspector files it under.
    let scene: ElementID?

    /// What the render did with it.
    let outcome: Outcome

    /// Microseconds its element took, the entries under it included.
    var micros: Double = 0

    /// Microseconds that were its own, the entries under it left out.
    var own: Double = 0
}

/// What the host reported about applying one message.
struct InspectedApply {
    /// Microseconds applying it to the controls.
    var apply: Double

    /// Nodes the apply walked.
    var nodes: Int

    /// Controls that had to be built.
    var made: Int

    /// Controls found already standing where the message describes them.
    var kept: Int

    /// Microseconds each scene's apply took, in the order the application
    /// lists them.
    var scenes: [Double] = []
}

/// The record an inspector reads, and the hooks the renderer and the differ write
/// it through - touched only by the thread that renders.
@MainActor
enum Inspection {
    /// Whether anything is being recorded.
    static var recording = false

    /// The passes kept, oldest first.
    private(set) static var passes: [InspectedPass] = []

    /// How many passes are kept.
    static let kept = 400

    /// How many entries one pass keeps - a complete description of a large
    /// application reaches every composed view it has.
    static let most = 5000

    /// The types of the inspector's own views, module-qualified: muted.
    static var ownViews: Set<String> = []

    /// The storages of the inspector's own state: a pass caused by these alone
    /// is the inspector drawing itself, and is not kept.
    static var ownStates: Set<ObjectIdentifier> = []

    /// Told whenever a pass lands or the host reports on one.
    static var landed: (() -> Void)?

    /// Whether the host takes every pass as text too (`STATEUI_INSPECT=1`); set by its
    /// first `takeLog()`, after which recording stays on.
    static var logging = false

    /// The passes written out as text and not yet taken.
    private static var log = ""

    /// One composed view the differ is inside.
    private struct Frame {
        let view: String
        let outcome: InspectedEntry.Outcome
        let element: ElementID?
        let began: ContinuousClock.Instant
        let mutedBefore: Double
        let muted: Bool
        var entry: Int?
        var children: Double = 0
    }

    private static var stack: [Frame] = []
    private static var pass: InspectedPass?
    private static var mutedMicros = 0.0
    private static var muting = 0
    private static var scene: ElementID?
    private static var origin = ContinuousClock.now
    private static var numbered = 0
    private static var waiting: (generation: Int32, scenes: [Double])?

    /// Starts recording afresh.
    static func start() {
        passes.removeAll()
        origin = .now
        numbered = 0
        recording = true
    }

    /// Stops recording, keeping what was recorded - unless the host takes the passes
    /// as text.
    static func stop() {
        guard !logging else { return }

        recording = false
        pass = nil
        stack.removeAll()
    }

    /// Forgets every pass.
    static func clear() {
        passes.removeAll()
        landed?()
    }

    // MARK: - The renderer's hooks

    /// Opens the pass one render makes.
    static func begin(road: InspectedPass.Road, causes: [String]) {
        pass = InspectedPass(
            at: micros(since: origin) / 1000,
            road: road,
            causes: causes)
        stack.removeAll()
        mutedMicros = 0
        muting = 0
        scene = nil
    }

    /// Closes the pass, and keeps it unless the inspector's own state alone caused it;
    /// `describe` includes the inspector's own views, taken out here.
    static func end(generation: Int32, describe: Double, keep: Bool) {
        guard var done = pass else { return }

        pass = nil
        stack.removeAll()

        // A pass that built nothing but the inspector is its own too.
        guard keep, !(done.entries.isEmpty && done.own > 0) else { return }

        numbered += 1
        done.number = numbered
        done.generation = generation
        done.describe = max(0, describe - done.own)

        passes.append(done)

        if passes.count > kept {
            passes.removeFirst(passes.count - kept)
        }

        landed?()
    }

    // MARK: - The differ's hooks

    /// Enters one composed view, answering whether the caller must `leave()`. A view
    /// walked past is written down only once something under it is; anything under
    /// an inspector view is muted.
    static func enter(
        _ type: String,
        _ outcome: InspectedEntry.Outcome,
        element: ElementID? = nil
    ) -> Bool {
        guard pass != nil else { return false }

        let muted = muting > 0 || ownViews.contains(type)

        if muted {
            muting += 1
        }

        var frame = Frame(
            view: short(type),
            outcome: outcome,
            element: element,
            began: .now,
            mutedBefore: mutedMicros,
            muted: muted)

        if !muted, outcome != .walked {
            materialize()
            frame.entry = append(frame.view, outcome, element: element)
        }

        stack.append(frame)

        return true
    }

    /// Leaves the view `enter` last opened a frame for.
    static func leave() {
        guard pass != nil, let frame = stack.popLast() else { return }

        let elapsed = micros(since: frame.began)

        if frame.muted {
            muting -= 1

            if muting == 0 {
                mutedMicros += elapsed
                pass?.own += elapsed
            }

            return
        }

        guard let entry = frame.entry else { return }

        let inclusive = max(0, elapsed - (mutedMicros - frame.mutedBefore))

        pass?.entries[entry].micros = inclusive
        pass?.entries[entry].own = max(0, inclusive - frame.children)

        if let parent = stack.indices.last {
            stack[parent].children += inclusive
        }
    }

    /// Writes an entry for every frame still waiting for one, outermost first,
    /// so the view about to be written down has its path above it.
    private static func materialize() {
        for index in stack.indices where stack[index].entry == nil && !stack[index].muted {
            stack[index].entry = append(
                stack[index].view, stack[index].outcome, element: stack[index].element)
        }
    }

    /// Appends one entry at the depth the stack stands at.
    private static func append(
        _ view: String,
        _ outcome: InspectedEntry.Outcome,
        element: ElementID?
    ) -> Int? {
        guard let count = pass?.entries.count else { return nil }

        guard count < most else {
            pass?.truncated = true
            return nil
        }

        let depth = stack.filter { $0.entry != nil }.count

        if depth == 0 {
            scene = element
        }

        pass?.entries.append(
            InspectedEntry(depth: depth, view: view, scene: scene, outcome: outcome))

        return count
    }

    // MARK: - The host's report

    /// One scene's apply, reported before the message's own.
    static func applied(generation: Int32, scene index: Int, micros: Double) {
        var scenes = waiting?.generation == generation ? waiting!.scenes : []

        while scenes.count <= index {
            scenes.append(0)
        }

        scenes[index] = micros
        waiting = (generation, scenes)
    }

    /// The host's half of one message.
    static func applied(generation: Int32, _ applied: InspectedApply) {
        var applied = applied

        if waiting?.generation == generation {
            applied.scenes = waiting!.scenes
        }

        waiting = nil

        guard let index = passes.lastIndex(where: { $0.generation == generation }) else {
            return
        }

        passes[index].applied = applied

        if logging {
            log += text(of: passes[index])
        }

        landed?()
    }

    // MARK: - As text

    /// Every pass the host reported on since the last call, as text; the first call
    /// starts recording for good.
    static func takeLog() -> String {
        if !logging {
            logging = true

            if !recording {
                start()
            }
        }

        defer { log = "" }

        return log
    }

    /// One pass as text, the way an inspector shows it.
    static func text(of pass: InspectedPass) -> String {
        let built = pass.entries.filter {
            if case .built = $0.outcome { return true } else { return false }
        }.count
        let carried = pass.entries.filter { $0.outcome == .carried }.count

        var head = "StateUI inspect #\(pass.number) \(pass.road) at \(Int(pass.at)) ms"

        if !pass.causes.isEmpty {
            head += " for " + pass.causes.joined(separator: ", ")
        }

        head += " · Swift \(whole(pass.describe))"

        if let host = pass.applied {
            head += " · host \(whole(host.apply)), \(host.nodes) nodes, \(host.made) made, \(host.kept) kept"
        }

        var lines = [head + " · \(built) built · \(carried) carried"]

        for entry in pass.entries {
            let indent = String(repeating: "  ", count: entry.depth + 1)

            switch entry.outcome {
            case let .built(reason):
                lines.append("\(indent)● \(entry.view) — \(reason) · "
                    + "\(whole(entry.micros)) (\(whole(entry.own)) own)")
            case .carried:
                lines.append("\(indent)○ \(entry.view) — carried")
            case .walked:
                lines.append("\(indent)· \(entry.view) — walked · \(whole(entry.micros))")
            }
        }

        if pass.truncated {
            lines.append("  … and more than \(most) views, left out")
        }

        return lines.joined(separator: "\n") + "\n"
    }

    /// Microseconds, whole.
    private static func whole(_ micros: Double) -> String {
        "\(Int(micros.rounded())) µs"
    }

    // MARK: - Arithmetic

    /// Microseconds since an instant.
    static func micros(since start: ContinuousClock.Instant) -> Double {
        let (seconds, attoseconds) = start.duration(to: .now).components

        return Double(seconds) * 1_000_000 + Double(attoseconds) / 1_000_000_000_000
    }

    /// A type as an author calls it: no module, no generic arguments, and none
    /// of the context a private type's name carries.
    static func short(_ type: String) -> String {
        // A placeholder the library puts around a view - a page, a window - keeps its kind: Page(HomePage).
        if let open = type.firstIndex(of: "("), open != type.startIndex, type.hasSuffix(")") {
            let inner = type[type.index(after: open)..<type.index(before: type.endIndex)]
            return "\(short(String(type[..<open])))(\(short(String(inner))))"
        }

        // Every generic argument left out, nested ones included, so a type nested in a generic one keeps its name.
        var bare = ""
        var depth = 0
        for character in type {
            switch character {
            case "<": depth += 1
            case ">": depth -= 1
            default: if depth == 0 { bare.append(character) }
            }
        }

        return bare.split(separator: ".").last.map(String.init) ?? bare
    }
}
