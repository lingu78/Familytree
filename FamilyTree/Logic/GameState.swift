import Foundation

struct Level: Equatable {
    let number: Int
    let name: String
    let minXP: Int
    let nextXP: Int?

    static func names() -> [String] {
        [
            String(localized: "Nybörjare"),
            String(localized: "Rotletare"),
            String(localized: "Släktspanare"),
            String(localized: "Släktdetektiv"),
            String(localized: "Släktforskare"),
            String(localized: "Släktexpert"),
            String(localized: "Släktmästare"),
        ]
    }

    static let thresholds = [0, 50, 150, 300, 500, 800, 1200]

    static func forXP(_ xp: Int) -> Level {
        let index = thresholds.lastIndex(where: { xp >= $0 }) ?? 0
        let next = index + 1 < thresholds.count ? thresholds[index + 1] : nil
        return Level(number: index + 1, name: names()[index], minXP: thresholds[index], nextXP: next)
    }

    /// 0...1 progress towards the next level.
    func progress(xp: Int) -> Double {
        guard let nextXP else { return 1 }
        return Double(xp - minXP) / Double(nextXP - minXP)
    }
}

struct Badge: Identifiable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    let unlocked: Bool
}

struct Quest: Identifiable {
    let id: String
    let title: String
    let symbol: String
    let progress: Int
    let goal: Int
    let reward: Int
    var isDone: Bool { progress >= goal }
}

/// Everything game-related, derived from the family data so it never gets out of sync.
struct GameState {
    let graph: FamilyGraph
    let baseXP: Int
    let badges: [Badge]
    let quests: [Quest]

    init(graph: FamilyGraph, now: Date = .now) {
        self.graph = graph
        let relatives = graph.realRelatives
        let memories = graph.people.flatMap(\.memories)
        let photos = graph.people.filter { $0.photoData != nil }.count
        let facts = graph.people.filter { !$0.isPlaceholder }.map(\.filledFactCount).reduce(0, +)
        baseXP = relatives.count * 20 + facts * 5 + photos * 15 + memories.count * 25

        let realGenerations = Set(
            graph.people.filter { !$0.isPlaceholder }.compactMap { graph.generation[$0.id] }
        )
        let oldest = graph.people.compactMap(\.birthYear).min() ?? 9999
        let grandparentsDone = graph.grandparents.filter { !$0.isPlaceholder }.count >= 4

        badges = [
            Badge(id: "root", title: String(localized: "Första roten"), detail: String(localized: "Lägg till din första släkting"), symbol: "leaf.fill", unlocked: !relatives.isEmpty),
            Badge(id: "photo", title: String(localized: "Fotograf"), detail: String(localized: "Lägg till ett foto"), symbol: "camera.fill", unlocked: photos > 0),
            Badge(id: "gen3", title: String(localized: "Tre generationer"), detail: String(localized: "Ha tre generationer i trädet"), symbol: "square.stack.3d.up.fill", unlocked: realGenerations.count >= 3),
            Badge(id: "story", title: String(localized: "Berättare"), detail: String(localized: "Spara ditt första minne"), symbol: "text.bubble.fill", unlocked: !memories.isEmpty),
            Badge(id: "cousin", title: String(localized: "Kusinjägare"), detail: String(localized: "Lägg till en kusin"), symbol: "person.2.fill", unlocked: graph.cousins.contains { !$0.isPlaceholder }),
            Badge(id: "grand", title: String(localized: "Mor och far"), detail: String(localized: "Fyll i alla fyra mor- och farföräldrar"), symbol: "star.fill", unlocked: grandparentsDone),
            Badge(id: "time", title: String(localized: "Tidsresenär"), detail: String(localized: "Hitta någon född före 1950"), symbol: "clock.arrow.circlepath", unlocked: oldest < 1950),
            Badge(id: "gen4", title: String(localized: "Fyra generationer"), detail: String(localized: "Ha fyra generationer i trädet"), symbol: "crown.fill", unlocked: realGenerations.count >= 4),
            Badge(id: "ten", title: String(localized: "Storfamilj"), detail: String(localized: "Lägg till tio släktingar"), symbol: "person.3.fill", unlocked: relatives.count >= 10),
            Badge(id: "historian", title: String(localized: "Släkthistoriker"), detail: String(localized: "Spara tio minnen"), symbol: "book.fill", unlocked: memories.count >= 10),
        ]

        let weekAgo = now.addingTimeInterval(-7 * 24 * 3600)
        let addedThisWeek = relatives.filter { ($0.filledAt ?? .distantPast) >= weekAgo }.count
        let interviews = memories.filter { memory in
            guard memory.createdAt >= weekAgo, let person = memory.person else { return false }
            return (graph.generation[person.id] ?? 0) <= -2
        }.count
        let photosThisWeek = graph.people.filter { ($0.photoAddedAt ?? .distantPast) >= weekAgo }.count
        let factsWeek = memories.filter { $0.createdAt >= weekAgo }.count

        quests = [
            Quest(id: "add3", title: String(localized: "Lägg till 3 släktingar"), symbol: "person.badge.plus", progress: min(addedThisWeek, 3), goal: 3, reward: 60),
            Quest(id: "interview", title: String(localized: "Intervjua en mor- eller farförälder"), symbol: "mic.fill", progress: min(interviews, 1), goal: 1, reward: 50),
            Quest(id: "photo", title: String(localized: "Ladda upp ett gammalt foto"), symbol: "photo.fill", progress: min(photosThisWeek, 1), goal: 1, reward: 30),
            Quest(id: "memories", title: String(localized: "Spara 2 minnen"), symbol: "text.bubble.fill", progress: min(factsWeek, 2), goal: 2, reward: 40),
        ]
    }

    var unlockedBadges: Int { badges.filter(\.unlocked).count }

    /// Share of the core tree (parents and grandparents) that is filled in.
    var completeness: Double {
        let slots = 6
        let filled = graph.parents.filter { !$0.isPlaceholder }.count
            + graph.grandparents.filter { !$0.isPlaceholder }.count
        return min(1, Double(filled) / Double(slots))
    }

    static func weekKey(_ date: Date = .now) -> String {
        let calendar = Calendar(identifier: .iso8601)
        let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return "\(comps.yearForWeekOfYear ?? 0)-\(comps.weekOfYear ?? 0)"
    }
}
