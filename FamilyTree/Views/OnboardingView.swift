import SwiftData
import SwiftUI

struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @State private var step = 0
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var gender: Gender = .female
    @State private var birthYear = ""
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            (step == 0 ? Theme.forest : Theme.cream).ignoresSafeArea()
            if step == 0 { welcome } else { form }
        }
        .animation(.easeInOut(duration: 0.3), value: step)
    }

    private var welcome: some View {
        VStack(spacing: 0) {
            Spacer()
            TreeMark()
                .frame(width: 220, height: 220)
            Spacer().frame(height: 36)
            Text("Bygg ditt släktträd")
                .font(Theme.display(34))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
            Text("Upptäck var du kommer ifrån, samla historier och lås upp märken på vägen.")
                .font(.system(size: 17))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.88))
                .padding(.top, 12)
                .padding(.horizontal, 12)
            Spacer()
            Button("Kom igång") { step = 1 }
                .buttonStyle(PrimaryButtonStyle(color: Theme.sun, foreground: Theme.ink))
        }
        .padding(24)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Först lite om dig")
                .font(Theme.display(30))
                .foregroundStyle(Theme.ink)
                .padding(.top, 24)
            Text("Du är mitten av trädet. Alla andra kopplas till dig.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
                .padding(.top, 6)

            VStack(spacing: 12) {
                field("Förnamn", text: $firstName)
                    .focused($focused)
                    .textContentType(.givenName)
                field("Efternamn", text: $lastName)
                    .textContentType(.familyName)
                field("Födelseår (valfritt)", text: $birthYear)
                    .keyboardType(.numberPad)
                Picker("Jag är", selection: $gender) {
                    Text("Tjej").tag(Gender.female)
                    Text("Kille").tag(Gender.male)
                    Text("Annat").tag(Gender.other)
                }
                .pickerStyle(.segmented)
                .padding(.top, 4)
            }
            .padding(.top, 24)

            Spacer()

            Button("Skapa mitt träd", action: create)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(firstName.trimmingCharacters(in: .whitespaces).isEmpty)
                .opacity(firstName.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
        }
        .padding(24)
        .onAppear { focused = true }
    }

    private func field(_ title: LocalizedStringKey, text: Binding<String>) -> some View {
        TextField(title, text: text)
            .font(.system(size: 17))
            .padding(.horizontal, 16)
            .frame(height: 54)
            .card()
    }

    private func create() {
        let name = firstName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        FamilyActions.createMe(
            firstName: name,
            lastName: lastName.trimmingCharacters(in: .whitespaces),
            gender: gender,
            birthYear: Int(birthYear),
            in: context
        )
    }
}

/// The app's tree mark: three connected people.
struct TreeMark: View {
    var body: some View {
        GeometryReader { proxy in
            let s = proxy.size.width / 100
            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: 50 * s, y: 82 * s))
                    path.addLine(to: CGPoint(x: 50 * s, y: 30 * s))
                    path.move(to: CGPoint(x: 50 * s, y: 62 * s))
                    path.addLine(to: CGPoint(x: 26 * s, y: 46 * s))
                    path.move(to: CGPoint(x: 50 * s, y: 62 * s))
                    path.addLine(to: CGPoint(x: 74 * s, y: 46 * s))
                }
                .stroke(Theme.cream, style: StrokeStyle(lineWidth: 7 * s, lineCap: .round))
                circle(Theme.sun, 50, 28, 13, s)
                circle(Theme.coral, 26, 46, 10, s)
                circle(Color(red: 0.48, green: 0.75, blue: 1), 74, 46, 10, s)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func circle(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ s: CGFloat) -> some View {
        Circle()
            .fill(color)
            .overlay(Circle().stroke(Theme.cream, lineWidth: 2.5 * s))
            .frame(width: r * 2 * s, height: r * 2 * s)
            .position(x: x * s, y: y * s)
    }
}
