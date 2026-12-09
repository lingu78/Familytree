import SwiftUI
import SwiftData

@main
struct FamilyTreeApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Person.self)
    }
}
