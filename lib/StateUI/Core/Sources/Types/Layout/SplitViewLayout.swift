// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The sizes the user gave a split view's panels along each axis: a value a state keeps - `@State(sceneKey:)` or
/// `@State(persistentKey:)` alike - and the split view it is lent to shows and writes. A panel is named by its
/// `id(_:)` where that is text, a whole number or a case spelled by one, else by its place among the panels; each size
/// keeps the length the panel declared and stands only while the panel still declares it. A layout of nothing leaves
/// every panel at its declared length.
///
///     @State private var split = SplitViewLayout()
///
///     SplitView(.horizontal, layout: $split) {
///         Text("Source").id("source")
///         Text("Preview").id("preview")
///     }
public struct SplitViewLayout: Equatable, Sendable {
    /// Each axis the user sized, horizontal first.
    var axes: [SplitViewAxisSizes] = []

    /// A layout of nothing: every panel at its declared length.
    public init() {}
}

/// The sizes the user gave along one axis: each panel's, in the panels' order, and the share left at the end.
struct SplitViewAxisSizes: Equatable, Sendable {
    let orientation: Orientation
    let panels: [SplitViewPanelSize]
    let slack: Double
}

/// One panel's size: who it is, the length it declared, and the length the user gave it.
struct SplitViewPanelSize: Equatable, Sendable {
    let key: SplitPanelKey
    let declared: GridLength
    let value: GridLength
}

/// Who a panel is across launches: its `id(_:)`'s own text or number, else its place among the panels - never a
/// hash, which a process seeds anew.
/// Design: docs/design/host/layout.md#a-split-views-layout-kept
enum SplitPanelKey: Hashable, Sendable {
    case text(String)
    case number(Int)
    case position(Int)

    /// The key of a panel identified by `identity`, standing `position`th among the panels.
    init(_ identity: AnyHashable?, position: Int) {
        func spelled(_ value: Any) -> SplitPanelKey? {
            if let text = value as? String { return .text(text) }
            if let number = value as? Int { return .number(number) }
            return nil
        }
        guard let base = identity?.base else { self = .position(position); return }
        if let key = spelled(base) { self = key; return }
        let raw = (base as? any RawRepresentable)?.rawValue
        self = raw.flatMap(spelled) ?? .position(position)
    }
}

extension SplitViewLayout: Codable {
    /// Writes each axis's sizes, each panel by its key, and the version they are written in.
    public func encode(to encoder: any Encoder) throws {
        try Coded(version: 1, axes: axes.map { axis in
            Coded.Axis(orientation: axis.orientation == .horizontal ? "horizontal" : "vertical", slack: axis.slack,
                       panels: axis.panels.map { panel in
                           var coded = Coded.Panel(
                               declared: .init(panel.declared.archived), size: .init(panel.value.archived))
                           switch panel.key {
                           case .text(let text): coded.text = text
                           case .number(let number): coded.number = number
                           case .position(let position): coded.position = position
                           }
                           return coded
                       })
        }).encode(to: encoder)
    }

    /// The sizes the text holds; one of another version, or a size no split can take, throws.
    public init(from decoder: any Decoder) throws {
        let coded = try Coded(from: decoder)
        guard coded.version == 1 else { throw SplitEditError.invalidArchive }
        axes = try coded.axes.map { axis in
            guard let orientation: Orientation = axis.orientation == "horizontal" ? .horizontal
                    : axis.orientation == "vertical" ? .vertical : nil,
                  axis.slack.isFinite, axis.slack >= 0 else { throw SplitEditError.invalidArchive }
            return SplitViewAxisSizes(orientation: orientation, panels: try axis.panels.map { panel in
                guard let declared = GridLength(archived: panel.declared.kind, panel.declared.value),
                      let value = GridLength(archived: panel.size.kind, panel.size.value),
                      let key: SplitPanelKey = panel.text.map({ .text($0) }) ?? panel.number.map({ .number($0) })
                          ?? panel.position.map({ .position($0) })
                else { throw SplitEditError.invalidArchive }
                return SplitViewPanelSize(key: key, declared: declared, value: value)
            }, slack: axis.slack)
        }
        guard Set(axes.map(\.orientation)).count == axes.count else { throw SplitEditError.invalidArchive }
        axes.sort { $0.orientation.rawValue < $1.orientation.rawValue }
    }

    /// The written form: arrays in the panels' order and the axes', so one layout is always one text.
    private struct Coded: Codable {
        var version: Int
        var axes: [Axis]

        struct Axis: Codable {
            var orientation: String
            var slack: Double
            var panels: [Panel]
        }

        struct Panel: Codable {
            var text: String?
            var number: Int?
            var position: Int?
            var declared: Length
            var size: Length
        }

        struct Length: Codable {
            var kind: String
            var value: Double

            init(_ archived: (kind: String, value: Double)) {
                (kind, value) = archived
            }
        }
    }
}

extension SplitViewLayout: PersistentValue {
    /// Text: the layout's coded form.
    public static var persistentKind: PersistentKind { .string }

    /// The layout's coded form as text.
    public var persistentValue: MemberValue {
        (try? JSONText.write(self)).map { .string($0) } ?? .nothing
    }

    /// The layout the text holds; nil for text that is no layout of this version, which leaves the declared one.
    public init?(persistentValue: MemberValue) {
        guard let text = persistentValue.string, let read = JSONText.read(Self.self, from: text) else { return nil }
        self = read
    }
}
