import SwiftUI
import SwiftData

/// Temporary start screen. The real tree view comes in the MVP step.
struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Person.createdAt) private var people: [Person]
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("Förnamn", text: $newName)
                            .submitLabel(.done)
                            .onSubmit(add)
                        Button("Lägg till", action: add)
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                Section("Släktingar") {
                    if people.isEmpty {
                        Text("Börja med att lägga till dig själv!")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(people) { person in
                        Text(person.fullName)
                    }
                    .onDelete { offsets in
                        offsets.map { people[$0] }.forEach(context.delete)
                    }
                }
            }
            .navigationTitle("Mitt släktträd")
        }
    }

    private func add() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        context.insert(Person(firstName: name))
        newName = ""
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Person.self, inMemory: true)
}
