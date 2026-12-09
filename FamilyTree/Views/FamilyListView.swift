import SwiftData
import SwiftUI

struct FamilyListView: View {
    @Query(sort: \Person.createdAt) private var people: [Person]
    @Environment(\.modelContext) private var context
    @State private var search = ""
    @State private var showAdd = false

    private struct PersonGroup: Identifiable {
        let id: Int
        let title: LocalizedStringKey
        let people: [Person]
    }

    var body: some View {
        let graph = FamilyGraph(people: people)
        let groups = makeGroups(graph: graph)

        NavigationStack {
            List {
                if groups.isEmpty {
                    ContentUnavailableView {
                        Label("Inga släktingar än", systemImage: "person.2")
                    } description: {
                        Text("Lägg till din första släkting så dyker hen upp här.")
                    }
                    .listRowBackground(Color.clear)
                }
                ForEach(groups) { group in
                    Section(group.title) {
                        ForEach(group.people) { person in
                            NavigationLink(value: person) {
                                HStack(spacing: 12) {
                                    AvatarView(person: person, size: 44, tint: Theme.tint(for: person, generation: graph.generation[person.id]), highlighted: false)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(person.fullName).font(.system(size: 16, weight: .semibold))
                                        Text(graph.relation(of: person)).font(.system(size: 13)).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    if !person.memories.isEmpty {
                                        Label("\(person.memories.count)", systemImage: "text.bubble")
                                            .labelStyle(.titleAndIcon)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(Theme.forest)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .swipeActions {
                                if !person.isMe {
                                    Button("Ta bort", role: .destructive) {
                                        FamilyActions.delete(person, in: context)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle(Text("Släkten"))
            .searchable(text: $search, prompt: Text("Sök släkting"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel(Text("Lägg till"))
                }
            }
            .navigationDestination(for: Person.self) { person in
                PersonDetailView(person: person)
            }
            .sheet(isPresented: $showAdd) { AddRelativeFlow(anchor: nil) }
        }
    }

    private func makeGroups(graph: FamilyGraph) -> [PersonGroup] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        let visible = people.filter { person in
            !person.isPlaceholder && (query.isEmpty || person.fullName.lowercased().contains(query))
        }
        var buckets: [Int: [Person]] = [:]
        for person in visible {
            let key: Int
            switch graph.generation[person.id] {
            case .none: key = 9
            case .some(let g) where g <= -2: key = 0
            case .some(-1): key = 1
            case .some(0): key = 2
            default: key = 3
            }
            buckets[key, default: []].append(person)
        }
        let titles: [Int: LocalizedStringKey] = [
            0: "Mor- och farföräldrar och äldre",
            1: "Föräldrar och deras syskon",
            2: "Din generation",
            3: "Yngre generationer",
            9: "Inte kopplade till trädet",
        ]
        return buckets.keys.sorted().compactMap { key in
            guard let list = buckets[key], let title = titles[key] else { return nil }
            return PersonGroup(id: key, title: title, people: list.sorted { ($0.birthYear ?? 9999) < ($1.birthYear ?? 9999) })
        }
    }
}
