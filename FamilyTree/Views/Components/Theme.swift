import SwiftUI

enum Theme {
    static let forest = Color(red: 0.122, green: 0.420, blue: 0.310)   // #1F6B4F
    static let ink = Color(red: 0.075, green: 0.149, blue: 0.122)      // #13261F
    static let sun = Color(red: 1.0, green: 0.722, blue: 0.188)        // #FFB830
    static let coral = Color(red: 1.0, green: 0.478, blue: 0.349)      // #FF7A59
    static let coralText = Color(red: 0.761, green: 0.275, blue: 0.165) // #C2462A
    static let cream = Color(red: 0.965, green: 0.957, blue: 0.933)    // #F6F4EE
    static let muted = Color(red: 0.357, green: 0.420, blue: 0.392)    // #5B6B64
    static let line = Color(red: 0.886, green: 0.867, blue: 0.816)     // #E2DDD0
    static let dot = Color(red: 0.851, green: 0.831, blue: 0.780)      // #D9D4C7
    static let branch = Color(red: 0.725, green: 0.698, blue: 0.635)   // #B9B2A2

    static let peach = Color(red: 0.976, green: 0.843, blue: 0.788)
    static let sky = Color(red: 0.812, green: 0.890, blue: 0.969)
    static let mint = Color(red: 0.843, green: 0.929, blue: 0.875)
    static let lilac = Color(red: 0.902, green: 0.867, blue: 0.961)
    static let butter = Color(red: 1.0, green: 0.906, blue: 0.690)

    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func tint(for person: Person, generation: Int?) -> Color {
        switch generation ?? 0 {
        case ...(-2): person.gender == .male ? sky : peach
        case -1: mint
        case 0: person.isMe ? sun : lilac
        default: butter
        }
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line.opacity(0.7), lineWidth: 1))
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
}

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.forest
    var foreground: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(color, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25), value: configuration.isPressed)
    }
}
