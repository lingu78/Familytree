import Foundation

/// Derived view of the family: generations and relation names relative to "me".
struct FamilyGraph {
    let me: Person?
    let people: [Person]
    /// Generation relative to me: parents -1, grandparents -2, children +1.
    let generation: [UUID: Int]

    init(people: [Person]) {
        self.people = people
        let me = people.first(where: \.isMe)
        self.me = me
        var generation: [UUID: Int] = [:]
        if let me {
            generation[me.id] = 0
            var queue: [Person] = [me]
            while !queue.isEmpty {
                let current = queue.removeFirst()
                let g = generation[current.id] ?? 0
                for parent in current.parents where generation[parent.id] == nil {
                    generation[parent.id] = g - 1
                    queue.append(parent)
                }
                for child in current.children where generation[child.id] == nil {
                    generation[child.id] = g + 1
                    queue.append(child)
                }
            }
        }
        self.generation = generation
    }

    // MARK: - Relation groups

    var parents: [Person] { me?.parents ?? [] }

    var grandparents: [Person] { parents.flatMap(\.parents) }

    var siblings: [Person] { me?.siblings ?? [] }

    var auntsAndUncles: [Person] {
        var seen = Set<UUID>()
        return parents.flatMap(\.siblings).filter { seen.insert($0.id).inserted }
    }

    var cousins: [Person] {
        var seen = Set<UUID>()
        return auntsAndUncles.flatMap(\.children).filter { seen.insert($0.id).inserted }
    }

    var realRelatives: [Person] { people.filter { !$0.isMe && !$0.isPlaceholder } }

    var placeholders: [Person] { people.filter(\.isPlaceholder) }

    // MARK: - Relation names

    /// The parent of mine that `person` is reached through, if any.
    private func side(of person: Person, depth: Int) -> Person? {
        guard let me else { return nil }
        for parent in me.parents {
            var level: [Person] = [parent]
            for _ in 0..<depth {
                level = level.flatMap(\.parents)
            }
            if level.contains(where: { $0.id == person.id }) { return parent }
        }
        return nil
    }

    private func pick(_ gender: Gender, female: String, male: String, other: String) -> String {
        switch gender {
        case .female: female
        case .male: male
        case .other: other
        }
    }

    func relation(of person: Person) -> String {
        guard let me else { return String(localized: "Släkting") }
        if person.id == me.id { return String(localized: "Du") }
        let g = person.gender

        if me.parents.contains(where: { $0.id == person.id }) {
            return pick(g, female: String(localized: "Mamma"), male: String(localized: "Pappa"), other: String(localized: "Förälder"))
        }
        if let via = side(of: person, depth: 1) {
            switch via.gender {
            case .female:
                return pick(g, female: String(localized: "Mormor"), male: String(localized: "Morfar"), other: String(localized: "Morförälder"))
            case .male:
                return pick(g, female: String(localized: "Farmor"), male: String(localized: "Farfar"), other: String(localized: "Farförälder"))
            case .other:
                return pick(g, female: String(localized: "Mormor"), male: String(localized: "Morfar"), other: String(localized: "Morförälder"))
            }
        }
        if let via = side(of: person, depth: 2) {
            if via.gender == .male {
                return pick(g, female: String(localized: "Gammelfarmor"), male: String(localized: "Gammelfarfar"), other: String(localized: "Gammelförälder"))
            }
            return pick(g, female: String(localized: "Gammelmormor"), male: String(localized: "Gammelmorfar"), other: String(localized: "Gammelförälder"))
        }
        if me.siblings.contains(where: { $0.id == person.id }) {
            return pick(g, female: String(localized: "Syster"), male: String(localized: "Bror"), other: String(localized: "Syskon"))
        }
        if me.children.contains(where: { $0.id == person.id }) {
            return pick(g, female: String(localized: "Dotter"), male: String(localized: "Son"), other: String(localized: "Barn"))
        }
        if me.children.flatMap(\.children).contains(where: { $0.id == person.id }) {
            return String(localized: "Barnbarn")
        }
        for parent in me.parents where parent.siblings.contains(where: { $0.id == person.id }) {
            if parent.gender == .male {
                return pick(g, female: String(localized: "Faster"), male: String(localized: "Farbror"), other: String(localized: "Förälders syskon"))
            }
            return pick(g, female: String(localized: "Moster"), male: String(localized: "Morbror"), other: String(localized: "Förälders syskon"))
        }
        if cousins.contains(where: { $0.id == person.id }) {
            return pick(
                g,
                female: String(localized: "cousin.female", defaultValue: "Kusin"),
                male: String(localized: "cousin.male", defaultValue: "Kusin"),
                other: String(localized: "cousin.other", defaultValue: "Kusin")
            )
        }
        return String(localized: "Släkting")
    }

    /// Name shown under a node: the first name, or "Mamma?" for an empty slot.
    func displayName(of person: Person) -> String {
        if person.isPlaceholder { return relation(of: person) + "?" }
        return person.firstName.isEmpty ? relation(of: person) : person.firstName
    }
}
