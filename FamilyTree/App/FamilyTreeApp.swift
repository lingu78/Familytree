import SwiftData
import SwiftUI
import UIKit

@main
struct FamilyTreeApp: App {
    @State private var player = DemoMode.isActive ? PlayerStore(defaults: DemoMode.demoDefaults) : PlayerStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(player)
                .tint(Theme.forest)
                .preferredColorScheme(.light)
        }
        .modelContainer(for: [Person.self, Memory.self], inMemory: DemoMode.isActive)
    }
}

enum AppTab: Hashable {
    case tree, family, quests, me
}

struct RootView: View {
    @Query(sort: \Person.createdAt) private var people: [Person]
    @Environment(PlayerStore.self) private var player
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    @State private var tab: AppTab = DemoMode.isActive ? DemoMode.startTab : .tree

    var body: some View {
        let graph = FamilyGraph(people: people)
        let game = GameState(graph: graph)
        let xp = game.baseXP + player.bonusXP
        let claimable = game.quests.filter { $0.isDone && !player.isClaimed($0) }.count

        Group {
            if graph.me == nil {
                OnboardingView()
            } else {
                TabView(selection: $tab) {
                    TreeScreen(tab: $tab)
                        .tabItem { Label("Trädet", systemImage: "point.3.connected.trianglepath.dotted") }
                        .tag(AppTab.tree)
                    FamilyListView()
                        .tabItem { Label("Släkten", systemImage: "person.2.fill") }
                        .tag(AppTab.family)
                    QuestsView()
                        .tabItem { Label("Uppdrag", systemImage: "star.fill") }
                        .badge(claimable)
                        .tag(AppTab.quests)
                    ProfileView()
                        .tabItem { Label("Jag", systemImage: "person.crop.circle") }
                        .tag(AppTab.me)
                }
                .minimizingTabBar()
            }
        }
        .overlay(alignment: .top) {
            if let toast = player.toast {
                ToastView(toast: toast)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: toast.id) {
                        try? await Task.sleep(for: .seconds(2.4))
                        withAnimation(.easeInOut) { player.toast = nil }
                    }
                    .onTapGesture { withAnimation { player.toast = nil } }
            }
        }
        .onChange(of: xp) { oldValue, newValue in
            guard newValue > oldValue, graph.me != nil, !DemoMode.isActive else { return }
            let oldLevel = Level.forXP(oldValue)
            let newLevel = Level.forXP(newValue)
            if newLevel.number > oldLevel.number {
                player.show(String(localized: "Ny nivå: \(newLevel.name)!"), String(localized: "Du är nu nivå \(newLevel.number)"), levelUp: true)
            } else {
                player.show("+\(newValue - oldValue) XP", String(localized: "Snyggt jobbat!"))
            }
        }
        .task {
            if DemoMode.isActive && people.isEmpty { DemoMode.seed(in: context) }
            if DemoMode.tour {
                await DemoMode.runTour { next in withAnimation(.easeInOut(duration: 0.35)) { tab = next } }
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { player.registerVisit() }
        }
    }
}

// Keeps the swipe-back gesture working on screens that hide the navigation bar.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
