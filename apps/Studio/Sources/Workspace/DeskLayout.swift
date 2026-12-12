import StateUI

enum DeskRegion: String, CaseIterable {
    case left, editors, bottom, right
    func accepts(_ item: DeskItem) -> Bool { (self == .editors) == item.isDocument }
}

struct OpeningID: Hashable { let number: Int }

enum DeskVariant: String, CaseIterable { case landscape, portrait }
enum DeskAxis: String { case row, column
    var orientation: Orientation { self == .row ? .horizontal : .vertical }
}
enum DeskEdge: String { case start, end, top, bottom
    var axis: DeskAxis { self == .start || self == .end ? .row : .column }
    var comesFirst: Bool { self == .start || self == .top }
}
enum DeskSource: Hashable { case opening(OpeningID), panel(Int) }
enum DeskTarget: Equatable {
    case panel(Int, before: OpeningID? = nil)
    case edge(Int, DeskEdge)
    case between(parent: Int, first: Int, second: Int)
}

struct DeskNode: Equatable {
    enum Content: Equatable {
        case group([OpeningID], selected: OpeningID?)
        case split(DeskAxis, [Int])
    }
    let id: Int
    var region: DeskRegion?
    var content: Content
    var sizes = SplitViewLayout()
    var slot = DeskSlot()

    var tabs: [OpeningID] {
        if case .group(let tabs, _) = content { return tabs }
        return []
    }
    var selected: OpeningID? {
        if case .group(_, let selected) = content { return selected }
        return nil
    }
    var children: [Int] {
        if case .split(_, let children) = content { return children }
        return []
    }
    var isGroup: Bool {
        if case .group = content { return true }
        return false
    }
}

struct DeskArrangement: Equatable {
    var root: Int
    var nodes: [Int: DeskNode]
    var active: Int
    var maximized: [Int: Int] = [:]
    var groups: [DeskNode] { descend(root).compactMap { nodes[$0] }.filter(\.isGroup) }
    func descend(_ id: Int) -> [Int] { [id] + (nodes[id]?.children ?? []).flatMap(descend) }
    func parent(of id: Int) -> DeskNode? { nodes.values.first { $0.children.contains(id) } }
    func group(of id: OpeningID) -> DeskNode? { groups.first { $0.tabs.contains(id) } }

    mutating func set(_ tabs: [OpeningID], selected: OpeningID?, in group: Int) {
        nodes[group]?.content = .group(tabs, selected: selected.flatMap { tabs.contains($0) ? $0 : nil } ?? tabs.first)
    }

    mutating func remove(_ tab: OpeningID) {
        guard let group = group(of: tab), let offset = group.tabs.firstIndex(of: tab) else { return }
        var tabs = group.tabs
        tabs.remove(at: offset)
        let next = group.selected == tab && !tabs.isEmpty ? tabs[min(offset, tabs.count - 1)] : group.selected
        set(tabs, selected: next, in: group.id)
    }
}

/// A window owns the openings, both arrangements and the ID allocator.
struct DeskLayout: Equatable {
    var openings: [OpeningID: DeskItem]
    var arrangements: [DeskVariant: DeskArrangement]
    var variant: DeskVariant = .landscape
    var lastOpening: Int
    var lastNode: Int
    var seedKeys: [OpeningID: String] = [:]
    var closedSeeds: Set<String> = []
    var generation = UInt64.random(in: 1...UInt64.max)
    var current: DeskArrangement {
        get { arrangements[variant]! }
        set { arrangements[variant] = newValue }
    }
    var openingIDs: [OpeningID] { openings.keys.sorted { $0.number < $1.number } }

