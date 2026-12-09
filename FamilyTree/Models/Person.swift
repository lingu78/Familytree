import Foundation
import SwiftData

/// A person in the family tree. Relationships are stored as parent links;
/// children and siblings are derived from them.
@Model
final class Person {
    var id: UUID
    var firstName: String
    var lastName: String
    var birthYear: Int?
    var deathYear: Int?
    var notes: String
    @Attribute(.externalStorage) var photoData: Data?
    var createdAt: Date

    @Relationship(deleteRule: .nullify, inverse: \Person.children)
    var parents: [Person] = []
    @Relationship(deleteRule: .nullify)
    var children: [Person] = []

    init(firstName: String, lastName: String = "", birthYear: Int? = nil, deathYear: Int? = nil, notes: String = "") {
        self.id = UUID()
        self.firstName = firstName
        self.lastName = lastName
        self.birthYear = birthYear
        self.deathYear = deathYear
        self.notes = notes
        self.createdAt = .now
    }

    var fullName: String {
        [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// People who share at least one parent with this person.
    var siblings: [Person] {
        var seen = Set<UUID>()
        return parents
            .flatMap(\.children)
            .filter { $0.id != id && seen.insert($0.id).inserted }
    }

    func addParent(_ parent: Person) {
        guard parent.id != id, !parents.contains(where: { $0.id == parent.id }) else { return }
        parents.append(parent)
    }
}
