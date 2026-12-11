import SwiftData
import SwiftUI

struct TreeScreen: View {
    @Binding var tab: AppTab
    @Query(sort: \Person.createdAt) private var people: [Person]
    @Environment(PlayerStore.self) private var player
    @State private var showAdd = false
    @State private var filling: Person?
    @State private var path = NavigationPath()

    var body: some View {
        let graph = FamilyGraph(people: people)
        let game = GameState(graph: graph)
        let xp = game.baseXP + player.bonusXP
        let level = Level.forXP(xp)

        NavigationStack(path: $path) {
            ZStack(alignment: .bottomTrailing) {
                Theme.cream.ignoresSafeArea()

                VStack(spacing: 0) {
                    header(graph: graph, level: level, xp: xp)
                    progressCard(game: game, graph: graph)
                        .padding(.top, 14)
                    TreeCanvas(
                        graph: graph,
                        layout: TreeLayout(graph: graph),
                        onOpen: { path.append($0) },
                        onFill: { filling = $0 }
                    )
                    .padding(.top, 8)
                }

                Button {
                    showAdd = true
                } label: {
                    Label("Lägg till", systemImage: "plus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 20)
                        .frame(height: 52)
                        .glassCapsule(tint: Theme.coral, fallback: Theme.coral)
                        .shadow(color: Theme.coral.opacity(0.35), radius: 12, y: 6)
                }
                .padding(20)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Person.self) { person in
                PersonDetailView(person: person)
            }
        }
        .task {
            if let role = DemoMode.openPersonRole, path.isEmpty,
               let person = DemoMode.person(forRole: role, in: people) {
                path.append(person)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .demoOpenPerson)) { _ in
            if let person = DemoMode.person(forRole: "grandmother", in: people) { path.append(person) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .demoClosePerson)) { _ in
            path = NavigationPath()
        }
        .sheet(isPresented: $showAdd) {
            AddRelativeFlow(anchor: nil)
        }
        .sheet(item: $filling) { person in
            EditPersonView(person: person)
        }
    }

    private func header(graph: FamilyGraph, level: Level, xp: Int) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Hej \(graph.me?.firstName ?? "")!")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.muted)
                Group {
                    if let last = graph.me?.lastName, !last.isEmpty {
                        Text("Familjen \(last)")
                    } else {
                        Text("Mitt släktträd")
                    }
                }
                .font(Theme.display(28))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            Spacer()
            Button { tab = .quests } label: { LevelChip(level: level, xp: xp) }
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private func progressCard(game: GameState, graph: FamilyGraph) -> some View {
        let percent = game.completeness.formatted(.percent.precision(.fractionLength(0)))
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Trädet är \(percent) klart")
                    .font(.system(size: 15, weight: .semibold))
                ProgressBar(value: game.completeness, track: .white.opacity(0.25), fill: Theme.sun)
                Text("Tomma platser: \(graph.placeholders.count)")
                    .font(.system(size: 13))
                    .opacity(0.88)
            }
            Button { tab = .quests } label: {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 48, height: 48)
                    .glassRounded(14, tint: .white.opacity(0.08), interactive: true, fallback: .white.opacity(0.16))
            }
            .accessibilityLabel(Text("Visa uppdrag"))
        }
        .foregroundStyle(.white)
        .padding(16)
        .background(Theme.forest, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 20)
    }
}
