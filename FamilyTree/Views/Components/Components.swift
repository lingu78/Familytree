import SwiftUI
import UIKit

struct AvatarView: View {
    let person: Person
    var size: CGFloat = 60
    var tint: Color = Theme.mint
    var highlighted = false

    var body: some View {
        ZStack {
            if let data = person.photoData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                tint
                Text(person.initials)
                    .font(Theme.display(size * 0.34))
                    .foregroundStyle(Theme.ink)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.white, lineWidth: highlighted ? 4 : 3))
        .shadow(color: highlighted ? Theme.sun.opacity(0.55) : Theme.ink.opacity(0.14), radius: highlighted ? 12 : 6, y: 4)
        .accessibilityHidden(true)
    }
}

struct PlaceholderAvatar: View {
    var size: CGFloat = 56

    var body: some View {
        Circle()
            .fill(Color(red: 1, green: 0.957, blue: 0.941))
            .overlay(Circle().stroke(Theme.coral, style: StrokeStyle(lineWidth: 2.5, dash: [5, 5])))
            .overlay(Image(systemName: "plus").font(.system(size: size * 0.36, weight: .bold)).foregroundStyle(Theme.coralText))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct LevelChip: View {
    let level: Level
    let xp: Int

    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: "\(level.number)")
                .font(Theme.display(14))
                .foregroundStyle(Theme.ink)
                .frame(width: 28, height: 28)
                .background(Theme.sun, in: Circle())
            Text(verbatim: "\(xp) XP")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
        }
        .padding(.leading, 6)
        .padding(.trailing, 12)
        .padding(.vertical, 6)
        .glassCapsule(tint: Theme.ink.opacity(0.85), fallback: Theme.ink)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Nivå \(level.number), \(xp) XP"))
    }
}

struct ProgressBar: View {
    let value: Double
    var track: Color = Theme.line
    var fill: Color = Theme.forest
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(fill).frame(width: max(height, proxy.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

struct ToastView: View {
    let toast: PlayerStore.Toast

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: toast.isLevelUp ? "crown.fill" : "sparkles")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 40, height: 40)
                .background(Theme.sun, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(toast.title).font(.system(size: 16, weight: .bold))
                Text(toast.subtitle).font(.system(size: 13)).opacity(0.85)
            }
            .foregroundStyle(.white)
            Spacer(minLength: 0)
        }
        .padding(14)
        .glassRounded(20, tint: Theme.ink.opacity(0.82), fallback: Theme.ink)
        .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
    }
}

struct SectionTitle: View {
    let text: LocalizedStringKey
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(text).font(Theme.display(19))
            if let trailing {
                Text(trailing).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.muted)
            }
            Spacer()
        }
        .foregroundStyle(Theme.ink)
    }
}
