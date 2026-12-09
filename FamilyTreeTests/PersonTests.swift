import XCTest
import SwiftData
@testable import FamilyTree

@MainActor
final class PersonTests: XCTestCase {
    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Person.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return ModelContext(container)
    }

    func testFullNameSkipsEmptyParts() {
        XCTAssertEqual(Person(firstName: "Astrid").fullName, "Astrid")
        XCTAssertEqual(Person(firstName: "Astrid", lastName: "Lind").fullName, "Astrid Lind")
    }

    func testParentLinkCreatesChildAndSiblings() throws {
        let context = try makeContext()
        let mum = Person(firstName: "Mamma")
        let anna = Person(firstName: "Anna")
        let erik = Person(firstName: "Erik")
        [mum, anna, erik].forEach(context.insert)

        anna.addParent(mum)
        erik.addParent(mum)
        try context.save()

        XCTAssertEqual(Set(mum.children.map(\.firstName)), ["Anna", "Erik"])
        XCTAssertEqual(anna.siblings.map(\.firstName), ["Erik"])
    }

    func testCannotBeOwnParentOrAddTwice() throws {
        let context = try makeContext()
        let a = Person(firstName: "A")
        let b = Person(firstName: "B")
        [a, b].forEach(context.insert)

        a.addParent(a)
        a.addParent(b)
        a.addParent(b)

        XCTAssertEqual(a.parents.count, 1)
    }
}
