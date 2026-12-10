import Foundation
import SwiftData

/// Demo data for App Store screenshots. Only active in debug builds that are
/// launched with `-demo YES` (see scripts/screenshots.sh).
enum DemoMode {
    #if DEBUG
    static let isActive = UserDefaults.standard.bool(forKey: "demo")
    #else
    static let isActive = false
    #endif

    /// Tab to open: tree, family, quests or me.
    static var startTab: AppTab {
        switch UserDefaults.standard.string(forKey: "demoTab") {
        case "family": .family
        case "quests": .quests
        case "me": .me
        default: .tree
        }
    }

    /// When set, the tree tab opens this relative's page (e.g. "grandmother").
    static var openPersonRole: String? {
        isActive ? UserDefaults.standard.string(forKey: "demoPerson") : nil
    }

    /// Plays a short automatic tour through the app, for App Store preview videos.
    static var tour: Bool {
        isActive && UserDefaults.standard.bool(forKey: "demoTour")
    }

    /// Steps of the preview tour: what to show and for how many seconds.
    static func runTour(setTab: @escaping (AppTab) -> Void) async {
        let steps: [(Double, () -> Void)] = [
            (3.0, {}),
            (4.5, { NotificationCenter.default.post(name: .demoOpenPerson, object: nil) }),
            (1.5, { NotificationCenter.default.post(name: .demoClosePerson, object: nil) }),
            (3.0, { setTab(.family) }),
            (3.5, { setTab(.quests) }),
            (3.0, { setTab(.me) }),
            (3.0, { setTab(.tree) }),
        ]
        for (seconds, action) in steps {
            await MainActor.run { action() }
            try? await Task.sleep(for: .seconds(seconds))
        }
    }

    static var demoDefaults: UserDefaults {
        let defaults = UserDefaults(suiteName: "se.linusdolk.familytree.demo")!
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        defaults.set(6, forKey: "streak")
        defaults.set(formatter.string(from: .now), forKey: "lastActiveDay")
        defaults.set(60, forKey: "bonusXP")
        defaults.set([String](), forKey: "claimedQuests")
        return defaults
    }

    private struct Names {
        let last: String, maternalLast: String
        let me: String, mother: String, father: String, sibling: String
        let grandmother: String, grandfather: String, farmor: String, farfar: String
        let aunt: String, cousin: String, uncle: String
        let place: String, cityPlace: String
        let jobs: [String] // grandmother, mother, father, grandfather
        let foods: [String] // grandmother, father, me
        let nickname: String
        let memories: [(String, String)]
    }

    private static var names: Names {
        let lang = Locale.preferredLanguages.first?.prefix(2) ?? "sv"
        switch lang {
        case "nb", "no", "nn":
            return Names(
                last: "Haugen", maternalLast: "Berg",
                me: "Ingrid", mother: "Kari", father: "Ola", sibling: "Jonas",
                grandmother: "Solveig", grandfather: "Arne", farmor: "Randi", farfar: "Knut",
                aunt: "Hilde", cousin: "Nora", uncle: "Per",
                place: "Ålesund", cityPlace: "Bergen",
                jobs: ["Sykepleier", "Lærer", "Ingeniør", "Fisker"],
                foods: ["Fårikål", "Taco", "Vafler"],
                nickname: "Bestemor Sol",
                memories: [
                    ("Hvordan var det å vokse opp da du var på min alder?", "Vi bodde ved sjøen og rodde til skolen når været var fint. Om vinteren gikk vi på ski hele veien."),
                    ("Hva var den første jobben din?", "Jeg solgte is på kaia om sommeren. Jeg fikk to kroner timen og syntes jeg var rik!"),
                ]
            )
        case "en":
            return Names(
                last: "Carter", maternalLast: "Hughes",
                me: "Emma", mother: "Sarah", father: "James", sibling: "Noah",
                grandmother: "Margaret", grandfather: "Robert", farmor: "Linda", farfar: "David",
                aunt: "Emily", cousin: "Lily", uncle: "Michael",
                place: "Brighton", cityPlace: "London",
                jobs: ["Nurse", "Teacher", "Engineer", "Fisherman"],
                foods: ["Apple pie", "Tacos", "Pancakes"],
                nickname: "Granny Maggie",
                memories: [
                    ("What was it like growing up when you were my age?", "We lived by the sea and cycled to school every day, rain or shine. Saturdays were for the beach."),
                    ("What was your first job?", "I sold ice cream on the pier in summer. I thought I was rich!"),
                ]
            )
        default:
            return Names(
                last: "Lindqvist", maternalLast: "Holm",
                me: "Elsa", mother: "Anna", father: "Johan", sibling: "Oskar",
                grandmother: "Birgitta", grandfather: "Lars", farmor: "Margareta", farfar: "Sven",
                aunt: "Karin", cousin: "Maja", uncle: "Erik",
                place: "Visby", cityPlace: "Göteborg",
                jobs: ["Sjuksköterska", "Lärare", "Ingenjör", "Fiskare"],
                foods: ["Kåldolmar", "Tacos", "Pannkakor"],
                nickname: "Mormor Bitte",
                memories: [
                    ("Hur var det att växa upp när du var i min ålder?", "Vi bodde vid havet och cyklade till skolan varje dag. På vintern åkte vi skridskor på dammen bakom huset."),
                    ("Vad var ditt första jobb?", "Jag sålde glass i hamnen på sommaren. Två kronor i timmen, och jag kände mig rik!"),
                ]
            )
        }
    }

