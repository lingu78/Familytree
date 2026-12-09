import SwiftData
import SwiftUI
import UIKit

struct ProfileView: View {
    @Query(sort: \Person.createdAt) private var people: [Person]
    @Environment(\.modelContext) private var context
    @Environment(PlayerStore.self) private var player
    @State private var confirmReset = false

    var body: some View {
        let graph = FamilyGraph(people: people)
        let game = GameState(graph: graph)
        let xp = game.baseXP + player.bonusXP
        let level = Level.forXP(xp)

        NavigationStack {
            List {
                if let me = graph.me {
                    Section {
                        NavigationLink(value: me) {
                            HStack(spacing: 14) {
                                AvatarView(person: me, size: 64, tint: Theme.sun)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(me.fullName).font(Theme.display(20))
                                    Text("Nivå \(level.number) · \(level.name)")
                                        .font(.system(size: 14))
                                        .foregroundStyle(Theme.muted)
                                }
                            }
                            .padding(.vertical, 6)
                        }
                    }

                    Section {
                        HStack(spacing: 0) {
                            stat(graph.realRelatives.count, "släktingar")
                            stat(graph.people.flatMap(\.memories).count, "minnen")
                            stat(game.unlockedBadges, "märken")
                        }
                        .padding(.vertical, 6)
                    }
                }

                Section {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Label("Språk", systemImage: "globe")
                    }
                } footer: {
                    Text("Appen följer telefonens språk: svenska, norska eller engelska. Du kan välja språk för bara den här appen i Inställningar.")
                }

                Section {
                    Button(role: .destructive) { confirmReset = true } label: {
                        Label("Börja om från början", systemImage: "arrow.counterclockwise")
                    }
                } footer: {
                    Text(verbatim: "Släktträd \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle(Text("Jag"))
            .navigationDestination(for: Person.self) { person in
                PersonDetailView(person: person)
            }
            .confirmationDialog(Text("Ta bort hela trädet?"), isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Ta bort allt", role: .destructive) {
                    FamilyActions.deleteEverything(in: context)
                    player.reset()
                }
            } message: {
                Text("Alla personer, minnen och poäng försvinner. Det går inte att ångra.")
            }
        }
    }

    private func stat(_ value: Int, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: "\(value)").font(Theme.display(22)).foregroundStyle(Theme.ink)
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
