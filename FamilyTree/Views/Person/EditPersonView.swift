import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Edit a person, or fill in an empty slot in the tree.
struct EditPersonView: View {
    @Bindable var person: Person
    @Query(sort: \Person.createdAt) private var people: [Person]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var firstName = ""
    @State private var lastName = ""
    @State private var gender: Gender = .other
    @State private var birthYear = ""
    @State private var deathYear = ""
    @State private var birthPlace = ""
    @State private var nickname = ""
    @State private var occupation = ""
    @State private var favoriteFood = ""
    @State private var notes = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var confirmDelete = false
    @State private var loaded = false

    var body: some View {
        let graph = FamilyGraph(people: people)
        let relation = graph.relation(of: person)

        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            ZStack(alignment: .bottomTrailing) {
                                if let photoData, let image = UIImage(data: photoData) {
                                    Image(uiImage: image).resizable().scaledToFill()
                                        .frame(width: 96, height: 96).clipShape(Circle())
                                } else {
                                    Circle().fill(Theme.tint(for: person, generation: graph.generation[person.id]))
                                        .frame(width: 96, height: 96)
                                        .overlay(Image(systemName: "person.fill").font(.system(size: 36)).foregroundStyle(Theme.ink.opacity(0.5)))
                                }
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 32, height: 32)
                                    .background(Theme.forest, in: Circle())
                                    .overlay(Circle().stroke(.white, lineWidth: 2))
                            }
                        }
                        .accessibilityLabel(Text("Välj bild"))
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }

                Section("Namn") {
                    TextField("Förnamn", text: $firstName)
                    TextField("Efternamn", text: $lastName)
                    if !person.isMe {
                        Picker("Kön", selection: $gender) {
                            Text("Kvinna").tag(Gender.female)
                            Text("Man").tag(Gender.male)
                            Text("Annat").tag(Gender.other)
                        }
                        .pickerStyle(.segmented)
                    }
                }

                Section {
                    TextField("Födelseår", text: $birthYear).keyboardType(.numberPad)
                    TextField("Födelseort", text: $birthPlace)
                    if !person.isMe {
                        TextField("Dödsår (om personen inte lever)", text: $deathYear).keyboardType(.numberPad)
                    }
                } header: {
                    Text("Liv")
                } footer: {
                    Text("Varje ifylld uppgift ger 5 XP.")
                }

                Section {
                    TextField("Smeknamn", text: $nickname)
                    TextField("Yrke", text: $occupation)
                    TextField("Favoritmat", text: $favoriteFood)
                    TextField("Anteckningar", text: $notes, axis: .vertical)
                        .lineLimit(3...8)
                } header: {
                    Text("Roliga fakta")
                }

                if !person.isMe && !person.isPlaceholder {
                    Section {
                        Button("Ta bort \(person.firstName)", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle(person.isPlaceholder ? Text("Lägg till \(relation.lowercased())") : Text("Redigera"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Spara", action: save)
                        .fontWeight(.bold)
                        .disabled(firstName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog(Text("Ta bort \(person.firstName)?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Ta bort", role: .destructive) {
                    FamilyActions.delete(person, in: context)
                    dismiss()
                }
            } message: {
                Text("Minnen och fakta om personen försvinner.")
            }
        }
        .onAppear(perform: load)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    photoData = PhotoResizer.jpeg(from: data)
                }
            }
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        firstName = person.firstName
        lastName = person.lastName
        gender = person.gender
        birthYear = person.birthYear.map { String($0) } ?? ""
        deathYear = person.deathYear.map { String($0) } ?? ""
        birthPlace = person.birthPlace
        nickname = person.nickname
        occupation = person.occupation
        favoriteFood = person.favoriteFood
        notes = person.notes
        photoData = person.photoData
    }

    private func save() {
        let trim: (String) -> String = { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        person.firstName = trim(firstName)
        person.lastName = trim(lastName)
        person.gender = gender
        person.birthYear = Int(trim(birthYear))
        person.deathYear = Int(trim(deathYear))
        person.birthPlace = trim(birthPlace)
        person.nickname = trim(nickname)
        person.occupation = trim(occupation)
        person.favoriteFood = trim(favoriteFood)
        person.notes = trim(notes)
        if photoData != person.photoData {
            person.photoData = photoData
            person.photoAddedAt = photoData == nil ? nil : .now
        }
        person.markFilled()
        dismiss()
    }
}

struct MemoryEditor: View {
    let person: Person
    let question: String
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                if !question.isEmpty {
                    Text(question)
                        .font(Theme.display(20))
                        .foregroundStyle(Theme.forest)
                }
                TextEditor(text: $text)
                    .focused($focused)
                    .font(.system(size: 17))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .card()
                    .overlay(alignment: .topLeading) {
                        if text.isEmpty {
                            Text(question.isEmpty ? LocalizedStringKey("Vad vill du komma ihåg?") : LocalizedStringKey("Skriv svaret här …"))
                                .font(.system(size: 17))
                                .foregroundStyle(Theme.muted)
                                .padding(.horizontal, 15)
                                .padding(.vertical, 18)
                                .allowsHitTesting(false)
                        }
                    }
            }
            .padding(20)
            .background(Theme.cream.ignoresSafeArea())
            .navigationTitle(Text("Nytt minne"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Spara") {
                        let memory = Memory(question: question, text: text.trimmingCharacters(in: .whitespacesAndNewlines))
                        person.memories.append(memory)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { focused = true }
        }
    }
}

struct InterviewView: View {
    let person: Person
    var onPick: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    static func questions() -> [String] {
        [
            String(localized: "Hur var det att växa upp när du var i min ålder?"),
            String(localized: "Vad var ditt första jobb?"),
            String(localized: "Vilken var din favoritlek som barn?"),
            String(localized: "Vad är ditt bästa minne från skolan?"),
            String(localized: "Hur träffade du din partner?"),
            String(localized: "Vilken mat påminner dig om när du var liten?"),
            String(localized: "Vad tycker du att jag ska veta om vår släkt?"),
        ]
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Self.questions(), id: \.self) { question in
                        Button { onPick(question) } label: {
                            HStack {
                                Text(question).foregroundStyle(Theme.ink)
                                Spacer()
                                Image(systemName: "square.and.pencil").foregroundStyle(Theme.forest)
                            }
                            .padding(.vertical, 6)
                        }
                    }
                } footer: {
                    Text("Ställ frågorna nästa gång ni ses eller ringer, och spara svaren som minnen. Varje svar ger 25 XP.")
                }
            }
            .navigationTitle(Text("Intervjua \(person.firstName)"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Stäng") { dismiss() }
                }
            }
        }
    }
}
