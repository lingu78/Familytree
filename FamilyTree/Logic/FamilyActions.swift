import Foundation
import SwiftData

enum AddKind: String, CaseIterable, Identifiable {
    case parent, sibling, child, grandparent, auntUncle, cousin
    var id: String { rawValue }

    var title: String {
        switch self {
        case .parent: String(localized: "Förälder")
        case .sibling: String(localized: "Syskon")
        case .child: String(localized: "Barn")
        case .grandparent: String(localized: "Mor- eller farförälder")
        case .auntUncle: String(localized: "Moster, faster …")
        case .cousin: String(localized: "cousin.other", defaultValue: "Kusin")
        }
    }

    var hint: String {
        switch self {
        case .parent: String(localized: "Mamma eller pappa")
        case .sibling: String(localized: "Bror eller syster")
        case .child: String(localized: "Son eller dotter")
        case .grandparent: String(localized: "Mormor, farfar …")
        case .auntUncle: String(localized: "Syskon till en förälder")
        case .cousin: String(localized: "Barn till moster, farbror …")
        }
    }

    var symbol: String {
        switch self {
        case .parent: "figure.and.child.holdinghands"
        case .sibling: "person.2.fill"
        case .child: "figure.child"
        case .grandparent: "figure.2"
        case .auntUncle: "person.3.fill"
        case .cousin: "figure.2.and.child.holdinghands"
        }
    }

    var reward: Int {
        switch self {
        case .parent, .sibling, .child: 20
        case .grandparent: 30
        case .auntUncle: 25
        case .cousin: 35
        }
    }

    /// Kinds that need the user to pick which relative the new person is attached to.
    var needsVia: Bool { self == .grandparent || self == .auntUncle || self == .cousin }
}

enum FamilyActions {
    /// Creates the person using the app, with empty slots for parents and grandparents.
    @discardableResult
    static func createMe(firstName: String, lastName: String, gender: Gender, birthYear: Int?, in context: ModelContext) -> Person {
        let me = Person(firstName: firstName, lastName: lastName, gender: gender, birthYear: birthYear, isMe: true)
        context.insert(me)
        let parents = makePlaceholderParents(for: me, in: context)
        for parent in parents {
            makePlaceholderParents(for: parent, in: context)
        }
        return me
    }

    @discardableResult
    static func makePlaceholderParents(for person: Person, in context: ModelContext) -> [Person] {
        let mother = Person(firstName: "", gender: .female, isPlaceholder: true)
        let father = Person(firstName: "", gender: .male, isPlaceholder: true)
        context.insert(mother)
        context.insert(father)
        person.addParent(mother)
        person.addParent(father)
        return [mother, father]
    }

    /// Adds a relative to `target`. Fills an empty slot when one fits.
    @discardableResult
    static func add(
        _ kind: AddKind,
        to target: Person,
        firstName: String,
        lastName: String,
        gender: Gender,
        birthYear: Int?,
        in context: ModelContext
    ) -> Person {
        let relation: AddKind
        switch kind {
        case .grandparent: relation = .parent
        case .auntUncle: relation = .sibling
        case .cousin: relation = .child
        default: relation = kind
        }

        if relation == .parent,
           let slot = target.parents.first(where: { $0.isPlaceholder && $0.gender == gender })
               ?? target.parents.first(where: \.isPlaceholder) {
            slot.firstName = firstName
            slot.lastName = lastName
            slot.gender = gender
            slot.birthYear = birthYear
            slot.markFilled()
            return slot
        }

        let person = Person(firstName: firstName, lastName: lastName, gender: gender, birthYear: birthYear)
        context.insert(person)
        switch relation {
        case .parent:
            target.addParent(person)
        case .sibling:
            if target.parents.isEmpty {
                makePlaceholderParents(for: target, in: context)
            }
            for parent in target.parents {
                person.addParent(parent)
            }
        default:
            person.addParent(target)
        }
        return person
    }

    /// Removes a person. Their place becomes an empty slot again if they were a parent of someone.
    static func delete(_ person: Person, in context: ModelContext) {
        guard !person.isMe else { return }
        if !person.children.isEmpty && !person.isPlaceholder {
            person.firstName = ""
            person.lastName = ""
            person.birthYear = nil
            person.deathYear = nil
            person.birthPlace = ""
            person.nickname = ""
            person.occupation = ""
            person.favoriteFood = ""
            person.notes = ""
            person.photoData = nil
            person.photoAddedAt = nil
            person.isPlaceholder = true
            person.filledAt = nil
            for memory in person.memories { context.delete(memory) }
        } else {
            context.delete(person)
        }
    }

    /// Deletes every person and memory. Objects are deleted one by one, because a
    /// batch delete fails on the parent/child relationship and @Query does not
    /// see batch deletes.
    static func deleteEverything(in context: ModelContext) {
        let memories = (try? context.fetch(FetchDescriptor<Memory>())) ?? []
        for memory in memories { context.delete(memory) }
        let people = (try? context.fetch(FetchDescriptor<Person>())) ?? []
        for person in people {
            person.parents = []
            person.children = []
        }
        for person in people { context.delete(person) }
        try? context.save()
    }
}
