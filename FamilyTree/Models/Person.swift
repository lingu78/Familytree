import Foundation
import SwiftData

enum Gender: String, Codable, CaseIterable, Identifiable {
    case female, male, other
    var id: String { rawValue }
}

/// A person in the family tree. Relationships are stored as parent links;
/// children, siblings and every other relation are derived from them.
@Model
final class Person {
    var id: UUID = UUID()
    var firstName: String = ""
    var lastName: String = ""
    var genderRaw: String = Gender.other.rawValue
    var birthYear: Int?
    var deathYear: Int?
    var birthPlace: String = ""
    var nickname: String = ""
    var occupation: String = ""
    var favoriteFood: String = ""
    var notes: String = ""
    @Attribute(.externalStorage) var photoData: Data?
    var photoAddedAt: Date?
    /// The person using the app. Exactly one person has this set.
    var isMe: Bool = false
    /// An empty slot in the tree ("Mamma?") waiting to be filled in.
    var isPlaceholder: Bool = false
    var createdAt: Date = Date.now
    /// When the person became a real (non-placeholder) entry. Used for weekly quests.
    var filledAt: Date?

    @Relationship(deleteRule: .nullify, inverse: \Person.children)
    var parents: [Person] = []
    @Relationship(deleteRule: .nullify)
    var children: [Person] = []
    @Relationship(deleteRule: .cascade, inverse: \Memory.person)
    var memories: [Memory] = []

    init(
        firstName: String,
        lastName: String = "",
        gender: Gender = .other,
        birthYear: Int? = nil,
        isMe: Bool = false,
        isPlaceholder: Bool = false
    ) {
        self.id = UUID()
        self.firstName = firstName
        self.lastName = lastName
        self.genderRaw = gender.rawValue
        self.birthYear = birthYear
        self.isMe = isMe
        self.isPlaceholder = isPlaceholder
        self.createdAt = .now
        self.filledAt = isPlaceholder ? nil : .now
    }

    var gender: Gender {
        get { Gender(rawValue: genderRaw) ?? .other }
        set { genderRaw = newValue.rawValue }
    }

    var fullName: String {
        [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")
    }

    var initials: String {
        let letters = [firstName, lastName].compactMap { $0.first }.map(String.init)
        let result = letters.joined().uppercased()
        return result.isEmpty ? "?" : String(result.prefix(2))
    }

    /// People who share at least one parent with this person.
    var siblings: [Person] {
        var seen = Set<UUID>()
        return parents
            .flatMap(\.children)
            .filter { $0.id != id && seen.insert($0.id).inserted }
    }

    var realParents: [Person] { parents.filter { !$0.isPlaceholder } }

    /// Number of optional facts that have been filled in.
    var filledFactCount: Int {
        var count = 0
        if birthYear != nil { count += 1 }
        if !birthPlace.isEmpty { count += 1 }
        if !nickname.isEmpty { count += 1 }
        if !occupation.isEmpty { count += 1 }
        if !favoriteFood.isEmpty { count += 1 }
        return count
    }

    func addParent(_ parent: Person) {
        guard parent.id != id, !parents.contains(where: { $0.id == parent.id }) else { return }
        parents.append(parent)
    }

    /// Turns a placeholder into a real person.
    func markFilled() {
        if isPlaceholder {
            isPlaceholder = false
            filledAt = .now
        }
    }
}

@Model
final class Memory {
    var id: UUID = UUID()
    var question: String = ""
    var text: String = ""
    var createdAt: Date = Date.now
    var person: Person?

    init(question: String = "", text: String) {
        self.id = UUID()
        self.question = question
        self.text = text
        self.createdAt = .now
    }
}
