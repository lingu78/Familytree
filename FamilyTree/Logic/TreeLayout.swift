import CoreGraphics
import Foundation

/// Positions people in generation rows around "me" and works out the lines between them.
struct TreeLayout {
    struct Node: Identifiable {
        let person: Person
        let generation: Int
        var center: CGPoint
        var id: UUID { person.id }
    }

    struct Link {
        /// Centers of the parents' avatars (one or two).
        let parents: [CGPoint]
        /// Center of the child's avatar.
        let child: CGPoint
        let isPlaceholder: Bool
    }

    static let unit: CGFloat = 120
    static let minGap: CGFloat = 104
    static let rowHeight: CGFloat = 170
    static let margin: CGFloat = 70

    private(set) var nodes: [Node] = []
    private(set) var links: [Link] = []
    private(set) var size: CGSize = .zero

    init(graph: FamilyGraph) {
        guard let me = graph.me else { return }

        // 1. Desired x positions, spreading out from me in breadth-first order.
        var desiredX: [UUID: CGFloat] = [me.id: 0]
        var order: [Person] = [me]
        var queue: [Person] = [me]
        while !queue.isEmpty {
            let current = queue.removeFirst()
            let x = desiredX[current.id] ?? 0
            let g = graph.generation[current.id] ?? 0

            let parents = current.parents
                .filter { desiredX[$0.id] == nil }
                .sorted { Self.sideRank($0) < Self.sideRank($1) }
            let spread = Self.unit * pow(0.5, CGFloat(max(0, -g)))
            for (index, parent) in parents.enumerated() {
                let offset: CGFloat = parents.count == 1 && current.parents.count == 1
                    ? 0
                    : (index == 0 && Self.sideRank(parent) <= 0 ? -spread : spread)
                desiredX[parent.id] = x + offset
                order.append(parent)
                queue.append(parent)
            }

            let children = current.children
                .filter { desiredX[$0.id] == nil }
                .sorted { $0.createdAt < $1.createdAt }
            for (index, child) in children.enumerated() {
                let offset = (CGFloat(index) - CGFloat(children.count - 1) / 2) * Self.unit * 0.8
                desiredX[child.id] = x + offset + 1 // nudge right of the anchor
                order.append(child)
                queue.append(child)
            }
        }

        // People not connected to me end up on a row of their own to the right.
        var maxGeneration = graph.generation.values.max() ?? 0
        let unconnected = graph.people.filter { desiredX[$0.id] == nil }
        if !unconnected.isEmpty { maxGeneration += 1 }

        // 2. Group by generation and push apart so nodes never overlap.
        var rows: [Int: [(Person, CGFloat)]] = [:]
        for person in order {
            let g = graph.generation[person.id] ?? 0
            rows[g, default: []].append((person, desiredX[person.id] ?? 0))
        }
        for (index, person) in unconnected.enumerated() {
            rows[maxGeneration, default: []].append((person, CGFloat(index) * Self.minGap))
        }

        var placed: [UUID: CGPoint] = [:]
        var generations: [UUID: Int] = [:]
        let minGeneration = rows.keys.min() ?? 0
        for (g, row) in rows {
            let sorted = row.enumerated()
                .sorted { $0.element.1 == $1.element.1 ? $0.offset < $1.offset : $0.element.1 < $1.element.1 }
                .map(\.element)
            var xs = sorted.map(\.1)
            for i in xs.indices.dropFirst() {
                xs[i] = max(xs[i], xs[i - 1] + Self.minGap)
            }
            // Keep the row centered on where it wanted to be.
            let drift = zip(xs, sorted.map(\.1)).map { $0 - $1 }.reduce(0, +) / CGFloat(max(xs.count, 1))
            let y = CGFloat(g - minGeneration) * Self.rowHeight
            for (i, item) in sorted.enumerated() {
                placed[item.0.id] = CGPoint(x: xs[i] - drift, y: y)
                generations[item.0.id] = g
            }
        }

        // 3. Normalize into a positive canvas.
        let minX = placed.values.map(\.x).min() ?? 0
        let maxX = placed.values.map(\.x).max() ?? 0
        let maxY = placed.values.map(\.y).max() ?? 0
        for (id, point) in placed {
            placed[id] = CGPoint(x: point.x - minX + Self.margin, y: point.y + Self.margin)
        }
        size = CGSize(width: maxX - minX + Self.margin * 2, height: maxY + Self.margin * 2 + 40)

        let people = Dictionary(uniqueKeysWithValues: graph.people.map { ($0.id, $0) })
        nodes = placed.compactMap { id, point in
            guard let person = people[id] else { return nil }
            return Node(person: person, generation: generations[id] ?? 0, center: point)
        }
        .sorted { $0.person.createdAt < $1.person.createdAt }

        // 4. Links from parents to each child.
        for node in nodes {
            let parentPoints = node.person.parents.compactMap { placed[$0.id] }
            guard !parentPoints.isEmpty else { continue }
            let placeholder = node.person.parents.contains(where: \.isPlaceholder) || node.person.isPlaceholder
            links.append(Link(parents: parentPoints.sorted { $0.x < $1.x }, child: node.center, isPlaceholder: placeholder))
        }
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
