import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct PersonDetailView: View {
    @Bindable var person: Person
    @Query(sort: \Person.createdAt) private var people: [Person]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var tab: DetailTab = .about
    @State private var editing = false
    @State private var memoryDraft: MemoryDraft?
    @State private var showInterview = false
    @State private var addRelative = false
    @State private var photoItem: PhotosPickerItem?

    enum DetailTab: Hashable { case about, memories, family }

    var body: some View {
        let graph = FamilyGraph(people: people)
        let generation = graph.generation[person.id]

        ScrollView {
            VStack(spacing: 0) {
                header(graph: graph, generation: generation)
                stats
                    .padding(.horizontal, 20)
                    .offset(y: -44)
                    .padding(.bottom, -44)
                tabs
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                Group {
                    switch tab {
                    case .about: about(graph: graph, generation: generation)
                    case .memories: memories
                    case .family: family(graph: graph)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .background(Theme.cream.ignoresSafeArea())
        .ignoresSafeArea(edges: .top)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .sheet(isPresented: $editing) { EditPersonView(person: person) }
        .sheet(item: $memoryDraft) { draft in MemoryEditor(person: person, question: draft.question) }
        .sheet(isPresented: $showInterview) {
            InterviewView(person: person) { question in
                showInterview = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { memoryDraft = MemoryDraft(question: question) }
            }
        }
        .sheet(isPresented: $addRelative) { AddRelativeFlow(anchor: person) }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    person.photoData = PhotoResizer.jpeg(from: data)
                    person.photoAddedAt = .now
                }
                photoItem = nil
            }
        }
    }

    // MARK: - Header

    private func header(graph: FamilyGraph, generation: Int?) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left").font(.system(size: 18, weight: .bold))
                        .frame(width: 44, height: 44)
                        .glassCircle(tint: .white.opacity(0.08), fallback: .white.opacity(0.16))
                }
                .accessibilityLabel(Text("Tillbaka"))
                Spacer()
                Button { editing = true } label: {
                    Image(systemName: "pencil").font(.system(size: 18, weight: .bold))
                        .frame(width: 44, height: 44)
                        .glassCircle(tint: .white.opacity(0.08), fallback: .white.opacity(0.16))
                }
                .accessibilityLabel(Text("Redigera"))
            }
            HStack(spacing: 16) {
                AvatarView(person: person, size: 88, tint: Theme.tint(for: person, generation: generation))
                VStack(alignment: .leading, spacing: 4) {
                    Text(graph.relation(of: person).uppercased())
                        .font(.system(size: 13, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.sun)
                    Text(person.fullName.isEmpty ? graph.displayName(of: person) : person.fullName)
                        .font(Theme.display(28))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    if let line = bornLine {
                        Text(line).font(.system(size: 14)).opacity(0.88)
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, 60)
        .padding(.bottom, 72)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.forest)
    }

    private var bornLine: String? {
        var parts: [String] = []
        switch (person.birthYear, person.birthPlace.isEmpty) {
        case let (year?, false): parts.append(String(localized: "Född \(String(year)) i \(person.birthPlace)"))
        case let (year?, true): parts.append(String(localized: "Född \(String(year))"))
        case (nil, false): parts.append(String(localized: "Från \(person.birthPlace)"))
        default: break
        }
        if let death = person.deathYear { parts.append("† \(death)") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var stats: some View {
        HStack(spacing: 0) {
            stat(person.children.count, "barn")
            Divider().frame(height: 36)
            stat(person.siblings.filter { !$0.isPlaceholder }.count, "syskon")
            Divider().frame(height: 36)
            stat(person.memories.count, "minnen")
        }
        .padding(.vertical, 14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Theme.ink.opacity(0.08), radius: 16, y: 8)
    }

    private func stat(_ value: Int, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: "\(value)").font(Theme.display(22))
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .foregroundStyle(Theme.ink)
        .accessibilityElement(children: .combine)
    }

    private var tabs: some View {
        HStack(spacing: 8) {
            tabButton("Om", .about)
            tabButton("Minnen", .memories)
            tabButton("Släkt", .family)
            Spacer()
        }
    }

    private func tabButton(_ title: LocalizedStringKey, _ value: DetailTab) -> some View {
        let selected = tab == value
        return Button { withAnimation(.easeInOut(duration: 0.2)) { tab = value } } label: {
            Text(title)
                .font(.system(size: 14, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? .white : Theme.ink)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(selected ? Theme.ink : .white, in: Capsule())
                .overlay(Capsule().stroke(selected ? .clear : Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Tabs

    private func about(graph: FamilyGraph, generation: Int?) -> some View {
        VStack(spacing: 14) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                fact("Smeknamn", person.nickname)
                fact("Födelseår", person.birthYear.map { String($0) } ?? "")
                fact("Födelseort", person.birthPlace)
                fact("Yrke", person.occupation)
                fact("Favoritmat", person.favoriteFood)
            }

            if !person.notes.isEmpty {
                Text(person.notes)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .card()
            }

            if !person.isMe, (generation ?? 0) <= -1 {
                Button { showInterview = true } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "mic.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 48, height: 48)
                            .background(Theme.sun, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Intervjua \(person.firstName)").font(.system(size: 15, weight: .semibold))
                            Text("Frågor att ställa nästa gång ni ses").font(.system(size: 13)).opacity(0.8)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Text(verbatim: "+25 XP").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.sun)
                    }
                    .foregroundStyle(.white)
                    .padding(16)
                    .background(Theme.ink, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func fact(_ title: LocalizedStringKey, _ value: String) -> some View {
        Button { editing = true } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 12, weight: value.isEmpty ? .semibold : .medium))
                    .foregroundStyle(value.isEmpty ? Theme.coralText : Theme.muted)
                Text(value.isEmpty ? String(localized: "Okänt än") : value)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(14)
            .background(value.isEmpty ? Color(red: 1, green: 0.957, blue: 0.941) : .white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(value.isEmpty ? Theme.coral : Theme.line.opacity(0.7), style: StrokeStyle(lineWidth: value.isEmpty ? 1.5 : 1, dash: value.isEmpty ? [5, 4] : []))
            )
        }
        .buttonStyle(.plain)
    }

    private var memories: some View {
        VStack(spacing: 10) {
            if person.memories.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "text.bubble").font(.system(size: 28)).foregroundStyle(Theme.forest)
                    Text("Inga minnen än").font(.system(size: 16, weight: .semibold))
                    Text("Spara en historia, ett citat eller något roligt du fått veta.")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .card()
            }
            ForEach(person.memories.sorted { $0.createdAt > $1.createdAt }) { memory in
                VStack(alignment: .leading, spacing: 6) {
                    if !memory.question.isEmpty {
                        Text(memory.question).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.forest)
                    }
                    Text(memory.text).font(.system(size: 15)).foregroundStyle(Theme.ink)
                    Text(memory.createdAt, format: .dateTime.day().month().year())
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .card()
                .contextMenu {
                    Button("Ta bort", role: .destructive) {
                        context.delete(memory)
                    }
                }
            }
        }
    }

    private func family(graph: FamilyGraph) -> some View {
        let relatives = (person.parents + person.siblings + person.children).filter { !$0.isPlaceholder }
        return VStack(spacing: 10) {
            Button { addRelative = true } label: {
                Label("Lägg till släkting till \(person.firstName)", systemImage: "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.coralText)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Color(red: 1, green: 0.957, blue: 0.941), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.coral, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            }
            .buttonStyle(.plain)
            ForEach(relatives) { relative in
                NavigationLink(value: relative) {
                    HStack(spacing: 12) {
                        AvatarView(person: relative, size: 44, tint: Theme.tint(for: relative, generation: graph.generation[relative.id]))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(relative.fullName).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                            Text(graph.relation(of: relative)).font(.system(size: 13)).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
                    }
                    .padding(12)
                    .card()
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button("Lägg till ett minne") { memoryDraft = MemoryDraft(question: "") }
                .buttonStyle(PrimaryButtonStyle(color: Theme.coral, foreground: Theme.ink))
            Button { addRelative = true } label: {
                Image(systemName: "person.badge.plus")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 54, height: 54)
                    .glassCircle()
            }
            .accessibilityLabel(Text("Lägg till släkting till \(person.firstName)"))
            PhotosPicker(selection: $photoItem, matching: .images) {
                Image(systemName: "camera")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 54, height: 54)
                    .glassCircle()
            }
            .accessibilityLabel(Text("Lägg till bild"))
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }
}

struct MemoryDraft: Identifiable {
    let id = UUID()
    let question: String
}

enum PhotoResizer {
    /// Downscales a picked photo so the database stays small.
    static func jpeg(from data: Data, maxSide: CGFloat = 800) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let size = image.size
        let factor = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: size.width * factor, height: size.height * factor)
        let renderer = UIGraphicsImageRenderer(size: target)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: target)) }
        return resized.jpegData(compressionQuality: 0.8)
    }
}
