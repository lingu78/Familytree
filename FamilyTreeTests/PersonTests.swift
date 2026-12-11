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

@MainActor
final class FamilyGraphTests: XCTestCase {
    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Person.self, Memory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return ModelContext(container)
    }

    func testDeleteEverythingRemovesAllPeopleAndMemories() throws {
        let context = try makeContext()
        let me = FamilyActions.createMe(firstName: "Ella", lastName: "Lind", gender: .female, birthYear: 2013, in: context)
        let mum = FamilyActions.add(.parent, to: me, firstName: "Anna", lastName: "Lind", gender: .female, birthYear: 1980, in: context)
        let memory = Memory(question: "Q", text: "A")
        context.insert(memory)
        memory.person = mum
        try context.save()

        FamilyActions.deleteEverything(in: context)

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Person>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Memory>()), 0)
    }

    func testCreateMeAddsSixEmptySlots() throws {
        let context = try makeContext()
        let me = FamilyActions.createMe(firstName: "Ella", lastName: "Lind", gender: .female, birthYear: 2013, in: context)
        try context.save()
        let people = try context.fetch(FetchDescriptor<Person>())
        let graph = FamilyGraph(people: people)

        XCTAssertEqual(graph.me?.id, me.id)
        XCTAssertEqual(graph.placeholders.count, 6)
        XCTAssertEqual(graph.parents.count, 2)
        XCTAssertEqual(graph.grandparents.count, 4)
        XCTAssertEqual(graph.generation[graph.grandparents[0].id], -2)
    }

    func testAddingParentFillsSlotAndNamesRelations() throws {
        let context = try makeContext()
        let me = FamilyActions.createMe(firstName: "Ella", lastName: "Lind", gender: .female, birthYear: nil, in: context)
        let mum = FamilyActions.add(.parent, to: me, firstName: "Anna", lastName: "Lind", gender: .female, birthYear: 1980, in: context)
        let grandma = FamilyActions.add(.grandparent, to: mum, firstName: "Birgitta", lastName: "", gender: .female, birthYear: 1952, in: context)
        let aunt = FamilyActions.add(.auntUncle, to: mum, firstName: "Karin", lastName: "", gender: .female, birthYear: nil, in: context)
        let cousin = FamilyActions.add(.cousin, to: aunt, firstName: "Liv", lastName: "", gender: .female, birthYear: nil, in: context)
        let brother = FamilyActions.add(.sibling, to: me, firstName: "Theo", lastName: "Lind", gender: .male, birthYear: nil, in: context)
        try context.save()

        let graph = FamilyGraph(people: try context.fetch(FetchDescriptor<Person>()))
        XCTAssertFalse(mum.isPlaceholder)
        XCTAssertEqual(graph.placeholders.count, 4)
        XCTAssertEqual(graph.relation(of: mum), String(localized: "Mamma"))
        XCTAssertEqual(graph.relation(of: grandma), String(localized: "Mormor"))
        XCTAssertEqual(graph.relation(of: aunt), String(localized: "Moster"))
        XCTAssertEqual(graph.relation(of: brother), String(localized: "Bror"))
        XCTAssertEqual(graph.relation(of: cousin), String(localized: "cousin.female", defaultValue: "Kusin"))
    }

    func testLayoutKeepsNodesApart() throws {
        let context = try makeContext()
        let me = FamilyActions.createMe(firstName: "Ella", lastName: "", gender: .female, birthYear: nil, in: context)
        for name in ["A", "B", "C", "D"] {
            FamilyActions.add(.sibling, to: me, firstName: name, lastName: "", gender: .male, birthYear: nil, in: context)
        }
        try context.save()

        let layout = TreeLayout(graph: FamilyGraph(people: try context.fetch(FetchDescriptor<Person>())))
        XCTAssertEqual(layout.nodes.count, 11)
        let rows = Dictionary(grouping: layout.nodes, by: \.generation)
        for (_, row) in rows {
            let xs = row.map(\.center.x).sorted()
            for (a, b) in zip(xs, xs.dropFirst()) {
                XCTAssertGreaterThanOrEqual(b - a, TreeLayout.coupleGap - 0.5)
            }
        }
    }

    func testLayoutKeepsCouplesTogetherAndFamiliesApart() throws {
        let context = try makeContext()
        let me = FamilyActions.createMe(firstName: "Ella", lastName: "", gender: .female, birthYear: nil, in: context)
        let mum = FamilyActions.add(.parent, to: me, firstName: "Anna", lastName: "", gender: .female, birthYear: nil, in: context)
        let dad = FamilyActions.add(.parent, to: me, firstName: "Johan", lastName: "", gender: .male, birthYear: nil, in: context)
        let brother = FamilyActions.add(.sibling, to: me, firstName: "Theo", lastName: "", gender: .male, birthYear: nil, in: context)
        let aunt = FamilyActions.add(.auntUncle, to: mum, firstName: "Karin", lastName: "", gender: .female, birthYear: nil, in: context)
        let uncle = FamilyActions.add(.auntUncle, to: dad, firstName: "Erik", lastName: "", gender: .male, birthYear: nil, in: context)
        var cousins: [Person] = []
        for name in ["Maja", "Nils", "Vera"] {
            cousins.append(FamilyActions.add(.cousin, to: aunt, firstName: name, lastName: "", gender: .female, birthYear: nil, in: context))
        }
        for name in ["Alva", "Hugo"] {
            cousins.append(FamilyActions.add(.cousin, to: uncle, firstName: name, lastName: "", gender: .male, birthYear: nil, in: context))
        }
        try context.save()

        let layout = TreeLayout(graph: FamilyGraph(people: try context.fetch(FetchDescriptor<Person>())))
        let x = Dictionary(uniqueKeysWithValues: layout.nodes.map { ($0.id, $0.center.x) })
        func pos(_ person: Person) -> CGFloat { x[person.id] ?? .nan }

        // Parents sit side by side, mother on the left.
        XCTAssertEqual(pos(dad) - pos(mum), TreeLayout.coupleGap, accuracy: 0.5)
        // Mother's family to the left, father's family to the right.
        XCTAssertLessThan(pos(aunt), pos(mum))
        XCTAssertGreaterThan(pos(uncle), pos(dad))
        // Siblings stay between the cousins on each side.
        let middle = [pos(me), pos(brother)]
        for cousin in cousins.prefix(3) { XCTAssertLessThan(pos(cousin), middle.min()!) }
        for cousin in cousins.suffix(2) { XCTAssertGreaterThan(pos(cousin), middle.max()!) }
        // One family line per set of parents.
        XCTAssertEqual(layout.families.count, 5)
    }

    func testClosestOrderedRespectsGaps() {
        let result = TreeLayout.closestOrdered(desired: [0, 0, 0], weights: [1, 1, 1], offsets: [0, 100, 200])
        XCTAssertEqual(result[0], -100, accuracy: 0.001)
        XCTAssertEqual(result[1], 0, accuracy: 0.001)
        XCTAssertEqual(result[2], 100, accuracy: 0.001)
        let free = TreeLayout.closestOrdered(desired: [0, 500], weights: [1, 1], offsets: [0, 100])
        XCTAssertEqual(free, [0, 500])
    }

    func testLevels() {
        XCTAssertEqual(Level.forXP(0).number, 1)
        XCTAssertEqual(Level.forXP(149).number, 2)
        XCTAssertEqual(Level.forXP(150).number, 3)
        XCTAssertNil(Level.forXP(5000).nextXP)
    }
}