    static func initial() -> Self {
        let items: [DeskItem] = [.source(.readme), .source(.todo), .tool(.files), .tool(.search),
                                 .tool(.calendar), .tool(.clock), .tool(.tasks), .tool(.alerts)]
        let openings = Dictionary(uniqueKeysWithValues: items.enumerated().map { (OpeningID(number: $0.offset + 1), $0.element) })
        func group(_ id: Int, _ region: DeskRegion, _ numbers: [Int], selected: Int? = nil) -> DeskNode {
            let tabs = numbers.map(OpeningID.init)
            let slot: DeskSlot = switch region {
            case .left, .right: DeskSlot(length: .automatic, minimum: 128, maximum: 260)
            case .bottom: DeskSlot(length: .automatic, minimum: 96, maximum: 240)
            case .editors: DeskSlot()
            }
            return DeskNode(id: id, region: region, content: .group(tabs, selected: selected.map(OpeningID.init) ?? tabs.first), slot: slot)
        }
        let wide = [group(1, .left, [3, 4]), group(2, .editors, [1, 2]), group(3, .bottom, [7, 8]),
                    group(4, .right, [5, 6]), DeskNode(id: 5, content: .split(.column, [2, 3])),
                    DeskNode(id: 6, content: .split(.row, [1, 5, 4]))]
        let tall = [group(7, .editors, [1, 2]), group(8, .bottom, [3, 7, 8], selected: 7),
                    DeskNode(id: 9, content: .split(.column, [7, 8]))]
        func tree(_ nodes: [DeskNode], root: Int, active: Int) -> DeskArrangement {
            DeskArrangement(root: root, nodes: Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) }), active: active)
        }
        return Self(openings: openings, arrangements: [.landscape: tree(wide, root: 6, active: 2),
                    .portrait: tree(tall, root: 9, active: 7)], lastOpening: items.count, lastNode: 9,
                    seedKeys: openings.mapValues(\.token))
    }

    mutating func select(_ tab: OpeningID) {
        guard let group = current.group(of: tab) else { return }
        current.set(group.tabs, selected: tab, in: group.id)
        activate(group.id)
    }

    mutating func activate(_ id: Int) {
        guard current.nodes[id]?.isGroup == true else { return }
        current.active = id
        current.maximized = current.maximized.filter { scope, shown in
            !current.descend(scope).contains(id) || shown == id
        }
    }

    mutating func maximize(_ group: Int) {
        guard let node = current.nodes[group], node.isGroup, node.selected != nil else { return }
        var scope = current.root
        if node.region == .bottom {
            scope = group
            while let parent = current.parent(of: scope), parent.region == .bottom { scope = parent.id }
        }
        if current.maximized[scope] == group { current.maximized[scope] = nil }
        else { activate(group); current.maximized[scope] = group }
    }

    mutating func restoreMaximized() {
        let group = current.active
        guard let scope = current.maximized.first(where: { $0.value == group })?.key ?? current.maximized.keys.sorted().last else { return }
        current.maximized[scope] = nil
    }

    mutating func show(_ next: DeskVariant) {
        guard next != variant else { return }
        let was = current
        variant = next
        current.maximized = [:]
        for (scope, shown) in was.maximized.sorted(by: { $0.key < $1.key }) {
            guard let tab = was.nodes[shown]?.selected, let destination = current.group(of: tab) else { continue }
            let wasLocal = was.nodes[scope]?.region == .bottom
            guard wasLocal == (destination.region == .bottom) else { continue }
            select(tab)
            maximize(destination.id)
        }
    }

    mutating func resetSizes() {
        for key in DeskVariant.allCases {
            for id in arrangements[key]?.nodes.keys.sorted() ?? [] { arrangements[key]?.nodes[id]?.sizes = SplitViewLayout() }
        }
    }

    subscript(sizesFor id: Int, in variant: DeskVariant, children expected: [Int]) -> SplitViewLayout {
        get { arrangements[variant]?.nodes[id]?.sizes ?? SplitViewLayout() }
        set {
            guard arrangements[variant]?.nodes[id]?.children == expected, !expected.isEmpty else { return }
            arrangements[variant]?.nodes[id]?.sizes = newValue
        }
    }
}
