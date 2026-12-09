import SwiftUI
import UniformTypeIdentifiers

struct CardView: View {
    @Environment(BoardStore.self) private var store
    let card: Card
    @ViewState private var isTargeted = false
    @ViewState private var isHovered = false

    var body: some View {
        let cardProjects = store.projects(for: card)
        let showBadges = !cardProjects.isEmpty && store.projectDisplay == .dot
        let tint = store.projectDisplay == .tint ? cardProjects.first?.color : nil

        VStack(alignment: .leading, spacing: 4) {
            Text(card.title)
                .font(store.font(13))
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            if !card.notes.isEmpty {
                Text(card.notes)
                    .font(store.font(11))
                    .lineLimit(3)
                    .opacity(0.6)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.vertical, 10)
        .padding(.leading, 12)
        .padding(.trailing, showBadges ? CGFloat(cardProjects.count) * 18 + 10 : 12)
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(Theme.paper(for: card, tint: tint))
                // Shadow on the paper only, so the text doesn't get one too.
                .shadow(color: .black.opacity(isHovered ? 0.26 : 0.16),
                        radius: isHovered ? 4 : 1.5,
                        y: isHovered ? 2.5 : 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(isTargeted ? Color.accentColor : Color.black.opacity(0.06),
                              lineWidth: isTargeted ? 2 : 0.5)
        )
        .overlay(alignment: .topTrailing) {
            if showBadges {
                HStack(spacing: 3) {
                    ForEach(cardProjects) { project in
                        ProjectBadge(project: project)
                    }
                }
                .padding(.top, 7)
                .padding(.trailing, 7)
            }
        }
        .help(ifSome: tint != nil ? cardProjects.map(\.name).joined(separator: ", ") : nil)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { store.editor = .existing(card.id) }
        .contextMenu { menu }
        .draggableCard(card.id)
        // Dropping onto a card places the dragged card next to it.
        .onDrop(of: [.plainText], delegate: CardDropDelegate(
            store: store, status: card.status, target: card.id, isTargeted: $isTargeted
        ))
    }

    @ViewBuilder private var menu: some View {
        Button("Edit…") { store.editor = .existing(card.id) }
        Menu("Move to") {
            ForEach(CardStatus.allCases.filter { $0 != card.status }) { status in
                Button {
                    withAnimation(.snappy) { store.move(card.id, to: status) }
                } label: {
                    Label(status.title, systemImage: status.symbol(store.symbolStyle))
                }
            }
        }
        Divider()
        Button("Delete", role: .destructive) {
            withAnimation(.snappy) { store.delete(card.id) }
        }
    }
}

extension View {
    /// Adds a tooltip only when there is text for one.
    @ViewBuilder func help(ifSome text: String?) -> some View {
        if let text { help(text) } else { self }
    }
}
