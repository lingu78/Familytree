import SwiftData
import SwiftUI

/// Step-by-step flow for adding a relative: what kind, via whom, then name.
struct AddRelativeFlow: View {
    /// Who the new person is related to. `nil` means me.
    let anchor: Person?

    @Query(sort: \Person.createdAt) private var people: [Person]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var step = 0
    @State private var kind: AddKind = .sibling
    @State private var via: Person?
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var gender: Gender = .female
    @State private var birthYear = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        let graph = FamilyGraph(people: people)
        let base = anchor ?? graph.me
        let kinds: [AddKind] = anchor == nil || anchor?.isMe == true ? AddKind.allCases : [.parent, .sibling, .child]
        let steps = kind.needsVia ? 3 : 2

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    if step == 0 { dismiss() } else { withAnimation { step = previousStep } }
                } label: {
                    Image(systemName: step == 0 ? "xmark" : "chevron.left")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .glassCircle()
                }
                .accessibilityLabel(step == 0 ? Text("Stäng") : Text("Tillbaka"))
                HStack(spacing: 6) {
                    ForEach(0..<steps, id: \.self) { index in
                        Capsule()
                            .fill(index <= displayStep ? Theme.forest : Theme.line)
                            .frame(height: 6)
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(.top, 16)

            switch step {
            case 0: kindStep(kinds: kinds, base: base)
            case 1: viaStep(graph: graph)
            default: nameStep(graph: graph)
            }
        }
        .padding(.horizontal, 20)
        .background(Theme.cream.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.25), value: step)
    }

    private var displayStep: Int { kind.needsVia ? step : (step == 2 ? 1 : step) }
    private var previousStep: Int { step == 2 && kind.needsVia ? 1 : 0 }

    // MARK: Step 1

    private func kindStep(kinds: [AddKind], base: Person?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Vem vill du lägga till?")
                .font(Theme.display(30))
                .foregroundStyle(Theme.ink)
                .padding(.top, 28)
            Group {
                if let anchor, !anchor.isMe {
                    Text("Välj hur personen är släkt med \(anchor.firstName).")
                } else {
                    Text("Välj hur personen är släkt med dig.")
                }
            }
            .font(.system(size: 15))
            .foregroundStyle(Theme.muted)
            .padding(.top, 6)

            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(kinds) { option in
                        kindCard(option, selected: option == kind)
                    }
                }
                .padding(.vertical, 22)

                HStack(spacing: 10) {
                    Image(systemName: "lightbulb.fill").foregroundStyle(Color(red: 0.6, green: 0.42, blue: 0))
                    Text("Tips: börja nära dig och jobba dig bakåt i tiden.")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(red: 0.36, green: 0.26, blue: 0))
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(Color(red: 1, green: 0.973, blue: 0.902), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .scrollIndicators(.hidden)

            Button {
                via = nil
                withAnimation { step = kind.needsVia ? 1 : 2 }
            } label: {
                Text("Fortsätt med \(kind.title.lowercased())")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.bottom, 12)
        }
    }

    private func kindCard(_ option: AddKind, selected: Bool) -> some View {
        Button { kind = option } label: {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: option.symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40)
                    .background(tint(option), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Text(option.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 10)
                Text(option.hint)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text(verbatim: "+\(option.reward) XP")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.forest)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .padding(14)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(selected ? Theme.forest : Theme.line, lineWidth: selected ? 2.5 : 1)
            )
            .shadow(color: selected ? Theme.forest.opacity(0.18) : .clear, radius: 12, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func tint(_ option: AddKind) -> Color {
        switch option {
        case .parent: Theme.mint
        case .sibling: Theme.lilac
        case .child: Theme.butter
        case .grandparent: Theme.peach
        case .auntUncle: Theme.sky
        case .cousin: Color(red: 0.925, green: 0.91, blue: 0.871)
        }
    }

    // MARK: Step 2

    private func candidates(graph: FamilyGraph) -> [Person] {
        switch kind {
        case .grandparent, .auntUncle: graph.parents
        case .cousin: graph.auntsAndUncles.filter { !$0.isPlaceholder }
        default: []
        }
    }

    private func viaStep(graph: FamilyGraph) -> some View {
        let options = candidates(graph: graph)
        return VStack(alignment: .leading, spacing: 0) {
            Group {
                switch kind {
                case .grandparent: Text("På vilken sida?")
                case .auntUncle: Text("Syskon till vem?")
                default: Text("Barn till vem?")
                }
            }
            .font(Theme.display(30))
            .foregroundStyle(Theme.ink)
            .padding(.top, 28)

            if options.isEmpty {
                Text(kind == .cousin
                     ? LocalizedStringKey("Lägg till en moster, faster, morbror eller farbror först.")
                     : LocalizedStringKey("Lägg till en förälder först."))
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(options) { person in
                            Button {
                                via = person
                                withAnimation { step = 2 }
                            } label: {
                                HStack(spacing: 12) {
                                    if person.isPlaceholder {
                                        PlaceholderAvatar(size: 48)
                                    } else {
                                        AvatarView(person: person, size: 48, tint: Theme.tint(for: person, generation: graph.generation[person.id]))
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(graph.displayName(of: person)).font(.system(size: 16, weight: .semibold))
                                        Text(graph.relation(of: person)).font(.system(size: 13)).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
                                }
                                .foregroundStyle(Theme.ink)
                                .padding(12)
                                .card()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 22)
                }
            }
        }
    }

    // MARK: Step 3

    private func nameStep(graph: FamilyGraph) -> some View {
        let valid = !firstName.trimmingCharacters(in: .whitespaces).isEmpty
        return VStack(alignment: .leading, spacing: 0) {
            Text("Vad heter personen?")
                .font(Theme.display(30))
                .foregroundStyle(Theme.ink)
                .padding(.top, 28)
            Text("Du kan lägga till mer fakta och bilder sedan.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
                .padding(.top, 6)

            VStack(spacing: 12) {
                TextField("Förnamn", text: $firstName)
                    .focused($nameFocused)
                    .font(.system(size: 17))
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                    .card()
                TextField("Efternamn", text: $lastName)
                    .font(.system(size: 17))
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                    .card()
                TextField("Födelseår (valfritt)", text: $birthYear)
                    .keyboardType(.numberPad)
                    .font(.system(size: 17))
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                    .card()
                Picker("Kön", selection: $gender) {
                    Text("Kvinna").tag(Gender.female)
                    Text("Man").tag(Gender.male)
                    Text("Annat").tag(Gender.other)
                }
                .pickerStyle(.segmented)
                .padding(.top, 4)
            }
            .padding(.top, 24)

            Spacer()

            Button {
                save(graph: graph)
            } label: {
                Text("Lägg till i trädet")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!valid)
            .opacity(valid ? 1 : 0.5)
            .padding(.bottom, 12)
        }
        .onAppear {
            if lastName.isEmpty, kind != .cousin, kind != .auntUncle {
                lastName = (via ?? anchor ?? graph.me)?.lastName ?? ""
            }
            nameFocused = true
        }
    }

    private func save(graph: FamilyGraph) {
        guard let target = kind.needsVia ? via : (anchor ?? graph.me) else { return }
        FamilyActions.add(
            kind,
            to: target,
            firstName: firstName.trimmingCharacters(in: .whitespaces),
            lastName: lastName.trimmingCharacters(in: .whitespaces),
            gender: gender,
            birthYear: Int(birthYear),
            in: context
        )
        dismiss()
    }
}
