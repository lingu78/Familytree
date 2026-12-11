import CoreGraphics
import Foundation

/// Positions people in generation rows and works out the lines between them.
///
/// Couples (people who share a child) sit side by side, children sit centered
/// under their parents, and each family keeps a little extra space to the next
/// one so branches are easy to tell apart, also when the tree grows big.
struct TreeLayout {
    struct Node: Identifiable {
        let person: Person
        let generation: Int
        var center: CGPoint
        var id: UUID { person.id }
    }

    /// One set of parents and their children, drawn as a bar between the
    /// parents, a line down, and a "bus" line that the children hang from.
    struct Family {
        /// Centers of the parents' avatars (one or two), left to right.
        let parents: [CGPoint]
        /// Centers of the children's avatars.
        let children: [CGPoint]
        /// 0 for the normal height; higher values lift the bus line so that
        /// neighboring families in the same row don't share one line.
        let busLevel: Int
        let isPlaceholder: Bool
    }

    static let coupleGap: CGFloat = 100
    static let siblingGap: CGFloat = 104
    static let familyGap: CGFloat = 136
    static let rowHeight: CGFloat = 170
    static let margin: CGFloat = 70
    static let maxBusLevels = 3

    private(set) var nodes: [Node] = []
    private(set) var families: [Family] = []
    private(set) var size: CGSize = .zero
    /// Row y positions by generation, for drawing row labels.
    private(set) var rows: [(generation: Int, y: CGFloat)] = []

