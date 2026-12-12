import StateUI

/// A portable versioned record shared by the desktop and Web builds. A branch's
/// resize record stays in the public split value's own persistent format.
extension DeskLayout {
    var archive: String {
        var lines = ["Studio 1", "\(lastOpening) \(lastNode)"]
        for id in openingIDs { lines.append("O \(id.number) " + openings[id]!.token + " " + (seedKeys[id] ?? "-")) }
        for key in closedSeeds.sorted() { lines.append("C " + key) }
        for variant in DeskVariant.allCases {
            let tree = arrangements[variant]!
            lines.append("A \(variant.rawValue) \(tree.root) \(tree.active)")
            for id in tree.nodes.keys.sorted() {
                let node = tree.nodes[id]!
                let region = node.region?.rawValue ?? "-"
                switch node.content {
                case .group(let tabs, let selected):
                    lines.append("G \(id) \(region) \(selected?.number ?? 0) " + Self.numbers(tabs.map(\.number)))
                case .split(let axis, let children):
                    lines.append("B \(id) \(region) \(axis.rawValue) " + Self.numbers(children))
                    if node.sizes != SplitViewLayout(), case .string(let value) = node.sizes.persistentValue {
                        lines.append("S \(id) " + value)
                    }
                }
                if node.slot != DeskSlot() { lines.append("L \(id) " + node.slot.archive) }
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func numbers(_ values: [Int]) -> String {
        values.isEmpty ? "-" : values.map(String.init).joined(separator: ",")
    }

    init?(archive: String) {
        guard archive.utf8.count <= 4_000_000 else { return nil }
        let lines = archive.split(separator: "\n")
        guard lines.count >= 4, lines[0] == "Studio 1" else { return nil }
        let fields = lines[1].split(separator: " ")
        guard fields.count == 2, let opening = Int(fields[0]), let node = Int(fields[1]), opening >= 0, node >= 0 else { return nil }
        self.init(openings: [:], arrangements: [:], lastOpening: opening, lastNode: node)
        var currentVariant: DeskVariant?
        var declared = Set<String>()
        func ids(_ word: Substring) -> [Int]? {
            if word == "-" { return [] }
            let parts = word.split(separator: ",", omittingEmptySubsequences: false)
            let ids = parts.compactMap { Int($0) }
            return ids.count == parts.count && ids.allSatisfy { $0 > 0 } && Set(ids).count == ids.count ? ids : nil
        }
        for line in lines.dropFirst(2) {
            let fields = line.split(separator: " ", maxSplits: 4)
            switch fields.first {
            case "O":
                guard currentVariant == nil, fields.count == 4, let n = Int(fields[1]), n > 0, n <= lastOpening,
                      let item = DeskItem(token: String(fields[2])), openings.updateValue(item, forKey: OpeningID(number: n)) == nil else { return nil }
                if fields[3] != "-" {
                    let key = String(fields[3])
                    guard !closedSeeds.contains(key), declared.insert(key).inserted else { return nil }
                    seedKeys[OpeningID(number: n)] = key
                }
            case "C":
                guard currentVariant == nil, fields.count == 2, !declared.contains(String(fields[1])),
                      closedSeeds.insert(String(fields[1])).inserted else { return nil }
            case "A":
                guard fields.count == 4, let variant = DeskVariant(rawValue: String(fields[1])), arrangements[variant] == nil,
                      let root = Int(fields[2]), let active = Int(fields[3]) else { return nil }
                currentVariant = variant
                arrangements[variant] = DeskArrangement(root: root, nodes: [:], active: active)
            case "G", "B":
                guard let variant = currentVariant, fields.count == 5, let id = Int(fields[1]), id > 0, id <= lastNode,
                      arrangements[variant]?.nodes[id] == nil, let list = ids(fields[4]) else { return nil }
                let region = DeskRegion(rawValue: String(fields[2]))
                guard region != nil || fields[2] == "-" else { return nil }
                let content: DeskNode.Content
                if fields[0] == "G" {
                    guard let n = Int(fields[3]), let region, list.allSatisfy({ openings[OpeningID(number: $0)].map(region.accepts) == true }),
                          n == 0 ? list.isEmpty : list.contains(n) else { return nil }
                    content = .group(list.map(OpeningID.init), selected: n == 0 ? nil : OpeningID(number: n))
                } else {
                    guard let axis = DeskAxis(rawValue: String(fields[3])), list.count >= 2 else { return nil }
                    content = .split(axis, list)
                }
                arrangements[variant]?.nodes[id] = DeskNode(id: id, region: region, content: content)
            case "L":
                guard let variant = currentVariant, fields.count == 3, let id = Int(fields[1]),
                      arrangements[variant]?.nodes[id] != nil, let slot = DeskSlot(archive: fields[2]) else { return nil }
                arrangements[variant]?.nodes[id]?.slot = slot
            case "S":
                let values = line.split(separator: " ", maxSplits: 2)
                guard let variant = currentVariant, values.count == 3, let id = Int(values[1]),
                      arrangements[variant]?.nodes[id]?.isGroup == false,
                      let size = SplitViewLayout(persistentValue: .string(String(values[2]))) else { return nil }
                arrangements[variant]?.nodes[id]?.sizes = size
            default: return nil
            }
        }
        guard arrangements.count == DeskVariant.allCases.count, arrangements.values.allSatisfy({ $0.isValid }) else { return nil }
    }

    /// Reconcile an archive with newly declared resources. Each arrangement
    /// that places the new seed receives one reference to the same opening.
    init?(archive text: String, over declaration: Self) {
        guard let saved = Self(archive: text) else { return nil }
        self = saved
        let declaredKeys = Set(declaration.seedKeys.values)
        for id in openingIDs where seedKeys[id].map({ !declaredKeys.contains($0) }) == true {
            for key in DeskVariant.allCases {
                variant = key
                if let group = current.group(of: id) {
                    current.remove(id)
                    removeEmptyGroup(group.id)
                    if current.nodes[current.active] == nil, let next = current.groups.first { current.active = next.id }
                }
            }
            openings[id] = nil
            seedKeys[id] = nil
        }
        variant = saved.variant
        let known = Set(seedKeys.values).union(closedSeeds)
        for oldID in declaration.openingIDs {
            guard let seed = declaration.seedKeys[oldID], !known.contains(seed), let item = declaration.openings[oldID] else { continue }
            guard lastOpening < Int.max else { return nil }
            lastOpening += 1
            let id = OpeningID(number: lastOpening)
            openings[id] = item
            seedKeys[id] = seed
            for key in DeskVariant.allCases {
                guard let original = declaration.arrangements[key]?.group(of: oldID),
                      let group = arrangements[key]?.groups.first(where: { $0.region == original.region })
                else { continue }
                arrangements[key]?.set(group.tabs + [id], selected: group.selected ?? id, in: group.id)
            }
        }
        let original = declaration.openings
        for (id, seed) in seedKeys {
            guard let newID = declaration.seedKeys.first(where: { $0.value == seed })?.key, let item = original[newID] else { continue }
            guard arrangements.values.allSatisfy({ $0.group(of: id)?.region?.accepts(item) ?? true }) else { return nil }
            openings[id] = item
        }
    }

    mutating func restore(_ saved: Self) {
        let old = self
        self = saved
        lastNode = max(old.lastNode, saved.lastNode)
        lastOpening = max(old.lastOpening, saved.lastOpening)
        variant = old.variant
        generation = UInt64.random(in: 1...UInt64.max)
    }
}

private extension DeskArrangement {
    var isValid: Bool {
        var visited = Set<Int>(), placed = Set<OpeningID>()
        func visit(_ id: Int, region: DeskRegion?, depth: Int) -> Bool {
            guard depth < 64, visited.insert(id).inserted, let node = nodes[id],
                  region == nil || node.region == region else { return false }
            if node.isGroup {
                guard placed.isDisjoint(with: node.tabs) else { return false }
                placed.formUnion(node.tabs)
            }
            return node.children.allSatisfy { visit($0, region: node.region, depth: depth + 1) }
        }
        return nodes[active]?.isGroup == true && visit(root, region: nil, depth: 0) && visited.count == nodes.count
    }
}
