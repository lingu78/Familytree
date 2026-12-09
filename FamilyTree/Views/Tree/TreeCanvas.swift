import SwiftUI

/// The zoomable, scrollable family tree.
struct TreeCanvas: View {
    let graph: FamilyGraph
    var onOpen: (Person) -> Void
    var onFill: (Person) -> Void

    @State private var scale: CGFloat = 1
    @State private var gestureStart: CGFloat?
    @State private var didCenter = false

    private static let avatar: CGFloat = 60
    private static let meAvatar: CGFloat = 76
    private static let nodeWidth: CGFloat = 100
    private static let labelHeight: CGFloat = 48

    var body: some View {
        let layout = TreeLayout(graph: graph)

        GeometryReader { geo in
            let contentWidth = layout.size.width * scale
            let contentHeight = layout.size.height * scale
            let padX = max(0, (geo.size.width - contentWidth) / 2)

            ScrollViewReader { proxy in
                ScrollView([.horizontal, .vertical], showsIndicators: false) {
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            draw(layout: layout, in: &context)
                        }
                        .frame(width: contentWidth, height: contentHeight)

                        ForEach(layout.nodes) { node in
                            nodeView(node)
                                .frame(width: Self.nodeWidth, height: avatarSize(node) + Self.labelHeight, alignment: .top)
                                .scaleEffect(scale)
                                .position(
                                    x: node.center.x * scale,
                                    y: (node.center.y + (Self.labelHeight) / 2) * scale
                                )
                                .id(node.id)
                        }
                    }
                    .frame(width: contentWidth, height: contentHeight, alignment: .topLeading)
                    .padding(.leading, padX)
                    .padding(.bottom, 90)
                }
                .background(DotGrid())
                .simultaneousGesture(
                    MagnifyGesture()
                        .onChanged { value in
                            if gestureStart == nil { gestureStart = scale }
                            scale = Self.clamp((gestureStart ?? 1) * value.magnification)
                        }
                        .onEnded { _ in gestureStart = nil }
                )
                .overlay(alignment: .bottomLeading) {
                    VStack(spacing: 8) {
                        zoomButton("plus", label: "Zooma in") { scale = Self.clamp(scale + 0.2) }
                        zoomButton("minus", label: "Zooma ut") { scale = Self.clamp(scale - 0.2) }
                        zoomButton("scope", label: "Visa mig") {
                            if let me = graph.me {
                                withAnimation { proxy.scrollTo(me.id, anchor: .center) }
                            }
                        }
                    }
                    .padding(14)
                    .padding(.bottom, 4)
                }
                .onAppear {
                    guard !didCenter, let me = graph.me else { return }
                    didCenter = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        proxy.scrollTo(me.id, anchor: .center)
                    }
                }
            }
        }
    }

    private static func clamp(_ value: CGFloat) -> CGFloat { min(max(value, 0.5), 1.8) }

    private func avatarSize(_ node: TreeLayout.Node) -> CGFloat {
        node.person.isMe ? Self.meAvatar : Self.avatar
    }

    @ViewBuilder
    private func nodeView(_ node: TreeLayout.Node) -> some View {
        let person = node.person
        if person.isPlaceholder {
            Button { onFill(person) } label: {
                VStack(spacing: 4) {
                    PlaceholderAvatar(size: Self.avatar - 4)
                        .padding(2)
                    Text(graph.displayName(of: person))
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                    Text(verbatim: "+20 XP")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(Theme.coralText)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Lägg till \(graph.relation(of: person).lowercased())"))
        } else {
            Button { onOpen(person) } label: {
                VStack(spacing: 4) {
                    AvatarView(
                        person: person,
                        size: avatarSize(node),
                        tint: Theme.tint(for: person, generation: node.generation),
                        highlighted: person.isMe
                    )
                    Text(person.firstName)
                        .font(.system(size: person.isMe ? 14 : 13, weight: person.isMe ? .bold : .semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    if person.isMe {
                        Text("Du")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Theme.ink, in: Capsule())
                    } else {
                        Text(graph.relation(of: person))
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
        }
    }

    private func zoomButton(_ symbol: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line, lineWidth: 1))
        }
        .accessibilityLabel(Text(label))
    }

    private func draw(layout: TreeLayout, in context: inout GraphicsContext) {
        let s = scale
        let avatarRadius = Self.avatar / 2
        for link in layout.links {
            var path = Path()
            let child = CGPoint(x: link.child.x * s, y: link.child.y * s)
            let busY = (link.child.y - avatarRadius - 24) * s
            if link.parents.count >= 2 {
                let a = link.parents[0], b = link.parents[link.parents.count - 1]
                let left = CGPoint(x: a.x * s, y: a.y * s)
                let right = CGPoint(x: b.x * s, y: b.y * s)
                path.move(to: left)
                path.addLine(to: right)
                let midX = (left.x + right.x) / 2
                path.move(to: CGPoint(x: midX, y: left.y))
                path.addLine(to: CGPoint(x: midX, y: busY))
                path.addLine(to: CGPoint(x: child.x, y: busY))
                path.addLine(to: child)
            } else if let parent = link.parents.first {
                let start = CGPoint(x: parent.x * s, y: (parent.y + avatarRadius + Self.labelHeight - 4) * s)
                path.move(to: start)
                path.addLine(to: CGPoint(x: start.x, y: busY))
                path.addLine(to: CGPoint(x: child.x, y: busY))
                path.addLine(to: child)
            }
            let style = StrokeStyle(lineWidth: 2.5 * s, lineCap: .round, lineJoin: .round, dash: link.isPlaceholder ? [5 * s, 6 * s] : [])
            context.stroke(path, with: .color(link.isPlaceholder ? Theme.coral.opacity(0.8) : Theme.branch), style: style)
        }
    }
}

private struct DotGrid: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 22
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = 0
                while x < size.width {
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2.4, height: 2.4)), with: .color(Theme.dot))
                    x += spacing
                }
                y += spacing
            }
        }
        .accessibilityHidden(true)
    }
}