    init(graph: FamilyGraph) {
        guard let me = graph.me else { return }
        let people = graph.people
        var generation = graph.generation

        // 1. Starting positions, spreading out from me in breadth-first order.
        var x: [UUID: CGFloat] = [me.id: 0]
        var queue: [Person] = [me]
        while !queue.isEmpty {
            let current = queue.removeFirst()
            let cx = x[current.id] ?? 0
            let g = generation[current.id] ?? 0
            let parents = current.parents
                .filter { x[$0.id] == nil }
                .sorted { Self.sideRank($0) < Self.sideRank($1) }
            let spread = 120 * pow(0.5, CGFloat(max(0, -g)))
            for (index, parent) in parents.enumerated() {
                let offset: CGFloat = parents.count == 1 && current.parents.count == 1
                    ? 0
                    : (index == 0 && Self.sideRank(parent) <= 0 ? -spread : spread)
                x[parent.id] = cx + offset
                queue.append(parent)
            }
            let children = current.children
                .filter { x[$0.id] == nil }
                .sorted { $0.createdAt < $1.createdAt }
            for (index, child) in children.enumerated() {
                x[child.id] = cx + (CGFloat(index) - CGFloat(children.count - 1) / 2) * Self.siblingGap + 1
                queue.append(child)
            }
        }

        // People not connected to me end up on a row of their own at the bottom.
        let unconnected = people.filter { generation[$0.id] == nil }
        if !unconnected.isEmpty {
            let bottom = (generation.values.max() ?? 0) + 1
            for (index, person) in unconnected.enumerated() {
                generation[person.id] = bottom
                x[person.id] = CGFloat(index) * Self.familyGap
            }
        }

        // 2. Group each row into units: a person together with the people they
        //    have children with.
        var rowPeople: [Int: [Person]] = [:]
        for person in people {
            if let g = generation[person.id] { rowPeople[g, default: []].append(person) }
        }
        var units: [Int: [[Person]]] = [:]
        for (g, row) in rowPeople {
            units[g] = Self.couples(in: row)
        }
        let gens = rowPeople.keys.sorted()

        func neighbors(of person: Person, up: Bool) -> [Person] {
            guard let g = generation[person.id] else { return [] }
            let target = up ? g - 1 : g + 1
            return (up ? person.parents : person.children).filter { generation[$0.id] == target }
        }

        enum Pull { case parents, children, both }

        // Places one row: each unit wants to sit over its children or under its
        // parents; units keep their order and never overlap.
        func placeRow(_ g: Int, pull: Pull) {
            guard let rowUnits = units[g], !rowUnits.isEmpty else { return }
            struct Item { var desired: CGFloat; var current: CGFloat; var members: [Person] }
            var items: [Item] = rowUnits.map { unit in
                let memberDesired: [CGFloat?] = unit.map { person in
                    var linked: [Person] = []
                    if pull != .children { linked += neighbors(of: person, up: true) }
                    if pull != .parents { linked += neighbors(of: person, up: false) }
                    guard !linked.isEmpty else { return nil }
                    return linked.map { x[$0.id] ?? 0 }.reduce(0, +) / CGFloat(linked.count)
                }
                let current = unit.map { x[$0.id] ?? 0 }.reduce(0, +) / CGFloat(unit.count)
                let known = memberDesired.compactMap { $0 }
                let desired = known.isEmpty ? current : known.reduce(0, +) / CGFloat(known.count)

                var order = Array(unit.indices)
                let sameTarget: Bool = {
                    guard unit.count == 2 else { return false }
                    guard let a = memberDesired[0], let b = memberDesired[1] else { return true }
                    return abs(a - b) < 1
                }()
                if sameTarget {
                    // Mothers to the left, fathers to the right.
                    order.sort { (Self.sideRank(unit[$0]), x[unit[$0].id] ?? 0) < (Self.sideRank(unit[$1]), x[unit[$1].id] ?? 0) }
                } else {
                    order.sort {
                        let a = memberDesired[$0] ?? desired, b = memberDesired[$1] ?? desired
                        if a != b { return a < b }
                        return Self.sideRank(unit[$0]) < Self.sideRank(unit[$1])
                    }
                }
                return Item(desired: desired, current: current, members: order.map { unit[$0] })
            }
            items.sort { $0.desired == $1.desired ? $0.current < $1.current : $0.desired < $1.desired }

            let widths = items.map { CGFloat($0.members.count - 1) * Self.coupleGap }
            var offsets: [CGFloat] = [0]
            for i in items.indices.dropFirst() {
                let before = Set(items[i - 1].members.flatMap(\.parents).map(\.id))
                let after = Set(items[i].members.flatMap(\.parents).map(\.id))
                let gap = before.isDisjoint(with: after) ? Self.familyGap : Self.siblingGap
                offsets.append(offsets[i - 1] + widths[i - 1] / 2 + widths[i] / 2 + gap)
            }
            let centers = Self.closestOrdered(
                desired: items.map(\.desired),
                weights: items.map { CGFloat($0.members.count) },
                offsets: offsets
            )
            for (i, item) in items.enumerated() {
                for (j, person) in item.members.enumerated() {
                    x[person.id] = centers[i] - widths[i] / 2 + CGFloat(j) * Self.coupleGap
                }
            }
        }

        // 3. Alternate passes: children under parents, then parents over children.
        for _ in 0..<6 {
            for g in gens.dropFirst() { placeRow(g, pull: .parents) }
            for g in gens.dropLast().reversed() { placeRow(g, pull: .children) }
        }
        for g in gens { placeRow(g, pull: .both) }
        for g in gens.dropFirst() { placeRow(g, pull: .parents) }

        // 4. Normalize into a positive canvas.
        let minX = x.values.min() ?? 0
        let maxX = x.values.max() ?? 0
        let minGeneration = gens.first ?? 0
        let maxGeneration = gens.last ?? 0
        var placed: [UUID: CGPoint] = [:]
        for person in people {
            guard let px = x[person.id], let g = generation[person.id] else { continue }
            placed[person.id] = CGPoint(
                x: px - minX + Self.margin,
                y: CGFloat(g - minGeneration) * Self.rowHeight + Self.margin
            )
        }
        size = CGSize(
            width: maxX - minX + Self.margin * 2,
            height: CGFloat(maxGeneration - minGeneration) * Self.rowHeight + Self.margin * 2 + 40
        )
        rows = gens.map { (generation: $0, y: CGFloat($0 - minGeneration) * Self.rowHeight + Self.margin) }

        nodes = people.compactMap { person in
            guard let point = placed[person.id] else { return nil }
            return Node(person: person, generation: generation[person.id] ?? 0, center: point)
        }

        // 5. Families: one per set of parents.
        var groups: [[UUID]: [Person]] = [:]
        var keys: [[UUID]] = []
        for person in people where !person.parents.isEmpty && placed[person.id] != nil {
            let key = person.parents.filter { placed[$0.id] != nil }.map(\.id).sorted { $0.uuidString < $1.uuidString }
            guard !key.isEmpty else { continue }
            if groups[key] == nil { keys.append(key) }
            groups[key, default: []].append(person)
        }
        struct Draft { let key: [UUID]; let parents: [CGPoint]; let children: [CGPoint]; let minX: CGFloat; let maxX: CGFloat; let row: CGFloat }
        let drafts: [Draft] = keys.compactMap { key in
            let kids = groups[key] ?? []
            let parentPoints = key.compactMap { placed[$0] }.sorted { $0.x < $1.x }
            let childPoints = kids.compactMap { placed[$0.id] }
            guard let first = parentPoints.first, let last = parentPoints.last, let row = childPoints.first?.y else { return nil }
            let drop = (first.x + last.x) / 2
            let xs = childPoints.map(\.x) + [drop]
            return Draft(key: key, parents: parentPoints, children: childPoints, minX: xs.min() ?? drop, maxX: xs.max() ?? drop, row: row)
        }
        // Families whose bus lines would overlap get different heights.
        var levels: [[UUID]: Int] = [:]
        for row in Set(drafts.map(\.row)) {
            var ends: [CGFloat] = []
            for draft in drafts.filter({ $0.row == row }).sorted(by: { $0.minX < $1.minX }) {
                if let free = ends.firstIndex(where: { $0 < draft.minX - 8 }) {
                    ends[free] = draft.maxX
                    levels[draft.key] = free % Self.maxBusLevels
                } else {
                    levels[draft.key] = ends.count % Self.maxBusLevels
                    ends.append(draft.maxX)
                }
            }
        }
        let byID = Dictionary(uniqueKeysWithValues: people.map { ($0.id, $0) })
        families = drafts.map { draft in
            let placeholder = draft.key.contains { byID[$0]?.isPlaceholder == true }
                || (groups[draft.key] ?? []).contains(where: \.isPlaceholder)
            return Family(parents: draft.parents, children: draft.children, busLevel: levels[draft.key] ?? 0, isPlaceholder: placeholder)
        }
    }

