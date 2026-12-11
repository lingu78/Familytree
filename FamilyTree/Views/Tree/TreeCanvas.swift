import SwiftUI

/// The zoomable, scrollable family tree.
struct TreeCanvas: View {
    let graph: FamilyGraph
    let layout: TreeLayout
    var onOpen: (Person) -> Void
    var onFill: (Person) -> Void

    @State private var scale: CGFloat = 1
    @State private var gestureStart: CGFloat?
    @State private var didCenter = false
    @State private var scroll = ScrollTracker()

    private static let avatar: CGFloat = 60
    private static let meAvatar: CGFloat = 76
    private static let nodeWidth: CGFloat = 100
    private static let labelHeight: CGFloat = 48
    private static let bottomSpace: CGFloat = 90
    private static let minScale: CGFloat = 0.3
    private static let maxScale: CGFloat = 1.8

    var body: some View {
        GeometryReader { geo in
            let contentWidth = layout.size.width * scale
            let contentHeight = layout.size.height * scale
            let padX = max(0, (geo.size.width - contentWidth) / 2)

            ScrollViewReader { proxy in
                ScrollView([.horizontal, .vertical], showsIndicators: false) {
                    ZStack(alignment: .topLeading) {
                        Color.clear
                            .frame(width: contentWidth, height: contentHeight)
                            .id(Self.wholeTree)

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
                    .padding(.bottom, Self.bottomSpace)
                }
                .modifier(TrackScroll(tracker: scroll))
                .background(DotGrid())
                .overlay {
                    if #available(iOS 18.0, *) {
                        RowLabels(rows: rowLabels(scale: scale), tracker: scroll)
                    }
                }
                .simultaneousGesture(
                    MagnifyGesture()
                        .onChanged { value in
                            if gestureStart == nil { gestureStart = scale }
                            scale = Self.clamp((gestureStart ?? 1) * value.magnification)
                        }
                        .onEnded { _ in gestureStart = nil }
                )
                .overlay(alignment: .bottomLeading) {
                    GlassGroup(spacing: 8) {
                        VStack(spacing: 8) {
                            zoomButton("plus", label: "Zooma in") { scale = Self.clamp(scale + 0.2) }
                            zoomButton("minus", label: "Zooma ut") { scale = Self.clamp(scale - 0.2) }
                            zoomButton("arrow.up.left.and.arrow.down.right", label: "Visa hela trädet") {
                                withAnimation(.easeInOut(duration: 0.3)) {
                                    scale = fitScale(in: geo.size)
                                }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                                    withAnimation { proxy.scrollTo(Self.wholeTree, anchor: .center) }
                                }
                            }
                            zoomButton("scope", label: "Visa mig") {
                                if let me = graph.me {
                                    withAnimation { proxy.scrollTo(me.id, anchor: .center) }
                                }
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

    private static let wholeTree = "wholeTree"

    private static func clamp(_ value: CGFloat) -> CGFloat { min(max(value, minScale), maxScale) }

    /// The zoom level that fits the whole tree on screen (never larger than normal size).
    private func fitScale(in size: CGSize) -> CGFloat {
        guard layout.size.width > 0, layout.size.height > 0 else { return 1 }
        let fit = min(size.width / layout.size.width, (size.height - Self.bottomSpace) / layout.size.height)
        return Self.clamp(min(fit, 1))
    }

    /// A short name for each generation row, shown at the left edge.
    private func rowLabels(scale: CGFloat) -> [RowLabels.Row] {
        let known = Set(graph.generation.values)
        return layout.rows.compactMap { row in
            guard known.contains(row.generation), let title = Self.title(forGeneration: row.generation) else { return nil }
            return RowLabels.Row(id: row.generation, title: title, y: (row.y - Self.avatar / 2 - 26) * scale)
        }
    }

    private static func title(forGeneration generation: Int) -> String? {
        switch generation {
        case ...(-3): return String(localized: "Gammelföräldrar")
        case -2: return String(localized: "Mor- och farföräldrar")
        case -1: return String(localized: "Föräldrar")
        case 0: return String(localized: "Din generation")
        case 1: return String(localized: "row.children", defaultValue: "Barn")
        case 2: return String(localized: "row.grandchildren", defaultValue: "Barnbarn")
        default: return nil
        }
    }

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
                .glassCircle()
        }
        .accessibilityLabel(Text(label))
    }

    private func draw(layout: TreeLayout, in context: inout GraphicsContext) {
        let s = scale
        let avatarRadius = Self.avatar / 2
        for family in layout.families {
            guard let first = family.parents.first, let last = family.parents.last,
                  let childY = family.children.first?.y else { continue }
            var path = Path()
            let busY = (childY - avatarRadius - 24 - CGFloat(family.busLevel) * 12) * s
            let dropX: CGFloat
            if family.parents.count >= 2 {
                // Bar between the parents, then a line down from the middle.
                path.move(to: CGPoint(x: first.x * s, y: first.y * s))
                path.addLine(to: CGPoint(x: last.x * s, y: last.y * s))
                dropX = (first.x + last.x) / 2 * s
                path.move(to: CGPoint(x: dropX, y: first.y * s))
            } else {
                dropX = first.x * s
                path.move(to: CGPoint(x: dropX, y: (first.y + avatarRadius + Self.labelHeight - 4) * s))
            }
            path.addLine(to: CGPoint(x: dropX, y: busY))
            let xs = family.children.map { $0.x * s } + [dropX]
            path.move(to: CGPoint(x: xs.min() ?? dropX, y: busY))
            path.addLine(to: CGPoint(x: xs.max() ?? dropX, y: busY))
            for child in family.children {
                path.move(to: CGPoint(x: child.x * s, y: busY))
                path.addLine(to: CGPoint(x: child.x * s, y: child.y * s))
            }
            let style = StrokeStyle(lineWidth: 2.5 * s, lineCap: .round, lineJoin: .round, dash: family.isPlaceholder ? [5 * s, 6 * s] : [])
            context.stroke(path, with: .color(family.isPlaceholder ? Theme.coral.opacity(0.8) : Theme.branch), style: style)
        }
    }
}

/// Holds the scroll position outside of SwiftUI state, so that only the row
/// labels redraw while the tree scrolls.
@Observable
final class ScrollTracker {
    var offset: CGPoint = .zero
}

private struct TrackScroll: ViewModifier {
    let tracker: ScrollTracker

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: CGPoint.self, of: { $0.contentOffset }) { _, offset in
                tracker.offset = offset
            }
        } else {
            content
        }
    }
}

/// Generation names ("Föräldrar", "Din generation" …) that stay at the left
/// edge while the tree scrolls sideways.
private struct RowLabels: View {
    struct Row: Identifiable {
        let id: Int
        let title: String
        let y: CGFloat
    }

    let rows: [Row]
    let tracker: ScrollTracker

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(rows) { row in
                Text(row.title.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Theme.cream.opacity(0.92), in: Capsule())
                    .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
                    .offset(x: 12, y: row.y - tracker.offset.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