    /// Replaces everything with a sample family.
    static func seed(in context: ModelContext) {
        FamilyActions.deleteEverything(in: context)
        let n = names
        let me = FamilyActions.createMe(firstName: n.me, lastName: n.last, gender: .female, birthYear: 2013, in: context)
        me.favoriteFood = n.foods[2]
        me.birthPlace = n.cityPlace

        let mother = FamilyActions.add(.parent, to: me, firstName: n.mother, lastName: n.last, gender: .female, birthYear: 1981, in: context)
        mother.occupation = n.jobs[1]
        mother.birthPlace = n.place
        let father = FamilyActions.add(.parent, to: me, firstName: n.father, lastName: n.last, gender: .male, birthYear: 1979, in: context)
        father.occupation = n.jobs[2]
        father.favoriteFood = n.foods[1]

        let grandmother = FamilyActions.add(.grandparent, to: mother, firstName: n.grandmother, lastName: n.maternalLast, gender: .female, birthYear: 1954, in: context)
        grandmother.birthPlace = n.place
        grandmother.occupation = n.jobs[0]
        grandmother.favoriteFood = n.foods[0]
        grandmother.nickname = n.nickname
        for (question, text) in n.memories {
            let memory = Memory(question: question, text: text)
            context.insert(memory)
            memory.person = grandmother
        }
        let grandfather = FamilyActions.add(.grandparent, to: mother, firstName: n.grandfather, lastName: n.maternalLast, gender: .male, birthYear: 1951, in: context)
        grandfather.deathYear = 2019
        grandfather.occupation = n.jobs[3]
        _ = FamilyActions.add(.grandparent, to: father, firstName: n.farmor, lastName: n.last, gender: .female, birthYear: 1952, in: context)
        _ = FamilyActions.add(.grandparent, to: father, firstName: n.farfar, lastName: n.last, gender: .male, birthYear: 1950, in: context)

        _ = FamilyActions.add(.sibling, to: me, firstName: n.sibling, lastName: n.last, gender: .male, birthYear: 2016, in: context)
        let aunt = FamilyActions.add(.auntUncle, to: mother, firstName: n.aunt, lastName: n.maternalLast, gender: .female, birthYear: 1984, in: context)
        _ = FamilyActions.add(.cousin, to: aunt, firstName: n.cousin, lastName: n.maternalLast, gender: .female, birthYear: 2012, in: context)
        _ = FamilyActions.add(.auntUncle, to: father, firstName: n.uncle, lastName: n.last, gender: .male, birthYear: 1976, in: context)
        try? context.save()
    }

    /// The person a `-demoPerson` role refers to.
    static func person(forRole role: String, in people: [Person]) -> Person? {
        let n = names
        let first: String
        switch role {
        case "grandmother": first = n.grandmother
        case "mother": first = n.mother
        case "me": first = n.me
        default: return nil
        }
        return people.first { $0.firstName == first }
    }
}

extension Notification.Name {
    static let demoOpenPerson = Notification.Name("demoOpenPerson")
    static let demoClosePerson = Notification.Name("demoClosePerson")
}
