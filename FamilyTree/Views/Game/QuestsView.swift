import SwiftData
import SwiftUI

struct QuestsView: View {
    @Query(sort: \Person.createdAt) private var people: [Person]
    @Environment(PlayerStore.self) private var player
    @State private var selectedBadge: Badge?

    var body: some View {
        let graph = FamilyGraph(people: people)
        let game = GameState(graph: graph)
        let xp = game.baseXP + player.bonusXP
        let level = Level.forXP(xp)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(level: level, xp: xp)

                SectionTitle(text: "Veckans uppdrag")
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                    .padding(.bottom, 10)
                VStack(spacing: 10) {
                    ForEach(game.quests) { quest in
                        questRow(quest)
                    }
                }
                .padding(.horizontal, 20)

                SectionTitle(text: "Märken", trailing: String(localized: "\(game.unlockedBadges) av \(game.badges.count)"))
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 10)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 14) {
                    ForEach(game.badges) { badge in
                        Button { selectedBadge = badge } label: { badgeView(badge) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
        }
        .background(Theme.cream)
        .ignoresSafeArea(edges: .top)
        .alert(
            selectedBadge?.title ?? "",
            isPresented: Binding(get: { selectedBadge != nil }, set: { if !$0 { selectedBadge = nil } }),
            presenting: selectedBadge
        ) { _ in
            Button("OK") { selectedBadge = nil }
        } message: { badge in
            Text(badge.unlocked ? String(localized: "Upplåst! \(badge.detail)") : badge.detail)
        }
    }

    private func header(level: Level, xp: Int) -> some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(.white.opacity(0.15), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: level.progress(xp: xp))
                    .stroke(Theme.sun, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("Nivå").font(.system(size: 11)).opacity(0.75)
                    Text(verbatim: "\(level.number)").font(Theme.display(26))
                }
            }
            .frame(width: 84, height: 84)
            .accessibilityElement(children: .combine)

            VStack(alignment: .leading, spacing: 4) {
                Text(level.name).font(Theme.display(24))
                if let next = level.nextXP {
                    Text("\(next - xp) XP kvar till \(Level.forXP(next).name)")
                        .font(.system(size: 13))
                        .opacity(0.8)
                } else {
                    Text("Högsta nivån!").font(.system(size: 13)).opacity(0.8)
                }
                Label {
                    Text("\(player.streak) dagar i rad")
                } icon: {
                    Image(systemName: "flame.fill")
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.sun)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Theme.sun.opacity(0.16), in: Capsule())
                .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, 70)
        .padding(.bottom, 24)
        .background(Theme.ink)
    }

    private func questRow(_ quest: Quest) -> some View {
        let claimed = player.isClaimed(quest)
        return HStack(spacing: 12) {
            Image(systemName: quest.symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 40, height: 40)
                .background(quest.isDone ? Theme.butter : Theme.mint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 7) {
                Text(quest.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
                HStack(spacing: 8) {
                    ProgressBar(value: Double(quest.progress) / Double(quest.goal), height: 6)
                    Text(verbatim: "\(quest.progress)/\(quest.goal)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
            }
            if quest.isDone && !claimed {
                Button {
                    player.claim(quest)
                } label: {
                    Text(verbatim: "+\(quest.reward) XP")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .frame(height: 36)
                        .glassCapsule(tint: Theme.sun, fallback: Theme.sun)
                }
                .accessibilityLabel(Text("Hämta belöning"))
            } else if claimed {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Theme.forest)
                    .accessibilityLabel(Text("Klart"))
            } else {
                Text(verbatim: "+\(quest.reward)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.forest)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .card()
    }

    private func badgeView(_ badge: Badge) -> some View {
        VStack(spacing: 6) {
            Image(systemName: badge.unlocked ? badge.symbol : "lock.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(badge.unlocked ? .white : Theme.muted)
                .frame(width: 60, height: 60)
                .background(badge.unlocked ? Theme.forest : Theme.line, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text(badge.title)
                .font(.system(size: 11, weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .foregroundStyle(badge.unlocked ? Theme.ink : Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