    /// Splits a row into groups of people who have children together.
    private static func couples(in row: [Person]) -> [[Person]] {
        let ids = Set(row.map(\.id))
        var root: [UUID: UUID] = Dictionary(uniqueKeysWithValues: row.map { ($0.id, $0.id) })
        func find(_ id: UUID) -> UUID {
            var id = id
            while let next = root[id], next != id {
                root[id] = root[next]
                id = next
            }
            return id
        }
        for person in row {
            for child in person.children {
                for other in child.parents where other.id != person.id && ids.contains(other.id) {
                    let a = find(person.id), b = find(other.id)
                    if a != b { root[b] = a }
                }
            }
        }
        var groups: [UUID: [Person]] = [:]
        var order: [UUID] = []
        for person in row {
            let key = find(person.id)
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(person)
        }
        return order.compactMap { groups[$0] }
    }

    /// Positions as close as possible to `desired` (weighted least squares)
    /// while each item stays at least `offsets[i] - offsets[i-1]` right of the
    /// previous one. Pool-adjacent-violators on the shifted values.
    static func closestOrdered(desired: [CGFloat], weights: [CGFloat], offsets: [CGFloat]) -> [CGFloat] {
        var blocks: [(value: CGFloat, weight: CGFloat, count: Int)] = []
        for i in desired.indices {
            blocks.append((value: desired[i] - offsets[i], weight: max(weights[i], 0.0001), count: 1))
            while blocks.count > 1, blocks[blocks.count - 2].value > blocks[blocks.count - 1].value {
                let b = blocks.removeLast(), a = blocks.removeLast()
                let weight = a.weight + b.weight
                blocks.append((value: (a.value * a.weight + b.value * b.weight) / weight, weight: weight, count: a.count + b.count))
            }
        }
        var result: [CGFloat] = []
        for block in blocks {
            result += Array(repeating: block.value, count: block.count)
        }
        return zip(result, offsets).map { $0 + $1 }
    }

    /// Mothers to the left, fathers to the right.
    private static func sideRank(_ person: Person) -> Int {
        switch person.gender {
        case .female: -1
        case .other: 0
        case .male: 1
        }
    }
}
