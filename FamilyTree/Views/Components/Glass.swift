import SwiftUI

/// Liquid Glass on iOS 26 and later, with a solid fallback on iOS 17–18.
extension View {
    @ViewBuilder
    func glassCapsule(tint: Color? = nil, fallback: Color = .white) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(tint).interactive(), in: Capsule())
        } else {
            background(tint ?? fallback, in: Capsule())
        }
    }

    @ViewBuilder
    func glassCircle(tint: Color? = nil, fallback: Color = .white) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(tint).interactive(), in: Circle())
        } else {
            background(tint ?? fallback, in: Circle())
                .overlay(Circle().stroke(Theme.line, lineWidth: tint == nil ? 1 : 0))
        }
    }

    @ViewBuilder
    func glassRounded(_ radius: CGFloat, tint: Color? = nil, interactive: Bool = false, fallback: Color = .white) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(tint).interactive(interactive), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            background(tint ?? fallback, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }

    /// Lets the tab bar shrink while scrolling (iOS 26+).
    @ViewBuilder
    func minimizingTabBar() -> some View {
        if #available(iOS 26.0, *) {
            tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}

/// Groups glass shapes so they blend into each other (iOS 26+).
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}
