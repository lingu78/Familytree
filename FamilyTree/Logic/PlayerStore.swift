import Foundation
import Observation
import SwiftUI

/// Small bits of game state that are not part of the family data: quest rewards and streak.
@Observable
final class PlayerStore {
    private let defaults: UserDefaults

    private(set) var bonusXP: Int
    private(set) var claimed: Set<String>
    private(set) var streak: Int
    private var lastActiveDay: String

    var toast: Toast?

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        let title: String
        let subtitle: String
        let isLevelUp: Bool
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        bonusXP = defaults.integer(forKey: "bonusXP")
        claimed = Set(defaults.stringArray(forKey: "claimedQuests") ?? [])
        streak = max(1, defaults.integer(forKey: "streak"))
        lastActiveDay = defaults.string(forKey: "lastActiveDay") ?? ""
    }

    func isClaimed(_ quest: Quest) -> Bool {
        claimed.contains("\(quest.id)-\(GameState.weekKey())")
    }

    func claim(_ quest: Quest) {
        guard quest.isDone, !isClaimed(quest) else { return }
        claimed.insert("\(quest.id)-\(GameState.weekKey())")
        bonusXP += quest.reward
        defaults.set(Array(claimed), forKey: "claimedQuests")
        defaults.set(bonusXP, forKey: "bonusXP")
    }

    /// Call when the app becomes active.
    func registerVisit(now: Date = .now) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: now)
        guard today != lastActiveDay else { return }
        let yesterday = formatter.string(from: now.addingTimeInterval(-24 * 3600))
        streak = lastActiveDay == yesterday ? streak + 1 : 1
        lastActiveDay = today
        defaults.set(streak, forKey: "streak")
        defaults.set(today, forKey: "lastActiveDay")
    }

    func show(_ title: String, _ subtitle: String, levelUp: Bool = false) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            toast = Toast(title: title, subtitle: subtitle, isLevelUp: levelUp)
        }
    }

    func reset() {
        for key in ["bonusXP", "claimedQuests", "streak", "lastActiveDay"] {
            defaults.removeObject(forKey: key)
        }
        bonusXP = 0
        claimed = []
        streak = 1
        lastActiveDay = ""
    }
}
